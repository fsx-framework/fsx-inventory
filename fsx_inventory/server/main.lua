-- SPDX-License-Identifier: Apache-2.0
-- The inventory's server side, on the public SDK only: player
-- sessions, reading and pushing the bag and the second panel, opening,
-- the reach watcher and the core's events. Requests from clients are in
-- requests.lua, give.lua, use.lua and shop.lua.
--
-- * One function opens the inventory, for the typed command, the key and
--   the interaction key: the same checks (core link, registration, a ready
--   actor from FSX.actor(source), the rate limit) and the same replies.
-- * The bag sits beside a second panel: the ground (the nearest open drop
--   within reach, or an empty ground to drop onto), a stash or a shop.
--   Which one, and whether the player is still in reach of it, is decided
--   here from server-side positions only (Reach), never from a client.
-- * A declined or stale answer re-reads and sends a container whole; a
--   committed one and player.changed send only what changed in the bag.
-- * An unsettled durable call outlives its player's session: it is kept
--   by character and settled when that character is played again.
-- * While an inventory is open beside a stash, a shop or a drop, or while
--   any drop is open in the world, one loop checks reach and streams
--   nearby drops to clients. Otherwise nothing runs.

local RES = GetCurrentResourceName()
local EVENT = RES .. ':'

Inv = {
    stopped = false,
    -- The core link as core.availability last reported it. Assumed up
    -- until the core says otherwise.
    linkReady = true,
    sessions = {},  -- player source -> session
    bySession = {}, -- actor sessionId -> player source
    ticking = false,
}

local int = Bag.int
local same = Ops.same
local disposers = {}

function Inv.send(src, kind, payload)
    TriggerClientEvent(EVENT .. kind, src, payload or {})
end

local function send(s, kind, payload)
    Inv.send(s.source, kind, payload)
end

--- Tell an open page how a request ended: `{ ok, code?, pending?, kind? }`.
function Inv.result(s, r)
    if s.open then send(s, 'result', r) end
end

--- A short notice on the player's screen, open or not: a code, and plain
--- fields the page puts into words. Never raw server text.
function Inv.notice(src, notice)
    Inv.send(src, 'notice', notice)
end

--- A key for a character's unsettled call: the character ID (profile.read),
--- else the selection. Nil and the error while the view is not ready. Also
--- the display name and character ID, when profile.read gives them.
function Inv.ownerKey(actor)
    local profile, err = FSX.player(actor, 'profile')
    if profile then
        return 'c:' .. profile.characterId, nil, profile.displayName, profile.characterId
    end
    if err and err.code == 'FORBIDDEN' then
        return ('s:%s:%s'):format(actor.sessionId, actor.generation)
    end
    return nil, err
end

function Inv.close(s, tell)
    if tell and s.open then send(s, 'close') end
    s.open, s.need, s.chooser, s.confirm = false, nil, nil, nil
    if not Queue.active(s) then s.view, s.panel = nil, nil end -- else what waits is done first (queue.lua)
end

local function unbind(s)
    if s.actor and Inv.bySession[s.actor.sessionId] == s.source then
        Inv.bySession[s.actor.sessionId] = nil
    end
    s.actor, s.key, s.characterId, s.view = nil, nil, nil, nil
    Queue.reset(s)
end

--- Bind a session to the player's current actor.
function Inv.bind(s, actor)
    if same(s.actor, actor) and s.key then return true end
    unbind(s)
    local key, err, name, characterId = Inv.ownerKey(actor)
    if not key then return nil, err end
    s.actor, s.key, s.characterId, s.view, s.owner = actor, key, characterId, nil, Bag.owner(name)
    Inv.bySession[actor.sessionId] = s.source
    Ops.adopt(s) -- a call this character left unsettled when its player left
    return true
end

function Inv.session(src)
    local s = Inv.sessions[src]
    if not s then
        local now = GetGameTimer()
        s = {
            source = src, ops = {}, jobs = {}, noticeAt = -math.huge,
            bucket = Bag.bucket(Config.rate, now), moves = Bag.bucket(Config.rate.moves, now),
        }
        Inv.sessions[src] = s
    end
    return s
end

