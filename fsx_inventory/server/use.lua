-- SPDX-License-Identifier: Apache-2.0
-- Using items: the core is asked first who performs the use; an item
-- without a handler resource plays the interruptible action here and calls
-- inventory.use only when it completes.
--
-- 1. A request (the Use button, the context menu, or hotbar keys 1-5 with
--    the bag closed) names a bag slot. The server checks that the item has
--    a use in the catalog, that the player is alive as the server sees
--    their ped, and that nothing else of theirs is in use or unsettled.
-- 2. FSX.inventory.requestUse names the slot (and a unique item's
--    instance). When the catalog's use names a handler resource (a
--    weapon script, say), that resource performs the use, with its own
--    action and consumption, and this screen only shows the bag again.
--    The open page closes first, so the handler's screens get the focus.
--    `dispatched = false` continues here.
-- 3. It sends the client a token and the action's duration (Config.items).
--    The client plays the animation and a progress bar, and cancels on
--    the cancel key, on damage or on death.
-- 4. Only when the client reports completion, no sooner than the duration
--    allows, does the server read the bag again and call
--    FSX.inventory.use with a fresh operation ID. On a committed receipt
--    the client applies the local effects, such as health.

Use = {}

local EVENT = GetCurrentResourceName() .. ':'
local int = Bag.int
local same = Ops.same

--- The action for an item: Config.items[id].use, else the default, with
--- its duration clamped and its words plain.
local function action(itemId)
    local hint = Config.items[itemId]
    local a = type(hint) == 'table' and type(hint.use) == 'table' and hint.use or Config.use.default
    local duration = int(a.duration) or Config.use.default.duration
    local health = int(a.health)
    return {
        duration = math.max(Config.use.minMs, math.min(Config.use.maxMs, duration)),
        label = Bag.plain(a.label, 48) or Config.use.default.label,
        health = health and health > 0 and math.min(health, 200) or nil,
    }
end
Use.action = action

local function token()
    return ('%08x%08x'):format(math.random(0, 0x7fffffff), math.random(0, 0x7fffffff))
end

local function stop(s, code)
    local u = s.using
    if not u then return end
    s.using = nil
    Inv.send(s.source, 'useEnd', { token = u.token, code = code })
end

--- Start the action for the stack in bag slot `slot`. Returns true, or nil
--- and a code the caller reports.
function Use.start(s, actor, stack)
    if s.using or s.dispatching or Ops.busy(s) then
        Ops.kick(s)
        return nil, 'BUSY'
    end
    if not Reach.alive(s.source, Config.use.deadHealth) then return nil, 'DEAD' end
    local a = action(stack.itemId)
    local u = {
        token = token(), slot = stack.slot, itemId = stack.itemId, instanceId = stack.instanceId, startedAt = GetGameTimer(),
        duration = a.duration, health = a.health, actor = actor, key = s.key,
    }
    s.using = u
    Inv.send(s.source, 'useStart', { token = u.token, itemId = u.itemId, label = a.label, duration = u.duration })
    -- A client that never answers does not hold the player forever.
    CreateThread(function()
        Wait(u.duration + Config.use.graceMs)
        if not Inv.stopped and Inv.sessions[s.source] == s and s.using == u and not u.finishing then stop(s, 'TIMEOUT') end
    end)
    return true
end

--- A notice about stack `stack`, with its label from the catalog.
local function tellUse(s, code, stack)
    local item = Catalog.item(stack.itemId)
    Inv.notice(s.source, { code = code, itemId = stack.itemId, label = stack.label or (item and item.label) or nil })
end

--- Why requestUse refused, as a code the page puts into words. A slot that
--- no longer holds the item is a changed bag.
local function refusal(err)
    local code = type(err) == 'table' and type(err.code) == 'string' and err.code or 'UNAVAILABLE'
    if code == 'INVALID_ARGUMENT' and err.retry == 'refresh' then return 'STATE_CHANGED' end
    return code
