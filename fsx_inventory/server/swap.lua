-- SPDX-License-Identifier: Apache-2.0
-- Two whole stacks change places. The core has no swap of its own,
-- so it is three ordinary calls, one after another: the first stack goes
-- aside to a free slot, the second takes its place, and
-- the first follows into the second's old slot. Each is a durable call of
-- its own with its own checks in the core, so a swap that stops part way
-- has lost nothing: when the second call is refused the first stack goes
-- back, and the page is always sent what is really there.
--
-- Each call names the version the previous one left; if anything else
-- touched the container meanwhile the core answers STATE_CHANGED and the
-- swap stops.

local int = Bag.int
local MAX_QTY = 100 -- units per call, the core's limit

Swap = {}

local function freeSlot(view)
    for slot = 1, view.slotLimit do
        if not Bag.stack(view, slot) then return slot end
    end
    return nil
end

--- Grams of a stack, or nil when the catalog has no mass for it.
local function massOf(stack)
    local unit = Catalog.mass(stack.itemId)
    return unit and unit * stack.quantity or nil
end

--- Whether `view` can hold `stack` as well for a moment. Unknown masses
--- are left to the core.
local function fits(view, stack)
    local mass = massOf(stack)
    return not mass or not view.mass or view.mass + mass <= view.massLimit
end

--- The steps of a swap from the page's request and the server's views
--- `{ bag, panel }`: a list of `{ from, fromSlot, to, toSlot, stack }`, or
--- nil and a code. `ground` says that the panel is a pile, which closes when
--- it is emptied.
function Swap.plan(payload, views, ground)
    if type(payload) ~= 'table' then return nil, 'INVALID_ARGUMENT' end
    local from, to = payload.from, payload.to
    if (from ~= 'bag' and from ~= 'panel') or (to ~= 'bag' and to ~= 'panel') then return nil, 'INVALID_ARGUMENT' end
    if not views.bag then return nil, 'NOT_READY' end
    local withPanel = from == 'panel' or to == 'panel'
    if withPanel and not views.panel then return nil, 'NOT_A_CONTAINER' end
    local fromSlot, toSlot = int(payload.fromSlot), int(payload.toSlot)
    if not fromSlot or not toSlot or (from == to and fromSlot == toSlot) then return nil, 'INVALID_ARGUMENT' end
    local a, b = Bag.stack(views[from], fromSlot), Bag.stack(views[to], toSlot)
    if not a or not b or a.itemId ~= payload.fromItem or b.itemId ~= payload.toItem then return nil, 'STALE_VIEW' end
    if a.quantity > MAX_QTY or b.quantity > MAX_QTY then return nil, 'SLOT_TAKEN' end
    if from ~= to and (not fits(views[to], a) and not fits(views[from], b)) then return nil, 'NO_CAPACITY' end
    -- The first stack waits in the container it goes to, else in its own:
    -- wherever a slot is free and both fit for a moment. A pile's only
    -- stack must not leave it before the other has come in.
    local last = ground and from ~= to and #views.panel.items == 1
    local aside, spare
    for _, side in ipairs(from == to and { from } or { to, from }) do
        local slot = freeSlot(views[side])
        if slot and (from == to or fits(views[side], side == to and a or b)) and not (last and side ~= 'panel') then
            aside, spare = side, slot
            break
        end
    end
    if not aside then return nil, 'NO_SWAP_ROOM' end
    return {
        { from = from, fromSlot = fromSlot, to = aside, toSlot = spare, stack = a },
        { from = to, fromSlot = toSlot, to = from, toSlot = fromSlot, stack = b },
        { from = aside, fromSlot = spare, to = to, toSlot = toSlot, stack = a },
    }
end

local call

--- Step `n` was refused: put the first stack back where it came from if
--- it is the only one that moved, and say why.
local function stopped(job, n, code)
    if n == 2 and not job.back then
        local first = job.steps[1]
        job.back = code
        job.steps = { { from = first.to, fromSlot = first.toSlot, to = first.from, toSlot = first.fromSlot, stack = first.stack } }
        return call(job, 1)
    end
    job.finish({ ok = false, code = job.back or code })
end

--- One step as an SDK call: its kind, the function and the input.
local function request(job, step)
    local st, views = step.stack, job.views
    if step.from == 'bag' and step.to == 'bag' then
        return 'move', FSX.inventory.move, {
            fromSlot = step.fromSlot, toSlot = step.toSlot, itemId = st.itemId, quantity = st.quantity,
            expectedVersion = views.bag.version, instanceId = st.instanceId,
        }
    end
    local refs = { bag = { kind = 'bag' }, panel = job.panel.ref }
    return 'transfer', FSX.inventory.transfer, {
        from = refs[step.from], fromSlot = step.fromSlot, to = refs[step.to], toSlot = step.toSlot,
        itemId = st.itemId, quantity = st.quantity, fromVersion = views[step.from].version, toVersion = views[step.to].version,
        instanceId = st.instanceId,
    }
end

call = function(job, n)
    local step = job.steps[n]
    if not step then
        if job.back then return job.finish({ ok = false, code = job.back }) end
        return job.finish({ ok = true, bag = job.views.bag, panel = job.panel and job.views.panel or nil })
    end
    local problem = job.panel and Inv.panelProblem(job.s, job.panel)
    if problem then return stopped(job, n, problem) end
    local kind, send, input = request(job, step)
    Queue.save(job.s, job.actor, kind, input, send, function(r)
        if r.ok then call(job, n + 1) else stopped(job, n, r.code) end
    end, function()
        step.quantity = step.stack.quantity
        job.views = Views.step(job.views, step, Catalog.mass)
        return { ok = true }
    end)
end

--- Change the places of two stacks, as the page asked (`payload`), and end
--- with `finish` (queue.lua). `p` is the panel when it takes part.
function Swap.run(s, actor, p, payload, finish)
    if p and not Reach.alive(s.source, Config.use.deadHealth) then return finish({ ok = false, code = 'DEAD' }) end
    local views = { bag = s.view, panel = p and p.ref and p.view or nil }
    local steps, code = Swap.plan(payload, views, p ~= nil and p.kind == 'ground')
    if not steps then return finish({ ok = false, code = code }) end
    local from, to = payload.from, payload.to
    local a, b = Bag.stack(views[from], int(payload.fromSlot)), Bag.stack(views[to], int(payload.toSlot))
    code = Rules.move(s, 'swap', a, a.quantity, from, to, p) or Rules.move(s, 'swap', b, b.quantity, to, from, p)
    if code then return finish({ ok = false, code = code }) end
    call({ s = s, actor = actor, panel = p, views = views, steps = steps, finish = finish }, 1)
end
