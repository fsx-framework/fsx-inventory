-- SPDX-License-Identifier: Apache-2.0
-- The size of each character's bag: Config.bag (settings bag.slots and
-- bag.mass), more for the groups it lists. Set when a character is loaded
-- and when its groups or the settings change; the core keeps it. A bag
-- that holds more than the new size keeps its old one until it fits.

Capacity = {}

local int = Bag.int
local busy = {} -- player source -> true
local off = false

--- Slots and grams for `actor`, whose bag has `inv` now. 0 leaves the size
--- to the core's configuration.
local function wanted(actor, inv)
    local slots, kg = Config.bag.slots, Config.bag.mass
    local more = Config.bag.groups or {}
    for _, m in ipairs(next(more) and FSX.player(actor, 'groups') or {}) do
        local g = more[m.groupId]
        if g and (int(m.grade) or 0) >= (g.grade or 0) then
            slots, kg = math.max(slots, g.slots or 0), math.max(kg, g.mass or 0)
        end
    end
    local grams = math.floor(kg * 1000 + 0.5)
    return slots > 0 and math.min(64, slots) or inv.slotLimit, grams > 0 and math.min(1000000, grams) or inv.massLimit
end

--- Bring the bag of player `src` to its size.
function Capacity.apply(src)
    local actor = not off and not Inv.stopped and not busy[src] and FSX.actor(src)
    local inv = actor and FSX.player(actor, 'inventory')
    if not inv then return end
    local slots, grams = wanted(actor, inv)
    if slots == inv.slotLimit and grams == inv.massLimit then return end
    busy[src] = true
    Settle.run(actor, function(id)
        return FSX.inventory.setBagLimit(actor, { slotLimit = slots, massLimitG = grams }, id)
    end, function(_, code)
        busy[src] = nil
        if code == 'FORBIDDEN' or code == 'UNSUPPORTED' then
            off = true
            print('[fsx_inventory] bags keep the size of the core\'s configuration: inventory.capacity is not granted')
        end
    end)
end

function Capacity.all()
    for _, id in ipairs(GetPlayers()) do Capacity.apply(tonumber(id)) end
end

FSXOptions.onChange(function(changed)
    if changed['bag.slots'] or changed['bag.mass'] then Capacity.all() end
end)

AddEventHandler('playerDropped', function() busy[int(source) or 0] = nil end)