--- Take a request token; a refused player hears it at most once a second.
function Inv.admit(s)
    local now = GetGameTimer()
    local ok
    ok, s.bucket = Bag.take(s.bucket, Config.rate, now)
    if not ok and now - s.noticeAt >= 1000 then
        s.noticeAt = now
        Inv.result(s, { ok = false, code = 'RATE_LIMITED' })
    end
    return ok
end

--- The session of an open page and the player's current actor, for a page
--- request: rate-limited, and only while the actor is the one the page
--- shows. Nil when the request must be ignored.
function Inv.pageRequest(src)
    local s = src and Inv.sessions[src]
    if not s or Inv.stopped or not s.open then return nil end -- only an open page can ask
    if not Inv.admit(s) then return nil end
    return Inv.shown(s)
end

--- The session of an open page and its actor, or nil: the page shows
--- another character's bag, or none yet.
function Inv.shown(s)
    local src = s.source
    if not s.view then
        Inv.result(s, { ok = false, code = 'NOT_READY' })
        return nil
    end
    local actor = FSX.actor(src)
    if not same(actor, s.actor) then
        Inv.close(s, true) -- the selection changed under the open page
        return nil
    end
    return s, actor
end

--- A page request that reaches into the world (a transfer, a drop, a gift,
--- a purchase): as Inv.pageRequest, and only from a player whose ped the
--- server sees alive.
function Inv.worldRequest(src, kind)
    local s, actor = Inv.pageRequest(src)
    if not s then return nil end
    if not Reach.alive(src, Config.use.deadHealth) then
        Inv.result(s, { ok = false, code = 'DEAD', kind = kind })
        return nil
    end
    return s, actor
end

-- ------------------------------------------------------------ reading

