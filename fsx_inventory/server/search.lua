-- SPDX-License-Identifier: Apache-2.0
-- Searching another player: their bag as the second panel, to take from.
-- Allowed on someone who is down or has their hands up (Config.search), or
-- whom another resource names with the `search` export (a police script,
-- say). What is taken goes as a gift of theirs, so the core moves it from
-- one bag to the other in one step.

Search = {}

local int = Bag.int
local same = Ops.same

--- Why player `target` cannot be searched from `here`, or nil.
local function problem(p, here)
    if not same(FSX.actor(p.source), p.actor) then return 'RECIPIENT_UNAVAILABLE' end
    local there = Reach.where(p.source)
    if not here or not there or there.bucket ~= here.bucket or Reach.dist(here.pos, there.pos) > Config.search.reach then
        return 'TOO_FAR'
    end
    if p.forced then return nil end
    if not Reach.alive(p.source, Config.use.deadHealth) then return not Config.search.down and 'NOT_YIELDING' or nil end
    if Config.search.handsUp and Player(p.source).state['fsx:handsUp'] == true then return nil end
    return 'NOT_YIELDING'
end

--- Whether the panel `p` may still be reached into.
function Search.inReach(p, here)
    return problem(p, here) == nil
end

--- The other character's bag as a panel view.
function Search.read(p)
    local view, err = Inv.readBag(p.actor)
    if not view then return nil, err end
    view.kind, view.label = 'person', p.label
    return view
end

--- Show the bag of player `target` to player `src`. True once it opens.
function Search.open(src, target, forced)
    if src == target then return false end
    local actor = FSX.actor(target)
    if not actor then return false end
    local p = { kind = 'person', id = target, source = target, actor = actor, forced = forced, label = Give.nameOf({ actor = actor }, 1) }
    local code = problem(p, Reach.where(src))
    if code then
        Inv.notice(src, { code = code, label = code == 'TOO_FAR' and p.label or nil })
        return false
    end
    if not Inv.open(src, { kind = 'person', panel = p }, forced) then return false end
    Inv.notice(target, { code = 'SEARCHED' })
    return true
end

if Config.search.command ~= '' then
    FSX.command(Config.search.command, function(ctx)
        if not Config.search.enabled then return end
        local here = Reach.where(ctx.source)
        local near = here and Give.candidates(ctx.source, here, Config.search.reach) or {}
        if #near == 0 then return Inv.notice(ctx.source, { code = 'NOBODY_HERE' }) end
        -- The nearest one who can be searched, else the nearest says why not.
        for _, c in ipairs(near) do
            if not problem({ source = c.source, actor = c.actor }, here) then return Search.open(ctx.source, c.source) end
        end
        Search.open(ctx.source, near[1].source)
    end)
end

--- The stack that a request of the page names, or nil and a code.
local function wantedStack(payload, view)
    local slot, quantity = int(payload.slot), int(payload.quantity)
    if not slot or not quantity or quantity < 1 or quantity > 100 then return nil, 'INVALID_ARGUMENT' end
    local stack = Bag.stack(view, slot)
    if not Bag.shows(stack, payload) or quantity > stack.quantity then return nil, 'STALE_VIEW' end
    return stack, quantity
end

local function take(s, p, payload, finish)
    if s.panel ~= p or p.kind ~= 'person' or not p.view then return finish({ ok = false, code = 'NOT_A_CONTAINER' }) end
    local code = Inv.panelProblem(s, p)
    if code then return finish({ ok = false, code = code }) end
    local stack, quantity = wantedStack(payload, p.view)
    if not stack then return finish({ ok = false, code = quantity }) end
    if not s.characterId then return finish({ ok = false, code = 'GIVE_UNAVAILABLE' }) end
    code = Rules.move(s, 'take', stack, quantity, 'panel', 'bag', p)
    if code then return finish({ ok = false, code = code }) end
    Settle.run(p.actor, function(id)
        return FSX.inventory.give(p.actor, {
            toCharacterId = s.characterId, fromSlot = stack.slot, itemId = stack.itemId, quantity = quantity,
            expectedVersion = p.view.version, instanceId = stack.instanceId,
        }, id)
    end, function(receipt, why)
        if not receipt then return finish({ ok = false, code = why }) end
        Inv.notice(p.source, {
            code = 'TAKEN', itemId = stack.itemId, quantity = quantity, label = stack.label,
            name = Config.give.showNames and s.owner or nil,
        })
        s.need = s.need or {}
        s.need.bag, s.need.panel = s.need.bag or true, true
        finish({ ok = true })
    end)
end

RegisterNetEvent(GetCurrentResourceName() .. ':take', function(payload)
    local s, actor = Inv.worldRequest(int(source), 'take')
    if not s or type(payload) ~= 'table' or not s.panel then return end
    local p = s.panel
    Queue.add(s, { kind = 'take', panel = p, run = function(_, finish) take(s, p, payload, finish) end })
end)
