-- SPDX-License-Identifier: Apache-2.0
-- Durable calls: each request gets one operation ID, kept until
-- a terminal answer. A receipt (committed, declined or cancelled) ends it.
-- An error that proves nothing ran forgets the ID. Any other
-- error, OUTCOME_UNKNOWN or a code this resource does not know, is settled
-- with FSX.operation.resolve by the same ID: the existing receipt, or a
-- cancellation that a late original can never override. Attempts back off
-- (Config.settle.delaysMs); after the last, the call is parked until the
-- player opens the inventory or acts again.
--
-- One durable call is in flight per character, whatever its kind (move,
-- transfer, drop, give, use, purchase). It is keyed by character ID
-- (profile.read), so a call left unsettled at logout, or when the player
-- leaves the server, is settled when that character is played again.
--
-- A settlement error that only an operator can clear (closed history, an
-- integrity fault) never makes a call safe to send again: the
-- call stays parked and blocks that character's next call until a later
-- attempt returns its receipt.

Ops = {}

-- Unsettled calls of characters whose player left: character key ->
-- { op, at }. Taken back when a session binds that character again.
Ops.orphans = {}
local MAX_ORPHANS = 1024

-- Errors that prove this attempt did not execute: refused
-- before it reached the executor, or an ID that already belongs to other
-- input.
local DEFINITE = {
    INVALID_ARGUMENT = true, NOT_YIELDABLE = true, UNSUPPORTED = true, FORBIDDEN = true,
    ID_CONFLICT = true, NOT_READY = true, STALE_SESSION = true, OVERLOADED = true,
    UNAVAILABLE = true, DEADLINE_EXCEEDED = true,
}
--- Whether an error with `code` proves that nothing ran.
function Ops.definite(code)
    return DEFINITE[code] == true
end

-- Settlement errors of this resource's own setup (a missing grant, a
-- schema this build does not speak): retrying cannot fix them, so the ID
-- is logged for the operator and the call is let go.
local GIVE_UP = {
    FORBIDDEN = true, INVALID_ARGUMENT = true, UNSUPPORTED = true, ID_CONFLICT = true,
}
-- Settlement errors that leave the outcome unknown until an operator acts:
-- the call stays parked and blocking (nothing says that it is safe to send
-- again).
local OPERATOR = { HISTORY_UNAVAILABLE = true, INTEGRITY_FAILURE = true, INCOMPATIBLE = true }

local function same(a, b)
    return type(a) == 'table' and type(b) == 'table' and a.sessionId == b.sessionId and a.generation == b.generation
end
Ops.same = same

local function live(s, op)
    return not Inv.stopped and Inv.sessions[s.source] == s and s.ops[op.key] == op
end

--- Tell the page of the same character how a call is going.
local function report(s, op, r)
    if s.key == op.key then
        r.kind = op.kind
        Inv.result(s, r)
    end
end
Ops.report = report

--- A receipt is the terminal answer: forget the ID, then let the kind
--- show it, but only to the character that made the call.
local function finish(s, op, receipt)
    s.ops[op.key] = nil
    if s.key == op.key then
        op.done(s, op, receipt)
    end
    Queue.pump(s)
end

--- Nothing ran: forget the ID, and tell the kind why.
local function refuse(s, op, code)
    s.ops[op.key] = nil
    if s.key == op.key then op.refused(s, op, code) end
    Queue.pump(s)
end

--- The current handle of the call's character, or nil while the player
--- plays another character or none.
local function currentActor(s, op)
    local now = FSX.actor(s.source)
    if not now then return nil end
    if same(now, op.actor) then return now end
    if Inv.ownerKey(now) == op.key then
        op.actor = now
        return now
    end
    return nil
end

local settle

--- Try settlement again after `Config.settle.delaysMs[tries]`, or park.
local function later(s, op)
    op.tries = op.tries + 1
    local delay = Config.settle.delaysMs[op.tries]
    if not delay then
        op.state = 'parked'
        report(s, op, { pending = true, code = 'PENDING' })
        return
    end
    op.state = 'waiting'
    SetTimeout(delay, function()
        if live(s, op) and op.state == 'waiting' then
            op.state = 'unknown'
            settle(s, op)
        end
    end)
end