end

--- Ask the core who performs the use of `stack` (`{ slot, itemId,
--- instanceId?, label? }`, from the server's view or the player's own
--- client field; the core checks the slot either way). Returns true once
--- asked, or nil and BUSY or DEAD before anything is sent; later
--- refusals reach the player as notices.
function Use.request(s, actor, stack)
    if s.using or s.dispatching or Ops.busy(s) then
        Ops.kick(s)
        return nil, 'BUSY'
    end
    if not Reach.alive(s.source, Config.use.deadHealth) then return nil, 'DEAD' end
    local refused = Rules.problem({ source = s.source, action = 'use', itemId = stack.itemId, quantity = 1, instanceId = stack.instanceId })
    if refused then return nil, refused end
    local item = Catalog.item(stack.itemId)
    if item and item.handler and s.open then Inv.close(s, true) end -- its resource shows its own screens
    s.dispatching = true
    local src = s.source
    CreateThread(function()
        local answer, err = FSX.inventory.requestUse(actor, { slot = stack.slot, itemId = stack.itemId, instanceId = stack.instanceId })
        if Inv.stopped or Inv.sessions[src] ~= s then return end
        s.dispatching = nil
        if not same(FSX.actor(src), actor) then return end -- the selection changed meanwhile
        if not answer then
            tellUse(s, refusal(err), stack)
            if s.open then Inv.want(s, 'full') end
            return
        end
        if answer.dispatched == true then
            -- The handler resource did it (or said why not, to the player).
            if s.open then Inv.want(s, true) end
            return
        end
        local ok, code = Use.start(s, actor, stack)
        if not ok then tellUse(s, code, stack) end
    end)
    return true
end

local USE = {
    done = function(s, op, receipt)
        if receipt.status == 'committed' then
            Inv.send(s.source, 'used', { itemId = op.input.itemId, health = op.extra.health })
        else
            Inv.notice(s.source, { code = receipt.reason or receipt.status:upper(), itemId = op.input.itemId })
        end
        if s.open then Inv.want(s, true) end
    end,
    refused = function(s, op, code)
        Inv.notice(s.source, { code = code, itemId = op.input.itemId })
    end,
}

-- The Use button or the context menu: the slot the page shows.
RegisterNetEvent(EVENT .. 'use', function(payload)
    local s, actor = Inv.pageRequest(int(source))
    if not s then return end
    Queue.after(s, actor, function(actor)
        local input, code = Checks.use(payload, s.view, Catalog.usable)
        if not input then
            Inv.result(s, { ok = false, code = code, kind = 'use' })
            if code == 'STALE_VIEW' then Inv.want(s, 'full') end
            return
        end
        local stack = Bag.stack(s.view, input.slot)
        local ok, err = Use.request(s, actor, stack)
        if not ok then Inv.result(s, { ok = false, code = err, kind = 'use' }) end
    end)
end)

--- A hotbar request: slot n alone, or `{ slot, itemId, instanceId? }` from
--- the player's own `inventory` client field, which spares
--- listing the bag here: the core checks that the slot holds the item.
local function hotbarRequest(request)
    if type(request) ~= 'table' then
        local n = int(request)
        return n and n >= 1 and n <= 5 and n or nil, nil
    end
    local n = int(request.slot)
    if not n or n < 1 or n > 5 or not Bag.catalogKey(request.itemId)
        or (request.instanceId ~= nil and not Bag.instance(request.instanceId)) then
        return nil
    end
    return n, { slot = n, itemId = request.itemId, instanceId = request.instanceId }
end