--- Every page of one container, restarting on STALE_CURSOR, never mixing
--- versions. Returns the first page, the version and all items, or nil
--- and an error.
local function readPages(actor, ref)
    for _ = 1, Config.list.maxRestarts + 1 do
        local items, version, cursor, first, stale = {}, nil, nil, nil, false
        for page = 1, Config.list.maxPages + 1 do
            if page > Config.list.maxPages then return nil, nil, nil, { code = 'LIMIT_EXCEEDED' } end
            local got, err = FSX.inventory.list(actor, cursor, nil, ref)
            if not got then
                if err and err.code == 'STALE_CURSOR' then
                    stale = true
                    break
                end
                return nil, nil, nil, err
            end
            if version and got.version ~= version then
                stale = true
                break
            end
            first, version = first or got, got.version
            for _, s in ipairs(got.items or {}) do items[#items + 1] = s end
            cursor = got.nextCursor
            if cursor == nil then break end
        end
        if not stale then return first, version, items end
    end
    return nil, nil, nil, { code = 'STALE_CURSOR' }
end

--- The whole bag: the summary, then every page. Returns a Bag.view or nil
--- and an error.
function Inv.readBag(actor)
    for _ = 1, Config.list.maxRestarts + 1 do
        local summary, err = FSX.player(actor, 'inventory')
        if not summary then return nil, err end
        local first, version, items, lerr = readPages(actor, nil)
        if not first then return nil, lerr end
        -- The summary may have moved while the pages were read.
        local now = FSX.player(actor, 'inventory') or summary
        local view, why = Bag.view(now, version, items)
        if view then return view end
        print(('[fsx_inventory] the core sent a bag this screen cannot show: %s'):format(why))
        return nil, { code = 'INVALID_ARGUMENT' }
    end
end

--- A stash or a drop, as a Bag.box view.
local function readBox(actor, ref)
    local first, version, items, err = readPages(actor, ref)
    if not first then return nil, err end
    local view, why = Bag.box(first, version, items, Catalog.mass)
    if not view then
        print(('[fsx_inventory] the core sent a container this screen cannot show: %s'):format(why))
        return nil, { code = 'INVALID_ARGUMENT' }
    end
    return view
end

--- The empty ground: nothing to show, but items can be dropped onto it.
function Inv.groundEmpty()
    local d = Catalog.drops
    return {
        kind = 'ground', label = 'Ground', empty = true, droppable = not Catalog.ready or d ~= nil,
        slotLimit = d and d.slotLimit or 20, massLimit = d and d.massLimit or 100000,
        slotsUsed = 0, mass = 0, items = {},
    }
end

--- The ground panel at `here`: the nearest open drop within reach, or the
--- empty ground.
function Inv.groundPanel(here)
    local d = Drops.nearest(here)
    if d then return { kind = 'ground', ref = { kind = 'drop', id = d.id }, id = d.id } end
    return { kind = 'ground' }
end

local function readPanel(s, actor)
    local p = s.panel
    if p.kind == 'shop' then return Shop.read(s, actor, p) end
    if p.kind == 'person' then return Search.read(p) end
    if not p.ref then return Inv.groundEmpty() end
    local view, err = readBox(actor, p.ref)
    if p.inside and ((view and not Pouch.fits(p, view)) or (err and err.code == 'INVALID_ARGUMENT')) then
        local made, why = Pouch.define(p)
        if made then view, err = readBox(actor, p.ref) elseif not view then return nil, why end
    end
    if p.kind == 'ground' and ((not view and err and err.code == 'INVALID_ARGUMENT') or (view and view.closed)) then
        -- The drop closed or expired: the ground is empty here now.
        p.ref, p.id = nil, nil
        return Inv.groundEmpty()
    end
    if not view then return nil, err end
    view.kind = p.kind
    if p.kind == 'ground' then view.label = 'Ground' end
    if p.inside then view.label, view.inside = p.label, true end
    if p.kind == 'vehicle' then view.label, view.part = p.label, p.part end
    return view
end

-- ------------------------------------------------------------ publishing

local function publishOpen(s, bag, panel)
    send(s, 'open', { view = Bag.titled(bag, s.owner), panel = panel, items = Catalog.news(s), currencies = Config.currencies })
    s.view = bag
    if s.panel then s.panel.view = panel end
    Ops.kick(s) -- a parked call's answer must reach a page that is open
end

local function publishBag(s, view, full)
    if full or not s.view or s.view.slotLimit ~= view.slotLimit then
        send(s, 'view', view)
    else
        local delta = Bag.diff(s.view, view)
        if delta then send(s, 'delta', delta) end
    end
    s.view = view
end

--- Whether the page already shows `now`.
local function shows(before, now)
    return before ~= nil and before.items ~= nil and now.items ~= nil and before.empty == now.empty
        and before.slotLimit == now.slotLimit and before.label == now.label and Bag.diff(before, now) == nil
end

local function publishPanel(s, panel, full)
    if not s.panel then return end
    local before = s.panel.view
    s.panel.view = panel
    if not full and shows(before, panel) then return end
    send(s, 'panel', panel)
end

--- Tell player `src` why the inventory did not open.
local function tell(src, text)
    if not src or src <= 0 or GetResourceState('fsx_lib') ~= 'started' then return end
    exports.fsx_lib:toast(src, { text = text, kind = 'error' })
end

--- Why the inventory did not open, as a toast or as a
--- notice for a place the player tried to open.
local function openFailed(s, err, ofPanel)
    local p = s.panel
    local code = err and err.code or 'UNAVAILABLE'
    if p and p.kind == 'vehicle' and ofPanel then
        -- Not theirs, or gone: their own bag opens all the same.
        if code == 'POLICY_DENIED' then Inv.notice(s.source, { code = 'NO_VEHICLE_KEY' }) end
        s.panel = Inv.groundPanel(Reach.where(s.source))
        return Inv.want(s, 'open', true)
    end
    Inv.close(s, false)
    if p and p.kind == 'stash' and (code == 'POLICY_DENIED' or code == 'FORBIDDEN') then
        return Inv.notice(s.source, { code = code, label = p.label })
    end
    tell(s.source, ('Your bag is not available right now (%s).'):format(code))
end

local function bagFailed(s, err)
    local code = err and err.code or 'UNAVAILABLE'
    Inv.result(s, { ok = false, code = code })
    if code == 'STALE_SESSION' then Inv.close(s, true) end
end

--- The panel could not be read: a stash refused (its policy changed, say)
--- falls back to the ground; anything else is reported.
local function panelFailed(s, err)
    local code = err and err.code or 'UNAVAILABLE'
    local p = s.panel
    if p and (p.kind == 'stash' or p.kind == 'vehicle') and (code == 'POLICY_DENIED' or code == 'FORBIDDEN') then
        Inv.notice(s.source, { code = code, label = p.label })
        s.panel = Inv.groundPanel(Reach.where(s.source))
        return Inv.want(s, nil, true)
    end
    Inv.result(s, { ok = false, code = code })
end

local RANK = { [true] = 1, full = 2, open = 3 }

--- Read again what an open page shows: `bag` is true (send what changed),
--- 'full' (send it whole) or 'open' (the first view, with the panel);
--- `panel` re-reads the second panel. Requests that arrive while a read
--- runs fold into one more read.
function Inv.want(s, bag, panel)
    s.need = s.need or {}
    if bag and (RANK[bag] or 0) > (RANK[s.need.bag] or 0) then s.need.bag = bag end
    if panel then s.need.panel = true end
    if s.reading or (s.view and Queue.active(s) and not s.refresh) then return end -- after the requests under way (queue.lua)
    s.reading = true
    CreateThread(function()
        -- Whatever happens in a read, the session can read again after it.
        local ok, problem = xpcall(Inv.readLoop, debug.traceback, s)
        s.reading, s.refresh = false, nil
        if not ok then print(('[fsx_inventory] a read failed: %s'):format(tostring(problem))) end
        Queue.pump(s)
    end)
end

--- The reads behind Inv.want, until no request is left.
function Inv.readLoop(s)
    while s.need and next(s.need) do
        local need = s.need
        s.need = {}
        local actor, panel = s.actor, s.panel
        if not actor or not s.open then break end
        local bag, bagErr, panelView, panelErr
        if need.bag then bag, bagErr = Inv.readBag(actor) end
        -- The page may have closed, or changed its panel, while the bag was read.
        if need.panel and panel and s.panel == panel then panelView, panelErr = readPanel(s, actor) end
        if Inv.stopped or Inv.sessions[s.source] ~= s then return end
        if need.panel and s.panel ~= panel then
            -- The panel changed during the read: this view is of the old
            -- one. Read the new one, if the page is still open.
            panelView, panelErr, need.panel = nil, nil, false
            if s.panel and s.open then
                s.need = s.need or {}
                s.need.panel = true
            end
        end
        if not same(actor, s.actor) then
            -- The selection changed: read again for the new one.
            s.need = { bag = need.bag == 'open' and 'open' or 'full', panel = need.panel }
        elseif s.open and need.bag == 'open' then
            if bag and (panelView or not need.panel) then
                publishOpen(s, bag, panelView)
            else
                openFailed(s, bagErr or panelErr, bagErr == nil)
            end
        elseif s.open then
            if need.bag then
                if bag then publishBag(s, bag, need.bag == 'full') else bagFailed(s, bagErr) end
            end
            if need.panel then
                if panelView then publishPanel(s, panelView, need.bag == 'full') else panelFailed(s, panelErr) end
            end
        end
    end
end

-- ------------------------------------------------------------ opening

--- The second panel for an interaction with a stash or a shop at `here`,
--- or nil and a code: the place must exist and be in reach.
local function placePanel(intent, here)
    if intent.panel then return intent.panel end
    if intent.kind == 'any' then -- named by another resource: open where the player stands
        if not here then return nil, 'NO_POSITION' end
        local st = Catalog.stashes[intent.id]
        return {
            kind = 'stash', ref = { kind = 'stash', id = intent.id }, id = intent.id, label = st and st.label or nil,
            position = here.pos, radius = Config.reach.stash, bucket = here.bucket,
        }
    end
    if intent.kind == 'stash' then
        local st = Catalog.stashes[intent.id]
        if not st or not st.position then return nil, 'UNKNOWN_PLACE' end
        if not Reach.near(here, st.position, st.radius, st.bucket) then return nil, 'TOO_FAR', st.label end
        return {
            kind = 'stash', ref = { kind = 'stash', id = st.id }, id = st.id, label = st.label,
            position = st.position, radius = st.radius, bucket = st.bucket,
        }
    end
    local shop = Catalog.shops[intent.id]
    if not shop then return nil, 'UNKNOWN_PLACE' end
    if not Reach.near(here, shop.position, shop.radius, shop.bucket) then return nil, 'TOO_FAR', shop.label end
    return {
        kind = 'shop', id = shop.id, label = shop.label, position = shop.position, radius = shop.radius,
        bucket = shop.bucket, offers = shop.offers,
    }
end

--- Open the inventory of player `src`: the one path behind the typed
--- command, the key and the interaction key. The same checks as
--- FSX.command, in its order: the core link, this resource's registration
--- and a ready actor, always FSX.actor(src) and never anything a client
--- sent; then the rate limit, the place (in reach, from the server's own
--- position) and the bag itself. `intent` is nil (the ground) or
--- `{ kind = 'stash'|'shop', id }`, `{ kind = 'vehicle', net, part }`,
--- which shows the ground when that vehicle has nothing to open (with
--- `only`: opens nothing), or from
--- another resource `{ kind = 'any', id }` and `{ kind = 'person', panel }`.
--- `asked`: for another resource. Returns true once it is on its way.
-- player source -> token bucket for replies to players who cannot open
-- the inventory yet (no character, a server that is starting)
local knocks = {}
local KNOCK = { burst = 6, perSecond = 2 }
-- what stays in its place while the inventory is open (leave.distance)
local PLACES = { stash = true, shop = true, vehicle = true }

--- Tell `src` why the inventory did not open, at most a few times a
--- second: a client that is not ready cannot make the server talk freely.
local function refuse(src, text)
    local ok
    ok, knocks[src] = Bag.take(knocks[src] or Bag.bucket(KNOCK, GetGameTimer()), KNOCK, GetGameTimer())
    if ok then tell(src, text) end
end

local BOUND = { down = 'You cannot reach your bag now.', cuffed = 'Your hands are cuffed.', busy = 'Your hands are busy.' }

--- What a player reads whose bag stays closed, or nil. `asked`: another
--- resource opens it, and that one knows what the player is busy with.
local function bound(src, asked)
    local state = Player(src).state
    for key, text in pairs(BOUND) do
        if Config.shut[key] and state['fsx:' .. key] and not (asked and key == 'busy') then return text end
    end
    return nil
end

for key in pairs(BOUND) do
    AddStateBagChangeHandler('fsx:' .. key, nil, function(bag, _, value)
        local s = value and Config.shut[key] and Inv.sessions[tonumber(bag:match('^player:(%d+)$'))]
        if s and s.open then Inv.close(s, true) end
    end)
end

function Inv.open(src, intent, asked)
    if Inv.stopped or GetPlayerName(src) == nil then return end -- not a connected player
    local why = bound(src, asked)
    if why then return refuse(src, why) end
    if not Inv.linkReady then return refuse(src, 'The server is reconnecting. Try again in a moment.') end
    local _, unregistered = FSX.hasCapability('inventory.read')
    if unregistered and unregistered.code == 'NOT_READY' then
        return refuse(src, 'The server is still starting. Try again in a moment.')
    end
    local actor = FSX.actor(src)
    if not actor then return refuse(src, 'Select a character first.') end
    local s = Inv.session(src)
    if not Inv.admit(s) then return tell(src, 'Slow down a little.') end
    local ok, err = Inv.bind(s, actor)
    if not ok then
        return tell(src, ('Your bag is not available right now (%s).'):format(err and err.code or 'NOT_READY'))
    end
    if not Catalog.ready then Catalog.load() end
    local here = Reach.where(src)
    local panel
    if intent and intent.kind == 'vehicle' then
        local code
        panel, code = Trunk.panel(src, intent, here)
        if code then Inv.notice(src, { code = code }) end
        if not panel and intent.only then return end
        panel = panel or Inv.groundPanel(here)
    elseif intent then
        local code, label
        panel, code, label = placePanel(intent, here)
        if not panel then return Inv.notice(src, { code = code, label = label }) end
    else
        panel = Inv.groundPanel(here)
    end
    if here and PLACES[panel.kind] and panel.part ~= 'glovebox' then panel.start = here.pos end
    s.open, s.panel = true, panel
    Inv.want(s, 'open', true)
    Inv.ensureTick()
    return true
end

-- ------------------------------------------------------------ reach

--- Whether the player went further from where a place was opened than
--- leave.distance allows. A glovebox moves along with the player.
local function strayed(p, here)
    local most = Config.leave.distance
    return most > 0 and p.start ~= nil and Reach.dist(p.start, here.pos) > most
end

--- Whether player `s` is still in reach of its panel's container or shop.
function Inv.inReach(s, p, here)
    here = here or Reach.where(s.source)
    if not here or not p then return false end
    if p.kind == 'person' then return Search.inReach(p, here) end
    if strayed(p, here) then return false end
    if p.inside then return Pouch.carried(s, p) end
    if p.kind == 'stash' or p.kind == 'shop' then return Reach.near(here, p.position, p.radius, p.bucket) end
    if p.kind == 'vehicle' then return Trunk.near(s.source, p.entity, p.part, here) end
    if p.ref then
        local d = Drops.open[p.id]
        return d ~= nil and Reach.near(here, d.position, Config.reach.drop, d.bucket)
    end
    return true -- the empty ground is wherever the player is
end

--- Out of reach of a stash, a shop, a trunk or a person: the inventory
--- closes, or with leave.close off shows the ground instead, as it does out
--- of reach of a drop. An empty ground shows a drop that has
--- come into reach.
local function checkPanel(s, here)
    local p = s.panel
    if not p then return end
    if p.kind ~= 'ground' then
        if not Inv.inReach(s, p, here) then
            Inv.notice(s.source, { code = 'LEFT', label = p.label })
            if Config.leave.close and not p.inside then return Inv.close(s, true) end
            s.panel = Inv.groundPanel(here)
            Inv.want(s, nil, true)
        end
    elseif p.ref then
        if not Inv.inReach(s, p, here) then
            s.panel = Inv.groundPanel(here)
            Inv.want(s, nil, true)
        end
    else
        local d = Drops.nearest(here)
        if d then
            p.ref, p.id = { kind = 'drop', id = d.id }, d.id -- the same ground, no longer empty
            Inv.want(s, nil, true)
        end
    end
end

--- Whether the loop has work: an open panel to keep in reach, or open
--- drops to stream to players.
local function needsTick()
    if Drops.any() then return true end
    for _, s in pairs(Inv.sessions) do
        if s.open and s.panel and (s.panel.kind ~= 'ground' or s.panel.ref) then return true end
    end
    return false
end

local function streamAll()
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        if src then
            if FSX.actor(src) then
                Drops.stream(src, Reach.where(src))
            else
                Drops.forget(src, true)
            end
        end
    end
end

--- Start the loop if it has work: every Config.reach.tickMs it checks open
--- panels, and every Config.drops.streamMs it streams drops. It stops
--- when there is no work left.
function Inv.ensureTick()
    if Inv.ticking or Inv.stopped or not needsTick() then return end
    Inv.ticking = true
    CreateThread(function()
        local streamed = 0
        while not Inv.stopped and needsTick() do
            Wait(Config.reach.tickMs)
            if Inv.stopped then break end
            for src, s in pairs(Inv.sessions) do
                if s.open and s.panel then checkPanel(s, Reach.where(src)) end
            end
            streamed = streamed + Config.reach.tickMs
            if streamed >= Config.drops.streamMs then
                streamed = 0
                streamAll()
            end
        end
        Inv.ticking = false
    end)
end

-- ------------------------------------------------------------ events

local function sessionOf(actor)
    local src = type(actor) == 'table' and Inv.bySession[actor.sessionId]
    local s = src and Inv.sessions[src]
    if s and same(s.actor, actor) then return s end
    return nil
end

local function watch(event, handler, filter)
    local dispose, err = FSX.on(event, handler, filter)
    if dispose then
        disposers[#disposers + 1] = dispose
    else
        print(('[fsx_inventory] cannot watch %s: %s'):format(event, err and err.code or '?'))
    end
end

--- Send a ready player the places that show a help prompt, and the drops
--- near them.
local function welcome(src)
    if not FSX.actor(src) then return end
    Inv.send(src, 'targets', Catalog.targets())
    Pictures.send(src)
    Drops.streamed[src] = nil
    Drops.stream(src, Reach.where(src))
end

-- Bag changes made elsewhere (a purchase, a gift, another resource): read
-- again and push what changed to an open page.
watch('player.changed', function(e)
    local s = sessionOf(e.actor)
    if s and s.open then Inv.want(s, true) end
    for _, other in pairs(Inv.sessions) do -- who is searching them
        local p = other.open and other.panel
        if p and p.kind == 'person' and same(p.actor, e.actor) then Inv.want(other, nil, true) end
    end
end, { fields = { 'inventory' } })

if next(Config.bag.groups) then -- needs groups.read
    watch('player.changed', function(e)
        for _, id in ipairs(GetPlayers()) do
            if same(FSX.actor(tonumber(id)), e.actor) then Capacity.apply(tonumber(id)) end
        end
    end, { fields = { 'groups' } })
end

watch('player.resynced', function(e)
    local s = sessionOf(e.actor)
    if s and s.open then Inv.want(s, 'full', true) end
end)

watch('player.loaded', function(e)
    local src = type(e) == 'table' and int(e.source)
    if src then
        welcome(src)
        Capacity.apply(src)
    end
end)

-- The selection ended (logout, drop, repair failure): close the page and
-- forget the character's prompts and drops. An unsettled call stays keyed
-- by character until the player leaves.
watch('player.closed', function(e)
    local s = sessionOf(e.actor)
    local src = (s and s.source) or (type(e) == 'table' and int(e.source))
    if s then
        Inv.close(s, true)
        if s.using then
            Inv.send(s.source, 'useEnd', { token = s.using.token, code = 'CANCELLED' })
            s.using = nil
        end
        unbind(s)
    end
    if src then
        Inv.send(src, 'targets', {})
        Drops.forget(src, true)
    end
end)

watch('core.availability', function(e)
    Inv.linkReady = type(e) == 'table' and e.ready == true
    if Inv.linkReady then
        Catalog.load()
        Drops.load()
    end
end)

watch('observer.reset', function()
    for _, s in pairs(Inv.sessions) do
        if s.open then Inv.want(s, 'full', true) end
    end
    Drops.load()
end)

-- A stash or a drop changed: refresh the panels that show it. A drop that
-- has just opened is shown to players beside an empty ground in reach,
-- and streamed to players near it.
watch('inventory.container', function(e)
    local change = Drops.event(e)
    if not change then return end
    for src, s in pairs(Inv.sessions) do
        local p = s.open and s.panel
        if p then
            if change.kind == 'stash' then
                if p.ref and p.ref.kind == 'stash' and p.id == change.id and (change.characterId == nil or change.characterId == s.characterId) then
                    Inv.want(s, nil, true)
                end
            elseif p.ref and p.id == change.id and p.part == change.part then
                Inv.want(s, nil, true)
            elseif change.opened and p.kind == 'ground' and not p.ref then
                checkPanel(s, Reach.where(src))
            end
        end
    end
    if change.opened then
        local d = Drops.open[change.id]
        for _, id in ipairs(GetPlayers()) do
            local src = tonumber(id)
            local here = src and FSX.actor(src) and Reach.where(src)
            if here and d and here.bucket == d.bucket and Reach.dist(here.pos, d.position) <= Config.drops.streamRadius then
                Drops.stream(src, here)
            end
        end
        Inv.ensureTick()
    end
end)

-- A client (re)started its side of this resource: prompts and drops again.
RegisterNetEvent(EVENT .. 'hello', function()
    local src = int(source)
    local s = src and Inv.session(src)
    if not s or Inv.stopped then return end
    local now = GetGameTimer()
    if s.helloAt and now - s.helloAt < 5000 then return end
    s.helloAt = now
    Pictures.forget(src)
    s.items = nil
    welcome(src)
    Capacity.apply(src)
end)

Catalog.onLoad(function()
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        if src and FSX.actor(src) then Inv.send(src, 'targets', Catalog.targets()) end
    end
end)

AddEventHandler('playerDropped', function()
    local src = int(source)
    local s = src and Inv.sessions[src]
    if s then
        Ops.orphan(s) -- settled when the character is played again
        unbind(s)
        Inv.sessions[src] = nil
    end
    if src then
        Drops.streamed[src] = nil
        Pictures.forget(src)
        knocks[src] = nil
    end
end)

AddEventHandler('onResourceStop', function(name)
    if name ~= RES then return end
    for _, op in ipairs(Ops.unsettled()) do
        print(('[fsx_inventory] %s %s was unsettled when the resource stopped; check it in the operation history'):format(op.kind, op.id))
    end
    Inv.stopped = true
    for _, dispose in ipairs(disposers) do dispose() end
    disposers = {}
    for k in pairs(Inv.sessions) do Inv.sessions[k] = nil end
    for k in pairs(Inv.bySession) do Inv.bySession[k] = nil end
end)

Catalog.load()
Drops.load()
