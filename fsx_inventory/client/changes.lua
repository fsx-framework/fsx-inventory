-- SPDX-License-Identifier: Apache-2.0
-- What came into or left the bag, shown as small cards while it is
-- closed: the difference between two states of the player's own
-- `inventory` client field of the client SDK. Without that field in the core's
-- [adapter] client_fields nothing shows. A move inside the bag changes no
-- count, so it shows nothing; nor does the first state of a character.

InvChanges = {}

local held = nil -- item ID -> count, or nil before the first state

--- `{ [itemId] = { count, label } }` of a field value, or nil when the
--- adapter does not track the bag.
function InvChanges.count(inv)
    if type(inv) ~= 'table' or type(inv.items) ~= 'table' then return nil end
    local out = {}
    for _, it in ipairs(inv.items) do
        local n = math.tointeger(it.quantity)
        if type(it.itemId) == 'string' and n then
            local entry = out[it.itemId] or { count = 0, label = type(it.label) == 'string' and it.label:sub(1, 96) or it.itemId }
            entry.count = entry.count + n
            out[it.itemId] = entry
        end
    end
    return out
end

--- What changed from `before` to `after`: `{ itemId, label, delta }`, the
--- arrivals first, each in item order.
function InvChanges.diff(before, after)
    local out = {}
    for id, now in pairs(after) do
        local delta = now.count - (before[id] and before[id].count or 0)
        if delta ~= 0 then out[#out + 1] = { itemId = id, label = now.label, delta = delta } end
    end
    for id, was in pairs(before) do
        if not after[id] then out[#out + 1] = { itemId = id, label = was.label, delta = -was.count } end
    end
    table.sort(out, function(a, b)
        if (a.delta > 0) ~= (b.delta > 0) then return a.delta > 0 end
        return a.itemId < b.itemId
    end)
    return out
end

local function read()
    local now = InvChanges.count(FSX.client.get('inventory'))
    local before = held
    held = now
    if not now or not before or InvClient.open or not Config.changes.enabled then return end
    local list = InvChanges.diff(before, now)
    if #list > 0 then InvClient.send({ type = 'changes', changes = { list = list, showMs = Config.changes.showMs } }) end
end

FSX.client.on('changed', function(fields)
    for _, name in ipairs(fields) do
        if name == 'inventory' then return read() end
    end
end)

FSX.client.on('unloaded', function() held = nil end)
