-- SPDX-License-Identifier: Apache-2.0
-- What a player's page asks for, one after the other. The page draws a
-- move at once and sends it; the server takes the requests in order, saves
-- each and answers with its number (`seq`) and the slots that changed, so
-- the next one never waits for a read.
--
-- When something else changed a container just before (another player at the
-- same stash), the containers are read again and the request is tried once
-- more, if its slots still hold what the page showed.
--
-- A refused request ends the ones that waited behind it, since the page
-- drew those on top of it: the answer names them (`seq` to `upTo`) and the
-- containers are read and sent again.
--
-- Reads (Inv.want) and requests take turns: a read starts when no request
-- waits, a request when no read runs. A request still waiting when the page
-- closes is done all the same.

Queue = {}

local MAX_WAITING = 96 -- a whole bag sorted, with room for more

local function waiting(s)
    s.jobs = s.jobs or {}
    return s.jobs
end

--- Whether requests run or wait.
function Queue.active(s)
    return s.job ~= nil or (s.jobs ~= nil and #s.jobs > 0)
end

--- Forget what waits: the player left or plays another character.
function Queue.reset(s)
    s.job, s.jobs = nil, {}
end

--- The panel's part of an answer: its changes, or the whole of a pile that
--- has just opened or closed.
local function panelPart(s, panel, before)
    if not panel or s.panel ~= panel or not panel.view then return nil end
    if not before or before.empty or panel.view.empty then return nil, panel.view end
    return Bag.diff(before, panel.view)
end

local function settled(s)
    if not s.open then
        s.view, s.panel = nil, nil
        return
    end
    Inv.want(s)
end

local function succeed(s, job, r)
    local out = { ok = true, kind = job.kind, seq = job.seq }
    if r.bag then
        out.bag, s.view = Bag.diff(s.view, r.bag), r.bag
    end
    if r.panel then
        local before = job.panel.view
        job.panel.view = r.panel
        out.panel, out.ground = panelPart(s, job.panel, before)
    end
    if s.open and not job.silent then Inv.result(s, out) end
end

--- Read what changed and try `job` once more, before the others.
local function again(s, job)
    job.retried = true
    table.insert(waiting(s), 1, job)
    s.refresh = true
    Inv.want(s, 'full', job.panel ~= nil)
end

local function refuse(s, job, code)
    local last = job.seq
    for _, other in ipairs(waiting(s)) do last = other.seq or last end
    s.jobs = {}
    if not s.open then return end
    Inv.result(s, { ok = false, code = code, kind = job.kind, seq = job.seq, upTo = last })
    Inv.want(s, 'full', job.panel ~= nil)
end

--- Run the next request, unless one runs, a read is under way, or another
--- saved action of this character is not settled yet.
function Queue.pump(s)
    if s.job then return Ops.kick(s) end -- parked, perhaps: settle it
    if Inv.stopped or s.reading or not s.view then return end
    local job = waiting(s)[1]
    if not job then return end
    if Ops.busy(s) then return Ops.kick(s) end
    local actor = FSX.actor(s.source)
    if not Ops.same(actor, s.actor) then
        Queue.reset(s)
        return Inv.close(s, true)
    end
    table.remove(s.jobs, 1)
    s.job = job
    job.run(actor, function(r)
        if s.job ~= job then return end -- the player went on without it
        s.job = nil
        if r.code == 'STATE_CHANGED' and s.open and not job.retried then return again(s, job) end
        if r.ok then succeed(s, job, r) else refuse(s, job, r.code) end
        if #waiting(s) > 0 then Queue.pump(s) else settled(s) end
    end)
end

--- Put a request in line. `job` is `{ kind, seq?, panel?, silent?, run }`; `run(actor,
--- finish)` ends with one `finish({ ok = true, bag?, panel? })`, the new
--- views, or `finish({ ok = false, code })`.
function Queue.add(s, job)
    if #waiting(s) >= MAX_WAITING then
        return Inv.result(s, { ok = false, code = 'BUSY', kind = job.kind, seq = job.seq, upTo = job.seq })
    end
    s.jobs[#s.jobs + 1] = job
    Queue.pump(s)
end

--- Run `fn(actor)` once every request before it is done: at once when none
--- waits.
function Queue.after(s, actor, fn)
    if not Queue.active(s) then return fn(actor) end
    Queue.add(s, {
        silent = true,
        run = function(now, finish)
            fn(now)
            finish({ ok = true })
        end,
    })
end
