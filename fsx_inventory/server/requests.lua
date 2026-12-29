-- SPDX-License-Identifier: Apache-2.0
-- Requests that open the inventory and move items: the typed command, the
-- key, the interaction key, moves inside the bag, transfers between the
-- bag and the second panel, drops onto the empty ground, and closing.
--
-- Every client event is a request only. The actor always comes from
-- FSX.actor(source); a request is checked against the server's own views
-- (Checks), names containers only as 'bag' and 'panel', and is sent only
-- while the player is in reach of the panel, measured again on the
-- server. Positions never come from a client.

local EVENT = GetCurrentResourceName() .. ':'
local int = Bag.int

-- Typed: /inventory in chat or `inventory` in F8. The SDK has already
-- checked the link, the registration and the actor; Inv.open checks them
-- again with the rest, exactly as for the key.
FSX.command(Config.command, function(ctx)
    Inv.open(ctx.source, nil)
end)

-- The key (client/main.lua). The player is `source`, and Inv.open finds
-- their actor itself; `target` at most names a vehicle beside them, which
-- vehicle.lua checks from the server's own view.
RegisterNetEvent(EVENT .. 'request', function(target)
    local src = int(source)
    if src then Inv.open(src, type(target) == 'table' and { kind = 'vehicle', net = target.net, part = target.part } or nil) end
end)

-- The interaction key near a stash or a shop: the client names which, and
-- the server checks that it exists and that the player is in reach.
RegisterNetEvent(EVENT .. 'interact', function(target)
    local src = int(source)
    if not src or type(target) ~= 'table' or (target.kind ~= 'stash' and target.kind ~= 'shop')
        or not Bag.catalogKey(target.id) then
        return
    end
    Inv.open(src, { kind = target.kind, id = target.id })
end)

RegisterNetEvent(EVENT .. 'close', function()
    local s = Inv.sessions[int(source) or 0]
    if s then Inv.close(s, false) end
end)

-- ------------------------------------------------------------ moves
--
-- A move, a transfer, a swap and a drop go through the player's queue
-- (queue.lua). Each is checked when its turn comes, against what is in the
-- containers then.

--- The session of a page that asks for a move, or nil: the page is told
--- when it asks too fast, so that it takes the move back.
local function mover(src, kind, payload)
    local s = src and Inv.sessions[src]
    if not s or Inv.stopped or not s.open or type(payload) ~= 'table' then return nil end
    local seq = int(payload.seq)
    local ok
    ok, s.moves = Bag.take(s.moves, Config.rate.moves, GetGameTimer())
    if not ok then
        Inv.result(s, { ok = false, code = 'RATE_LIMITED', kind = kind, seq = seq, upTo = seq })
        return nil
    end
    if not Inv.shown(s) then return nil end
    return s, seq
end

--- One saved call as the end of a request: `apply(receipt)` gives the new
--- views once the core has committed it.
function Queue.save(s, actor, kind, input, send, finish, apply)
    local ok, err = Ops.start(s, actor, kind, input, send, {
        done = function(who, _, receipt)
            -- the core tells nobody about a move inside the bag
            if kind == 'move' and receipt.status == 'committed' then TriggerEvent(GetCurrentResourceName() .. ':moved', who.source) end
            -- Settled later, after the player came back: show what it left.
            if who ~= s or not s.job then return Inv.want(who, 'full', true) end
            if receipt.status ~= 'committed' then
                return finish({ ok = false, code = receipt.reason or receipt.status:upper() })
            end
            finish(apply(receipt))
        end,
        refused = function(who, _, code)
            if who ~= s or not s.job then return Inv.want(who, 'full', true) end
            finish({ ok = false, code = code })
        end,
    })
    if not ok then finish({ ok = false, code = err }) end
end

RegisterNetEvent(EVENT .. 'move', function(payload)
    local s, seq = mover(int(source), 'move', payload)
    if not s then return end
    Queue.add(s, { kind = 'move', seq = seq, run = function(actor, finish)
        local input, code = Bag.checkMove(payload, s.view)
        if not input then return finish({ ok = false, code = code }) end
        Queue.save(s, actor, 'move', input, FSX.inventory.move, finish, function()
            local now = Views.step({ bag = s.view }, {
                from = 'bag', fromSlot = input.fromSlot, to = 'bag', toSlot = input.toSlot, quantity = input.quantity,
            }, Catalog.mass)
            return { ok = true, bag = now.bag }
        end)
    end })
end)

--- Why the panel `p` cannot be reached into now, or nil. Out of reach, it
--- turns back into the ground where the player stands.
function Inv.panelProblem(s, p)
    if not Reach.alive(s.source, Config.use.deadHealth) then return 'DEAD' end
    if Inv.inReach(s, p) then return nil end
    if s.open and s.panel == p then
        s.panel = Inv.groundPanel(Reach.where(s.source))
        s.need = s.need or {}
        s.need.panel = true
    end
    return 'TOO_FAR'
