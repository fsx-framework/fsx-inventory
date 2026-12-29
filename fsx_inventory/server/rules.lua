-- SPDX-License-Identifier: Apache-2.0
-- What other resources may ask of this one (docs/scripting.md): refuse an
-- action before it is saved, open, close and ask about a player's
-- inventory. The checks are also where this package's own rule sits: a bag
-- cannot go into a bag.

Rules = {}

local checks = {} -- { resource, fn }

--- Whether every check lets the action pass, else a code. `what` is
--- `{ source, action, itemId, quantity, instanceId?, from?, to? }`, the
--- places as `{ kind, id }`.
function Rules.problem(what)
    for _, check in ipairs(checks) do
        local ok, answer = pcall(check.fn, what)
        if not ok then
            print(('[fsx_inventory] a check of %s failed: %s'):format(check.resource, tostring(answer)))
            return 'UNAVAILABLE'
        end
        if answer == false then return 'REFUSED' end
    end
    return nil
end

--- A panel as another resource sees it.
function Rules.place(p)
    if not p then return { kind = 'bag' } end
    if p.inside then return { kind = 'item', id = p.inside } end
    return { kind = p.ref and p.ref.kind == 'stash' and 'stash' or p.kind, id = p.id, part = p.part }
end

--- Why `stack` cannot go from one side to the other of session `s`, or nil.
function Rules.move(s, action, stack, quantity, from, to, p)
    if p and p.inside and to == 'panel' and from ~= 'panel' and Pouch.of(stack.itemId) then return 'BAG_IN_BAG' end
    if from == to or #checks == 0 then return nil end
    return Rules.problem({
        source = s.source, action = action, itemId = stack.itemId, quantity = quantity, instanceId = stack.instanceId,
        from = Rules.place(from == 'panel' and p or nil), to = Rules.place(to == 'panel' and p or nil),
    })
end

exports('addCheck', function(fn)
    local kind = type(fn)
    if kind ~= 'function' and kind ~= 'table' then return false end
    checks[#checks + 1] = { resource = GetInvokingResource() or GetCurrentResourceName(), fn = fn }
    return true
end)

exports('open', function(source) Inv.open(Bag.int(source) or 0, nil, true) end)

exports('openStash', function(source, stashId)
    if not Bag.catalogKey(stashId) then return false end
    return Inv.open(Bag.int(source) or 0, { kind = 'any', id = stashId }, true) == true
end)

exports('openVehicle', function(source, netId, part)
    return Inv.open(Bag.int(source) or 0, { kind = 'vehicle', net = netId, part = part or 'trunk', only = true }, true) == true
end)

exports('addVehicleStash', function(fn)
    local kind = type(fn)
    if kind ~= 'function' and kind ~= 'table' then return false end
    Trunk.lend(GetInvokingResource() or GetCurrentResourceName(), fn)
    return true
end)

exports('search', function(source, target, forced)
    return Search.open(Bag.int(source) or 0, Bag.int(target) or 0, forced ~= false) == true
end)

exports('close', function(source)
    local s = Inv.sessions[Bag.int(source) or 0]
    if not s or not s.open then return false end
    Inv.close(s, true)
    return true
end)

exports('isOpen', function(source)
    local s = Inv.sessions[Bag.int(source) or 0]
    return s ~= nil and s.open == true
end)

AddEventHandler('onResourceStop', function(name)
    for i = #checks, 1, -1 do
        if checks[i].resource == name then table.remove(checks, i) end
    end
    Trunk.forget(name)
end)

-- One of an item's own buttons (items.lua). This only checks that the
-- player holds the item, then says so to the server's scripts:
--   AddEventHandler('fsx_inventory:button', function(source, button) ... end)
-- with `{ id, itemId, slot, quantity, instanceId? }`.
RegisterNetEvent(GetCurrentResourceName() .. ':press', function(payload)
    local s, actor = Inv.pageRequest(Bag.int(source))
    if not s then return end
    Queue.after(s, actor, function()
        local input, code = Checks.use(payload, s.view, function() return true end)
        local list = input and (Config.items[input.itemId] or {}).buttons
        local button = type(list) == 'table' and list[Bag.int(payload.index) or 0]
        if not button then
            Inv.result(s, { ok = false, code = code or 'INVALID_ARGUMENT' })
            if code == 'STALE_VIEW' then Inv.want(s, 'full') end
            return
        end
        local stack = Bag.stack(s.view, input.slot)
        if button.close then Inv.close(s, true) end
        TriggerEvent(GetCurrentResourceName() .. ':button', s.source, {
            id = button.id, itemId = stack.itemId, slot = stack.slot, quantity = stack.quantity, instanceId = stack.instanceId,
        })
    end)
end)
