-- SPDX-License-Identifier: Apache-2.0
-- Durable calls that belong to no request of a player's page: the size of
-- a bag, the storage of a bag item, and what a search takes from another
-- character. Each keeps its operation ID until the core has answered for it.

Settle = {}

local function ending(receipt, cb)
    if receipt.status == 'committed' then return cb(receipt) end
    cb(nil, receipt.reason or tostring(receipt.status):upper())
end

--- Run `call(id)`, an SDK call without a callback, for `actor` (nil: this
--- resource itself) and end with `cb(receipt)` once committed, or
--- `cb(nil, code)`. An answer that got lost is asked for again.
function Settle.run(actor, call, cb)
    CreateThread(function()
        local id, problem = FSX.operation.new(actor)
        if not id then return cb(nil, problem and problem.code or 'UNAVAILABLE') end
        local receipt, err = call(id)
        if receipt then return ending(receipt, cb) end
        local code = err and err.code or 'UNAVAILABLE'
        if Ops.definite(code) then return cb(nil, code) end
        for _, delay in ipairs(Config.settle.delaysMs) do
            receipt = FSX.operation.resolve(actor, id)
            if receipt then return ending(receipt, cb) end
            Wait(delay)
        end
        print(('[fsx_inventory] %s could not be settled (%s); check it in the operation history'):format(id, code))
        cb(nil, 'PENDING')
    end)
end
