-- SPDX-License-Identifier: Apache-2.0
-- Giving: the selected stack and amount go to the
-- nearest ready player within Config.reach.give metres in the same
-- routing bucket, measured on the server. With several in reach, the
-- player chooses from a short list: the server keeps the candidates and
-- sends only names (or "Player 1", "Player 2") and an index, and checks
-- the chosen one again, ready and in reach, before giving.
--
-- The core takes the recipient's character ID, which only profile.read
-- gives; names come from the same grant, unless Config.give.showNames is
-- off.

Give = {}

local EVENT = GetCurrentResourceName() .. ':'
local int = Bag.int
local same = Ops.same

--- Ready players other than `src` within `reach` metres of `here`
--- (Config.reach.give when left out), nearest first:
--- `{ source, actor, dist }`.
local function candidates(src, here, reach)
    local list = {}
    for _, id in ipairs(GetPlayers()) do
        local other = tonumber(id)
        if other and other ~= src then
            local actor = FSX.actor(other)
            local there = actor and Reach.where(other)
            if there and there.bucket == here.bucket then
                local dist = Reach.dist(here.pos, there.pos)
                if dist <= (reach or Config.reach.give) then list[#list + 1] = { source = other, actor = actor, dist = dist } end
            end
        end
    end
    table.sort(list, function(a, b) return a.dist < b.dist or (a.dist == b.dist and a.source < b.source) end)
    return list
end
Give.candidates = candidates

--- What the giver sees for candidate `i`: the character's name when names
--- are shown and readable, else "Player <i>".
local function nameOf(c, i)
    if Config.give.showNames then
        local profile = FSX.player(c.actor, 'profile')
        local name = profile and Bag.owner(profile.displayName)
        if name then return name end
    end
    return ('Player %d'):format(i)
end
Give.nameOf = nameOf

local function token()
    return ('%08x%08x'):format(math.random(0, 0x7fffffff), math.random(0, 0x7fffffff))
end

local GIVE = {
    done = function(s, op, receipt)
        if receipt.status ~= 'committed' then
            Ops.report(s, op, { ok = false, code = receipt.reason or receipt.status:upper() })
            return Inv.want(s, 'full')
        end
        local x = op.extra
        Ops.report(s, op, { ok = true, code = 'GIVEN', name = x.name, itemId = op.input.itemId, quantity = op.input.quantity })
        Inv.want(s, true)
        -- The recipient learns of it through player.changed; tell them too,
        -- if they are still the player it went to.
        if same(FSX.actor(x.target.source), x.target.actor) then
            Inv.notice(x.target.source, {
                code = 'RECEIVED', itemId = op.input.itemId, quantity = op.input.quantity,
                label = (Catalog.item(op.input.itemId) or {}).label, name = x.from,
            })
        end
    end,
    refused = function(s, op, code)
        Ops.report(s, op, { ok = false, code = code })
    end,
}

--- Give `input` to `target` (a candidate), now.
local function send(s, actor, input, target, name)
    local profile, err = FSX.player(target.actor, 'profile')
    if not profile then
        local code = err and err.code == 'FORBIDDEN' and 'GIVE_UNAVAILABLE' or 'RECIPIENT_UNAVAILABLE'
        if code == 'GIVE_UNAVAILABLE' then
            print('[fsx_inventory] giving needs profile.read in [resources.fsx_inventory] for the recipient\'s character ID')
        end
        return Inv.result(s, { ok = false, code = code, kind = 'give' })
    end
    local refused = Rules.move(s, 'give', Bag.stack(s.view, input.fromSlot) or input, input.quantity, 'bag', 'person')
    if refused then return Inv.result(s, { ok = false, code = refused, kind = 'give' }) end
    input.toCharacterId = profile.characterId
    local from = Config.give.showNames and s.owner or nil
    local ok, code = Ops.start(s, actor, 'give', input, FSX.inventory.give,
        { done = GIVE.done, refused = GIVE.refused, extra = { target = target, name = name, from = from } })
    if not ok then Inv.result(s, { ok = false, code = code, kind = 'give' }) end
end

RegisterNetEvent(EVENT .. 'give', function(payload)
    local src = int(source)
    local s, actor = Inv.worldRequest(src, 'give')
    if not s then return end
    Queue.after(s, actor, function(actor)
        local input, code = Checks.give(payload, s.view)
        if not input then
            Inv.result(s, { ok = false, code = code, kind = 'give' })
            if code == 'STALE_VIEW' then Inv.want(s, 'full') end
            return
        end
        if Ops.busy(s) then
            Ops.kick(s)
            return Inv.result(s, { ok = false, code = 'BUSY', kind = 'give' })
        end
        local here = Reach.where(src)
        if not here then return Inv.result(s, { ok = false, code = 'NO_POSITION', kind = 'give' }) end
        local list = candidates(src, here)
        if #list == 0 then return Inv.result(s, { ok = false, code = 'NOBODY_NEAR', kind = 'give' }) end
        if #list == 1 then return send(s, actor, input, list[1], nameOf(list[1], 1)) end
        local shown, choices = {}, {}
        for i = 1, math.min(#list, Config.give.maxChoices) do
            shown[i] = list[i]
            shown[i].name = nameOf(list[i], i)
            choices[i] = { value = i, label = shown[i].name }
        end
        s.chooser = { token = token(), input = input, list = shown, expires = GetGameTimer() + Config.give.chooserMs }
        Inv.send(src, 'chooser', { token = s.chooser.token, choices = choices })
    end)
end)

-- The player chose one of the offered recipients.
RegisterNetEvent(EVENT .. 'giveTo', function(payload)
    local src = int(source)
    local s, actor = Inv.worldRequest(src, 'give')
    if not s then return end
    Queue.after(s, actor, function(actor)
        local ch = s.chooser
        local choice = type(payload) == 'table' and int(payload.choice)
        if not ch or type(payload) ~= 'table' or payload.token ~= ch.token or not choice or not ch.list[choice] then
            return -- not the list this server offered
        end
        s.chooser = nil
        if GetGameTimer() > ch.expires then return Inv.result(s, { ok = false, code = 'EXPIRED', kind = 'give' }) end
        local target = ch.list[choice]
        if not same(FSX.actor(target.source), target.actor) then
            return Inv.result(s, { ok = false, code = 'RECIPIENT_UNAVAILABLE', kind = 'give' })
        end
        local here, there = Reach.where(src), Reach.where(target.source)
        if not here or not there or here.bucket ~= there.bucket or Reach.dist(here.pos, there.pos) > Config.reach.give then
            return Inv.result(s, { ok = false, code = 'TOO_FAR', kind = 'give' })
        end
        -- The stack must still be what the player chose from.
        local input, code = Checks.give({
            fromSlot = ch.input.fromSlot, itemId = ch.input.itemId, quantity = ch.input.quantity, version = ch.input.expectedVersion,
        }, s.view)
        if not input or input.instanceId ~= ch.input.instanceId then
            Inv.result(s, { ok = false, code = code or 'STALE_VIEW', kind = 'give' })
            return Inv.want(s, 'full')
        end
        send(s, actor, input, target, target.name)
    end)
end)