end

--- The panel after a change to its contents: a pile without items is gone.
function Inv.panelAfter(p, view)
    if p.kind == 'ground' and #view.items == 0 then
        p.ref, p.id = nil, nil
        return Inv.groundEmpty()
    end
    return view
end

RegisterNetEvent(EVENT .. 'transfer', function(payload)
    local s, seq = mover(int(source), 'transfer', payload)
    if not s then return end
    local p = s.panel
    Queue.add(s, { kind = 'transfer', seq = seq, panel = p, run = function(actor, finish)
        if not p or not p.ref or not p.view then return finish({ ok = false, code = 'NOT_A_CONTAINER' }) end
        local problem = Inv.panelProblem(s, p)
        if problem then return finish({ ok = false, code = problem }) end
        local views = { bag = s.view, panel = p.view }
        local input, code = Checks.transfer(payload, views)
        code = code or Rules.move(s, 'transfer', Bag.stack(views[input.from], input.fromSlot), input.quantity, input.from, input.to, p)
        if code then return finish({ ok = false, code = code }) end
        local refs = { bag = { kind = 'bag' }, panel = p.ref }
        Queue.save(s, actor, 'transfer', {
            from = refs[input.from], fromSlot = input.fromSlot, to = refs[input.to], toSlot = input.toSlot,
            itemId = input.itemId, quantity = input.quantity, fromVersion = input.fromVersion, toVersion = input.toVersion,
            instanceId = input.instanceId,
        }, FSX.inventory.transfer, finish, function()
            local now = Views.step(views, input, Catalog.mass)
            return { ok = true, bag = now.bag, panel = Inv.panelAfter(p, now.panel) }
        end)
    end })
end)

--- The pile that a drop has just made, from the core's answer. It is
--- tracked at once, so reach holds before the core's event comes.
local function newPile(s, p, input, receipt)
    local r = type(receipt.result) == 'table' and receipt.result or {}
    if not Drops.valid(r.dropId) then return nil end
    local version = type(r.version) == 'string' and r.version or '1'
    local d = Drops.add(r.dropId, input.position, input.bucket, version)
    if not d then return nil end
    p.ref, p.id = { kind = 'drop', id = d.id }, d.id
    Drops.stream(s.source, Reach.where(s.source))
    Inv.ensureTick()
    local empty = Inv.groundEmpty()
    empty.empty, empty.droppable, empty.version, empty.closed = nil, nil, version, false
    local stack = {}
    for k, v in pairs(Bag.stack(s.view, input.fromSlot)) do stack[k] = v end
    stack.quantity = input.quantity
    return Views.with(empty, { [1] = stack }, version, Catalog.mass)
end

-- Onto the empty ground: a new drop at the player's feet, where the
-- server sees them.
RegisterNetEvent(EVENT .. 'drop', function(payload)
    local s, seq = mover(int(source), 'drop', payload)
    if not s then return end
    local p = s.panel
    Queue.add(s, { kind = 'drop', seq = seq, panel = p, run = function(actor, finish)
        if not p or p.kind ~= 'ground' then return finish({ ok = false, code = 'NOT_A_CONTAINER' }) end
        if p.ref then return finish({ ok = false, code = 'STALE_VIEW' }) end -- a drop is already here
        local problem = Inv.panelProblem(s, p)
        if problem then return finish({ ok = false, code = problem }) end
        local input, code = Checks.drop(payload, s.view)
        code = code or Rules.move(s, 'drop', Bag.stack(s.view, input.fromSlot), input.quantity, 'bag', 'panel', p)
        if code then return finish({ ok = false, code = code }) end
        local here = Reach.where(s.source)
        if not here then return finish({ ok = false, code = 'NO_POSITION' }) end
        input.position = Reach.feet(here.pos, Config.reach.feet)
        input.bucket = here.bucket
        Queue.save(s, actor, 'drop', input, FSX.inventory.drop, finish, function(receipt)
            local pile = newPile(s, p, input, receipt)
            local left = Bag.stack(s.view, input.fromSlot).quantity - input.quantity
            local stack = false
            if left > 0 then
                stack = {}
                for k, v in pairs(Bag.stack(s.view, input.fromSlot)) do stack[k] = v end
                stack.quantity = left
            end
            local version = type(receipt.result) == 'table' and receipt.result.bagVersion
            return {
                ok = true, panel = pile,
                bag = Views.with(s.view, { [input.fromSlot] = stack }, Bag.version(version) and version or Views.after(s.view.version), Catalog.mass),
            }
        end)
    end })
end)

RegisterNetEvent(EVENT .. 'swap', function(payload)
    local s, seq = mover(int(source), 'swap', payload)
    if not s then return end
    local p = (payload.from == 'panel' or payload.to == 'panel') and s.panel or nil
    Queue.add(s, { kind = 'swap', seq = seq, panel = p, run = function(actor, finish)
        Swap.run(s, actor, p, payload, finish)
    end })
end)
