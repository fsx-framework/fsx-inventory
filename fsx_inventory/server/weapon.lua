-- SPDX-License-Identifier: Apache-2.0
-- What the menu of a weapon in the bag offers besides using it: take an
-- attachment off, or its rounds out. The package that uses the item (its
-- `use.handler` in the core's configuration) does both and tells the
-- player how it went; this only names the stack, from the server's own
-- view of the bag. That package exports, on the server:
--   detach(source, instanceId, attachment)   true when it took the request
--   unload(source, instanceId)               the same, for the rounds

local EVENT = GetCurrentResourceName() .. ':'

RegisterNetEvent(EVENT .. 'strip', function(payload)
    local s, actor = Inv.pageRequest(Bag.int(source))
    if not s then return end
    Queue.after(s, actor, function()
        local stack, code = Checks.use(payload, s.view, function() return true end)
        if not stack or not stack.instanceId then
            Inv.result(s, { ok = false, code = code or 'INVALID_ARGUMENT' })
            if code == 'STALE_VIEW' then Inv.want(s, 'full') end
            return
        end
        local item = Catalog.items[stack.itemId]
        local handler = item and item.handler
        if not handler or GetResourceState(handler) ~= 'started' then
            return Inv.result(s, { ok = false, code = 'UNSUPPORTED' })
        end
        local attachment = payload.attachment
        local ok, started = pcall(function()
            if attachment == '' then return exports[handler]:unload(s.source, stack.instanceId) end
            return exports[handler]:detach(s.source, stack.instanceId, attachment)
        end)
        if not ok or started ~= true then Inv.result(s, { ok = false, code = 'UNAVAILABLE' }) end
    end)
end)