--- Settle a call whose outcome is unknown, by its original ID.
settle = function(s, op)
    if op.state ~= 'unknown' and op.state ~= 'parked' then return end
    local actor = currentActor(s, op)
    if not actor then
        op.state = 'parked' -- until that character is played again
        return
    end
    op.state = 'resolving'
    FSX.operation.resolve(actor, op.id, function(receipt, err)
        if not live(s, op) then return end
        if receipt then return finish(s, op, receipt) end
        local code = err and err.code or 'UNKNOWN'
        if GIVE_UP[code] then
            print(('[fsx_inventory] %s %s could not be settled (%s); check it in the operation history'):format(op.kind, op.id, code))
            return refuse(s, op, code)
        end
        if OPERATOR[code] then
            if op.logged ~= code then
                op.logged = code
                print(('[fsx_inventory] %s %s is unsettled (%s); it blocks this character until the core answers for it'):format(op.kind, op.id, code))
            end
            op.state = 'parked'
            report(s, op, { pending = true, code = code })
            return
        end
        later(s, op)
    end)
end

--- Retry a parked call of the current character.
function Ops.kick(s)
    local op = s.key and s.ops[s.key]
    if op and op.state == 'parked' then
        op.tries = 0
        settle(s, op)
    end
end

--- The core's answer to a call.
local function answered(s, op, receipt, err)
    if not live(s, op) then return end
    if receipt then return finish(s, op, receipt) end
    local code = err and err.code
    if code and DEFINITE[code] then
        if code == 'ID_CONFLICT' then
            print(('[fsx_inventory] %s %s: the core reports ID_CONFLICT'):format(op.kind, op.id))
        end
        return refuse(s, op, code) -- never executed: this ID can be forgotten
    end
    -- OUTCOME_UNKNOWN, or anything else: it may have run.
    op.state = 'unknown'
    report(s, op, { pending = true, code = 'PENDING' })
    settle(s, op)
end

--- The session ends with the player (drop): keep each unsettled call of
--- a character to settle when it is played again. A call keyed by the
--- selection only (no profile.read) cannot be found again: log its ID.
function Ops.orphan(s)
    for key, op in pairs(s.ops) do
        if key:sub(1, 2) == 'c:' then
            op.state, op.tries = 'parked', 0
            Ops.orphans[key] = { op = op, at = GetGameTimer() }
        else
            print(('[fsx_inventory] %s %s was unsettled when its player left; check it in the operation history'):format(op.kind, op.id))
        end
    end
    s.ops = {}
    local n, oldest, oldestKey = 0, nil, nil
    for key, o in pairs(Ops.orphans) do
        n = n + 1
        if not oldest or o.at < oldest then oldest, oldestKey = o.at, key end
    end
    if n > MAX_ORPHANS then
        local o = Ops.orphans[oldestKey]
        Ops.orphans[oldestKey] = nil
        print(('[fsx_inventory] %s %s is no longer followed; check it in the operation history'):format(o.op.kind, o.op.id))
    end
end

--- A session bound a character: take back its unsettled call, parked. It
--- is settled when the page opens or the character acts again (Ops.kick),
--- so its answer reaches a page that shows it.
function Ops.adopt(s)
    local o = s.key and Ops.orphans[s.key]
    if not o or s.ops[s.key] then return end
    Ops.orphans[s.key] = nil
    s.ops[s.key] = o.op
end

--- Every unsettled call, for a log line when the resource stops.
function Ops.unsettled()
    local out = {}
    for _, s in pairs(Inv.sessions) do
        for _, op in pairs(s.ops) do out[#out + 1] = op end
    end
    for _, o in pairs(Ops.orphans) do out[#out + 1] = o.op end
    return out
end

--- Whether a durable call of the session's character is unsettled.
function Ops.busy(s)
    return s.key ~= nil and s.ops[s.key] ~= nil
end

--- Start a durable call for session `s`: `send(actor, input, id, cb)` is
--- the SDK call; `done(s, op, receipt)` shows a receipt and
--- `refused(s, op, code)` an error that proved nothing ran. Returns true,
--- or nil and BUSY (another call of this character is unsettled) or the
--- code of a failed FSX.operation.new.
function Ops.start(s, actor, kind, input, send, handlers)
    if Ops.busy(s) then
        Ops.kick(s)
        return nil, 'BUSY'
    end
    local id, err = FSX.operation.new(actor)
    if not id then return nil, err and err.code or 'UNAVAILABLE' end
    local op = {
        id = id, kind = kind, input = input, actor = actor, key = s.key, state = 'sending', tries = 0,
        done = handlers.done, refused = handlers.refused, extra = handlers.extra,
    }
    s.ops[op.key] = op
    send(actor, input, id, function(receipt, e)
        answered(s, op, receipt, e)
    end)
    return true
end