-- Hotbar keys 1-5, with the bag closed: show slots 1-5, then use slot n.
RegisterNetEvent(EVENT .. 'hotbar', function(request)
    local src = int(source)
    local n, claim = hotbarRequest(request)
    if not src or not n or Inv.stopped then return end
    local actor = FSX.actor(src)
    if not actor then return end -- not a ready player: nothing happens
    local s = Inv.session(src)
    if s.open or not Inv.admit(s) then return end
    if not Inv.bind(s, actor) then return end
    if claim then
        -- The client showed the strip itself, from its field.
        if Catalog.ready and not Catalog.usable(claim.itemId) then return tellUse(s, 'NOT_USABLE', claim) end
        local ok, err = Use.request(s, actor, claim)
        if not ok then tellUse(s, err, claim) end
        return
    end
    CreateThread(function()
        local page = FSX.inventory.list(actor, nil)
        if Inv.stopped or Inv.sessions[src] ~= s or not page or not Bag.version(page.version) then return end
        if not same(FSX.actor(src), actor) then return end -- the selection changed meanwhile
        local slots, shown = {}, {}
        for _, it in ipairs(type(page.items) == 'table' and page.items or {}) do
            local slot, quantity = int(it.slot), int(it.quantity)
            if slot and slot >= 1 and slot <= 5 and quantity and quantity > 0 and Bag.catalogKey(it.itemId) then
                shown[it.itemId] = true
                slots[#slots + 1] = {
                    slot = slot, itemId = it.itemId, label = Bag.label(it.label), quantity = quantity,
                    instanceId = Bag.instance(it.instanceId),
                }
            end
        end
        Inv.send(src, 'hotbar', { slots = slots, active = n, items = Catalog.forPage(shown) })
        local stack
        for _, it in ipairs(slots) do
            if it.slot == n then stack = it end
        end
        if not stack then return end
        if not Catalog.usable(stack.itemId) then
            return Inv.notice(src, { code = 'NOT_USABLE', itemId = stack.itemId, label = stack.label })
        end
        local ok, err = Use.request(s, actor, stack)
        if not ok then Inv.notice(src, { code = err, itemId = stack.itemId, label = stack.label }) end
    end)
end)

-- The client finished the action: now the core decides.
RegisterNetEvent(EVENT .. 'useDone', function(tok)
    local src = int(source)
    local s = src and Inv.sessions[src]
    local u = s and s.using
    if not u or type(tok) ~= 'string' or tok ~= u.token or u.finishing then return end
    if GetGameTimer() - u.startedAt < u.duration - Config.use.toleranceMs then
        return stop(s, 'TOO_SOON') -- faster than the action can be
    end
    local actor = FSX.actor(src)
    if not same(actor, u.actor) then return stop(s, 'CANCELLED') end
    if not Reach.alive(src, Config.use.deadHealth) then return stop(s, 'DEAD') end
    u.finishing = true
    CreateThread(function()
        -- The bag may have changed during the action: use the slot as it is now.
        local view = Inv.readBag(actor)
        if Inv.stopped or Inv.sessions[src] ~= s or s.using ~= u then return end
        s.using = nil
        local stack = view and Bag.stack(view, u.slot)
        if not stack or stack.itemId ~= u.itemId or (u.instanceId and stack.instanceId ~= u.instanceId) then
            return Inv.notice(src, { code = view and 'STATE_CHANGED' or 'UNAVAILABLE', itemId = u.itemId })
        end
        local input = { slot = u.slot, itemId = u.itemId, expectedVersion = view.version, instanceId = stack.instanceId }
        local ok, err = Ops.start(s, actor, 'use', input, FSX.inventory.use,
            { done = USE.done, refused = USE.refused, extra = { health = u.health } })
        if not ok then Inv.notice(src, { code = err, itemId = u.itemId }) end
    end)
end)

-- The player stopped it (the cancel key, damage, death): nothing is used.
RegisterNetEvent(EVENT .. 'useCancel', function(tok)
    local src = int(source)
    local s = src and Inv.sessions[src]
    local u = s and s.using
    if u and type(tok) == 'string' and tok == u.token and not u.finishing then s.using = nil end
end)
