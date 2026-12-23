-- SPDX-License-Identifier: Apache-2.0
-- Items that hold items: a backpack, a case. An item with `bag` in
-- items.lua that is `unique` in the core's configuration gets a stash of
-- its own the first time it is opened, named after that one item, so its
-- contents go wherever it goes. It opens from the player's own bag only.

Pouch = {}

local int = Bag.int

--- The size of what `itemId` holds: `{ slots, grams }`, or nil.
function Pouch.of(itemId)
    local hint = Config.items[itemId]
    local bag = type(hint) == 'table' and hint.bag
    if type(bag) ~= 'table' then return nil end
    local slots, kg = int(bag.slots), tonumber(bag.mass)
    if not slots or slots < 1 or slots > 64 or not kg or kg <= 0 or kg > 1000 then return nil end
    return { slots = slots, grams = math.max(1, math.floor(kg * 1000 + 0.5)) }
end

--- The stash that belongs to one item, or nil.
local function stashOf(instanceId)
    local id = type(instanceId) == 'string' and 'bag.' .. instanceId:lower()
    return id and Bag.catalogKey(id) and id or nil
end

--- Whether the player of `s` still carries the item whose bag `p` shows.
function Pouch.carried(s, p)
    for _, stack in ipairs(s.view and s.view.items or {}) do
        if stack.instanceId == p.inside then return true end
    end
    return false
end

--- Give the item its stash, or its new size after items.lua changed. For
--- the reading thread. Returns true, or nil and an error.
function Pouch.define(p)
    local done = promise.new()
    Settle.run(nil, function(id)
        return FSX.stash.define({ stashId = p.id, label = Bag.plain(p.label, 48), slotLimit = p.size.slots, massLimitG = p.size.grams }, id)
    end, function(receipt, code)
        done:resolve({ ok = receipt ~= nil, code = code })
    end)
    local r = Citizen.Await(done)
    if r.ok then return true end
    print(('[fsx_inventory] the storage of %s could not be made (%s): it needs stash.manage, "@fsx_inventory" in stashes and room in stash_limit'):format(p.itemId, r.code))
    return nil, { code = r.code == 'FORBIDDEN' and 'UNSUPPORTED' or r.code }
end

--- Whether the stash as read has the size of items.lua.
function Pouch.fits(p, view)
    return view.slotLimit == p.size.slots and view.massLimit == p.size.grams
end

RegisterNetEvent(GetCurrentResourceName() .. ':openItem', function(payload)
    local s, actor = Inv.pageRequest(int(source))
    if not s then return end
    Queue.after(s, actor, function()
        local input, code = Checks.use(payload, s.view, function() return true end)
        local size = input and Pouch.of(input.itemId)
        local id = size and stashOf(input.instanceId)
        if not id then
            Inv.result(s, { ok = false, code = code or 'UNSUPPORTED' })
            if code == 'STALE_VIEW' then Inv.want(s, 'full') end
            return
        end
        s.panel = {
            kind = 'stash', id = id, ref = { kind = 'stash', id = id }, inside = input.instanceId, itemId = input.itemId,
            label = Bag.stack(s.view, input.slot).label, size = size,
        }
        Inv.want(s, nil, true)
        Inv.ensureTick()
    end)
end)
