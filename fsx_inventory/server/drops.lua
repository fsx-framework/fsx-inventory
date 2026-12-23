-- SPDX-License-Identifier: Apache-2.0
-- Open ground drops, as the core publishes them: this resource
-- watches inventory.container first, then reads FSX.inventory.drops page
-- by page, so no drop that opens or closes meanwhile is lost. Only the server knows
-- where drops are; each client is sent the drops near its own player, in
-- its own routing bucket, to draw as local props.

Drops = {
    open = {},     -- id -> { id, position, bucket, version }
    streamed = {}, -- player source -> { [id] = true } sent to that client
}

local closedDuringLoad = nil -- ids closed while the listing is read
local loading = false
local again = false -- a listing was asked for while one ran

--- Whether decimal string `a` is a later version than `b`.
local function newer(a, b)
    if #a ~= #b then return #a > #b end
    return a > b
end

local function dropId(v)
    return type(v) == 'string' and #v == 21 and v:match('^drop_[0-9a-f]+$') ~= nil
end
Drops.valid = dropId

local function add(id, position, bucket, version)
    local pos = Reach.vec(position)
    bucket = math.tointeger(tonumber(bucket))
    if not pos or not bucket or bucket < 0 or not Bag.boxVersion(version) then return nil end
    local d = Drops.open[id]
    if d then
        if newer(version, d.version) then d.version = version end
        return d
    end
    d = { id = id, position = pos, bucket = bucket, version = version }
    Drops.open[id] = d
    return d
end

Drops.add = add

local function remove(id)
    if not Drops.open[id] then return false end
    Drops.open[id] = nil
    for src, set in pairs(Drops.streamed) do
        if set[id] then
            set[id] = nil
            TriggerClientEvent(GetCurrentResourceName() .. ':drops', src, { remove = { id } })
        end
    end
    return true
end

--- An inventory.container event: track drops, and tell the inventory
--- which container changed. Returns the change for the inventory:
--- `{ kind = 'drop', id, closed, opened }`, `{ kind = 'stash', id,
--- characterId }` or `{ kind = 'vehicle', id, part }`, or nil.
function Drops.event(e)
    local c = type(e) == 'table' and type(e.container) == 'table' and e.container or nil
    if not c then return nil end
    if c.kind == 'stash' then
        return Bag.catalogKey(c.id) and { kind = 'stash', id = c.id, characterId = c.characterId } or nil
    end
    if c.kind == 'vehicle' and type(c.id) == 'string' then return { kind = 'vehicle', id = c.id, part = c.part } end
    if c.kind ~= 'drop' or not dropId(c.id) then return nil end
    if e.closed == true then
        if closedDuringLoad then closedDuringLoad[c.id] = true end
        remove(c.id)
        return { kind = 'drop', id = c.id, closed = true }
    end
    local version = type(e.version) == 'string' and e.version or nil
    local known = Drops.open[c.id] ~= nil
    if known then
        if version and newer(version, Drops.open[c.id].version) then Drops.open[c.id].version = version end
        return { kind = 'drop', id = c.id }
    end
    if e.position ~= nil and version and add(c.id, e.position, e.bucket, version) then
        return { kind = 'drop', id = c.id, opened = true }
    end
    -- A change to a drop this resource never saw open: read the list again.
    Drops.load()
    return { kind = 'drop', id = c.id }
end

--- Read every open drop, page by page.
function Drops.load()
    if loading then
        again = true
        return
    end
    loading, again = true, false
    closedDuringLoad = {}
    CreateThread(function()
        local cursor, pages, ok = nil, 0, true
        repeat
            pages = pages + 1
            local page, err = FSX.inventory.drops(cursor)
            if Inv.stopped then return end
            if not page then
                ok = false
                local code = err and err.code or 'UNAVAILABLE'
                -- UNAVAILABLE: the core link is down, which fsx_core reports;
                -- core.availability loads the drops when it is back.
                if code ~= 'UNSUPPORTED' and code ~= 'UNAVAILABLE' then
                    print(('[fsx_inventory] cannot list ground drops (%s)'):format(code))
                end
                break
            end
            for _, d in ipairs(type(page.items) == 'table' and page.items or {}) do
                if type(d) == 'table' and dropId(d.id) and not closedDuringLoad[d.id] and type(d.version) == 'string' then
                    add(d.id, d.position, d.bucket, d.version)
                end
            end
            cursor = type(page.nextCursor) == 'string' and page.nextCursor or nil
        until cursor == nil or pages >= 256
        loading, closedDuringLoad = false, nil
        if ok then Inv.ensureTick() end
        if again and ok then Drops.load() end
    end)
end

--- The nearest open drop within the drop reach of `here`, or nil.
function Drops.nearest(here)
    if not here then return nil end
    return Reach.nearest(here, Drops.open, Config.reach.drop)
end

--- Send player `src` the drops within the stream radius of `here` in its
--- bucket, nearest first, and take back those it no longer needs. Only
--- changes are sent. `here` nil takes everything back.
function Drops.stream(src, here)
    local have = Drops.streamed[src] or {}
    local want, list = {}, {}
    if here then
        for id, d in pairs(Drops.open) do
            if d.bucket == here.bucket then
                local dist = Reach.dist(here.pos, d.position)
                if dist <= Config.drops.streamRadius then list[#list + 1] = { d = d, dist = dist } end
            end
        end
        table.sort(list, function(a, b) return a.dist < b.dist or (a.dist == b.dist and a.d.id < b.d.id) end)
        for i = 1, math.min(#list, Config.drops.maxStreamed) do want[list[i].d.id] = list[i].d end
    end
    local adds, removes = {}, {}
    for id, d in pairs(want) do
        if not have[id] then adds[#adds + 1] = { id = id, x = d.position.x, y = d.position.y, z = d.position.z } end
    end
    for id in pairs(have) do
        if not want[id] then removes[#removes + 1] = id end
    end
    if #adds == 0 and #removes == 0 then return end
    table.sort(adds, function(a, b) return a.id < b.id end)
    table.sort(removes)
    local set = {}
    for id in pairs(want) do set[id] = true end
    Drops.streamed[src] = next(set) and set or nil
    TriggerClientEvent(GetCurrentResourceName() .. ':drops', src, { add = adds, remove = removes })
end

--- A player left or has no character: their client forgets every drop.
function Drops.forget(src, tell)
    if Drops.streamed[src] and tell then
        TriggerClientEvent(GetCurrentResourceName() .. ':drops', src, { reset = true })
    end
    Drops.streamed[src] = nil
end

function Drops.any()
    return next(Drops.open) ~= nil
end
