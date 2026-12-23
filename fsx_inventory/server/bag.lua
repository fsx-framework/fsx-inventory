-- SPDX-License-Identifier: Apache-2.0
-- Pure helpers for the inventory screen: the bag's view sent to a player,
-- the view of a second container (a stash or a ground drop), the delta
-- between two bag views, the check of a move request against the
-- server's own view, and a per-player token bucket. No SDK call and no
-- native is used here, so every rule is testable on its own.

Bag = {}

local MAX_SLOTS = 64 -- the core's limit
local MAX_MOVE = 100 -- units per move, the core's limit
local KEY = '^[a-z][a-z0-9._%-]*$' -- item IDs in the core's catalog
local MAX_LABEL = 96
local MAX_OWNER = 64
local MAX_INSTANCE = 64 -- an opaque instance ID
local MAX_DETAILS = 6 -- tooltip rows from a unique item's metadata
local MAX_DETAIL = 48

--- An integer, accepting an integral float (JSON numbers from the page
--- may arrive as floats), or nil.
local function int(v)
    if type(v) ~= 'number' then
        return nil
    end
    return math.tointeger(v)
end
Bag.int = int

local function catalogKey(v)
    return type(v) == 'string' and #v >= 1 and #v <= 48 and v:match(KEY) ~= nil
end

local function version(v)
    return type(v) == 'string' and #v <= 20 and v:match('^[1-9]%d*$') ~= nil
end
Bag.version = version

--- A container version: a per-character stash not created yet is "0".
local function boxVersion(v)
    return v == '0' or version(v)
end
Bag.boxVersion = boxVersion

--- `text` as plain text: control characters and bidirectional controls
--- become spaces, cut to `max` bytes on a character boundary. Nil when it
--- is not a string of valid UTF-8.
local function plain(text, max)
    if type(text) ~= 'string' or not utf8.len(text) then
        return nil
    end
    text = text:gsub('%c', ' '):gsub('\xC2[\x80-\x9F]', ' '):gsub('\xE2\x80[\xA8-\xAE]', ' '):gsub('\xE2\x81[\xA6-\xA9]', ' ')
    if #text > max then
        local cut = max
        while cut > 0 and (text:byte(cut + 1) & 0xC0) == 0x80 do
            cut = cut - 1
        end
        text = text:sub(1, cut)
    end
    return text
end

--- A label as plain text. Labels come from the operator's catalog; the
--- page renders them as text either way.
local function label(text)
    return plain(text, MAX_LABEL) or '?'
end
Bag.plain, Bag.label, Bag.catalogKey = plain, label, catalogKey

--- A character's display name for the bag's title: plain, trimmed, at
--- most 64 bytes, or nil.
function Bag.owner(name)
    local clean = plain(name, MAX_OWNER)
    clean = clean and clean:match('^%s*(.-)%s*$')
    return clean ~= '' and clean or nil
end

local function instance(v)
    return type(v) == 'string' and #v >= 1 and #v <= MAX_INSTANCE and v or nil
end
Bag.instance = instance

--- One metadata value as tooltip text, or nil: plain strings, integers,
--- yes or no, and lists as a count (`count`) or joined.
local function detailText(v, spec)
    if type(v) == 'string' then return plain(v, MAX_DETAIL) end
    if math.type(v) == 'integer' then return tostring(v) .. (spec.suffix or '') end
    if type(v) == 'boolean' then return v and 'Yes' or 'No' end
    if type(v) == 'table' then
        local parts = {}
        for _, x in ipairs(v) do
            if type(x) == 'string' then parts[#parts + 1] = x end
        end
        if spec.count then return tostring(#parts) end
        return #parts > 0 and plain(table.concat(parts, ', '), MAX_DETAIL) or nil
    end
    return nil
end

--- The tooltip rows of a unique stack, `{ { label, value } }` in the
--- order of `specs` (Config.details: `{ key, label, suffix?, count? }`),
--- or nil: the serial, ammo and condition of a weapon, say.
function Bag.details(metadata, specs)
    if type(metadata) ~= 'table' or type(specs) ~= 'table' then return nil end
    local rows = {}
    for _, spec in ipairs(specs) do
        local text = type(spec) == 'table' and type(spec.key) == 'string' and detailText(metadata[spec.key], spec)
        if text and #rows < MAX_DETAILS then rows[#rows + 1] = { plain(spec.label, MAX_DETAIL) or spec.key, text } end
    end
    return #rows > 0 and rows or nil
end

local NONE = {}

--- The item IDs in a weapon's `components`, at most MAX_DETAILS, or nil.
local function attachmentsOf(list)
    local out = {}
    for _, id in ipairs(type(list) == 'table' and list or {}) do
        if catalogKey(id) and #out < MAX_DETAILS then out[#out + 1] = id end
    end
    return #out > 0 and out or nil
end

--- What a tile itself shows of a unique stack, from its
--- metadata: `serial`, `ammo` and `condition` (durability, 0-100). The
--- `attachments` are for its menu.
local function tileMeta(metadata)
    if type(metadata) ~= 'table' then return NONE end
    local ammo, condition = int(metadata.ammo), int(metadata.durability)
    return {
        serial = plain(metadata.serial, MAX_DETAIL),
        ammo = ammo and ammo >= 0 and ammo or nil,
        condition = condition and math.max(0, math.min(100, condition)) or nil,
        attachments = attachmentsOf(metadata.components),
    }
end

--- One stack as the screen keeps it: a unique stack also carries its
--- instanceId (requests name it) and its tooltip rows.
local function stackOf(s, slot, quantity)
    local meta = tileMeta(s.metadata)
    return {
        slot = slot, itemId = s.itemId, label = label(s.label), quantity = quantity,
        instanceId = instance(s.instanceId), serial = meta.serial, ammo = meta.ammo, condition = meta.condition,
        attachments = meta.attachments,
        details = Bag.details(s.metadata, type(Config) == 'table' and Config.details or nil),
    }
end

--- The view sent when the bag opens: the view with the owner's name for
--- the title, when there is one. The stored view stays as it was.
function Bag.titled(view, owner)
    if owner == nil then
        return view
    end
    local out = { owner = owner }
    for k, v in pairs(view) do out[k] = v end
    return out
end

--- The view of one bag: the summary from FSX.player(actor, 'inventory'),
--- the version and the stacks from every FSX.inventory.list page. Returns
--- `{ version, slotLimit, slotsUsed, mass, massLimit, items }` with items
--- in slot order, or nil and a reason for data the screen cannot show.
function Bag.view(summary, bagVersion, items)
    if type(summary) ~= 'table' or not version(bagVersion) or type(items) ~= 'table' then
        return nil, 'malformed bag'
    end
    local slotLimit, massLimit = int(summary.slotLimit), int(summary.massLimit)
    local slotsUsed, mass = int(summary.slotsUsed), int(summary.mass)
    if not slotLimit or slotLimit < 1 or slotLimit > MAX_SLOTS or not massLimit or massLimit < 1
        or not slotsUsed or slotsUsed < 0 or not mass or mass < 0 then
        return nil, 'malformed summary'
    end
    local out, seen = {}, {}
    for _, s in ipairs(items) do
        local slot, quantity = int(s.slot), int(s.quantity)
        if not slot or slot < 1 or slot > slotLimit or seen[slot] or not catalogKey(s.itemId)
            or not quantity or quantity < 1 then
            return nil, 'malformed stack'
        end
        seen[slot] = true
        out[#out + 1] = stackOf(s, slot, quantity)
    end
    table.sort(out, function(a, b) return a.slot < b.slot end)
    return {
        version = bagVersion, slotLimit = slotLimit, slotsUsed = slotsUsed,
        mass = mass, massLimit = massLimit, items = out,
    }
end

--- The view of a second container from its listing (a page plus
--- kind, label, slotLimit, massLimitG and closed) and every item read:
--- `{ kind, label, version, slotLimit, massLimit, slotsUsed, mass, closed,
--- items }`, or nil and a reason. `massOf(itemId)` gives a unit mass in
--- grams (the catalog's), or nil; the listing has no total mass.
function Bag.box(page, boxVersion_, items, massOf)
    if type(page) ~= 'table' or not boxVersion(boxVersion_) or type(items) ~= 'table' then
        return nil, 'malformed container'
    end
    local slotLimit, massLimit = int(page.slotLimit), int(page.massLimitG)
    if not slotLimit or slotLimit < 1 or slotLimit > MAX_SLOTS or not massLimit or massLimit < 1 then
        return nil, 'malformed limits'
    end
    local out, seen, mass, known = {}, {}, 0, true
    for _, s in ipairs(items) do
        local slot, quantity = int(s.slot), int(s.quantity)
        if not slot or slot < 1 or slot > slotLimit or seen[slot] or not catalogKey(s.itemId)
            or not quantity or quantity < 1 then
            return nil, 'malformed stack'
        end
        seen[slot] = true
        out[#out + 1] = stackOf(s, slot, quantity)
        local unit = massOf and massOf(s.itemId)
        if unit then mass = mass + unit * quantity else known = false end
    end
    table.sort(out, function(a, b) return a.slot < b.slot end)
    return {
        kind = page.kind == 'stash' and 'stash' or 'drop', label = label(page.label), version = boxVersion_,
        slotLimit = slotLimit, massLimit = massLimit, slotsUsed = #out, mass = known and mass or nil,
        closed = page.closed == true, items = out,
    }
end

--- The stack in `slot` of a view, or nil.
function Bag.stack(view, slot)
    for _, s in ipairs(view.items) do
        if s.slot == slot then
            return s
        end
    end
    return nil
end

local function sameList(a, b)
    return table.concat(a or NONE, ' ') == table.concat(b or NONE, ' ')
end

local function sameDetails(a, b)
    if a == nil or b == nil then
        return a == b
    end
    if #a ~= #b then
        return false
    end
    for i, row in ipairs(a) do
        if row[1] ~= b[i][1] or row[2] ~= b[i][2] then return false end
    end
    return true
end

local function sameStack(a, b)
    if a == nil or b == nil then
        return a == b
    end
    return a.itemId == b.itemId and a.quantity == b.quantity and a.label == b.label
        and a.instanceId == b.instanceId and a.serial == b.serial and a.ammo == b.ammo
        and a.condition == b.condition and sameList(a.attachments, b.attachments) and sameDetails(a.details, b.details)
end

--- Whether `stack` is the one a request of the page names: the same item
--- and, for a unique one that the page named, the same instance.
function Bag.shows(stack, payload)
    return stack ~= nil and stack.itemId == payload.itemId
        and (payload.instanceId == nil or payload.instanceId == stack.instanceId)
end

--- Whether a stack may land on `dest`: never on another item, and a
--- unique instance never merges with anything.
function Bag.mergeable(source, dest)
    return dest == nil or (dest.itemId == source.itemId and not dest.instanceId and not source.instanceId)
end

--- What changed from view `old` to view `new` (same slot limit):
--- `{ version, summary?, slots = { stack or { slot } } }`, an empty slot
--- sent as `{ slot }`; or nil when nothing changed.
function Bag.diff(old, new)
    local before, after = {}, {}
    for _, s in ipairs(old.items) do before[s.slot] = s end
    for _, s in ipairs(new.items) do after[s.slot] = s end
    local slots = {}
    for slot = 1, new.slotLimit do
        if not sameStack(before[slot], after[slot]) then
            slots[#slots + 1] = after[slot] or { slot = slot }
        end
    end
    local summary
    if old.slotsUsed ~= new.slotsUsed or old.mass ~= new.mass or old.massLimit ~= new.massLimit then
        summary = { slotsUsed = new.slotsUsed, slotLimit = new.slotLimit, mass = new.mass, massLimit = new.massLimit }
    end
    if #slots == 0 and not summary and old.version == new.version then
        return nil
    end
    return { version = new.version, summary = summary, slots = slots }
end

--- Check a move request from a player's page against the server's own
--- view of their bag. Only these fields are read; anything else in the
--- payload (an actor, an owner, a price) is ignored. Returns the
--- inventory.move input `{ fromSlot, toSlot, itemId, quantity,
--- expectedVersion, instanceId? }` built from the server's view (a
--- unique stack is named by its instance), or nil and a code:
--- INVALID_ARGUMENT, STALE_VIEW (the slot holds something else than the
--- page showed) or SLOT_TAKEN (another item is there: the core never swaps).
function Bag.checkMove(payload, view)
    if type(payload) ~= 'table' or type(view) ~= 'table' then
        return nil, 'INVALID_ARGUMENT'
    end
    local from, to, quantity = int(payload.fromSlot), int(payload.toSlot), int(payload.quantity)
    if not from or not to or not quantity or not catalogKey(payload.itemId) then
        return nil, 'INVALID_ARGUMENT'
    end
    if from < 1 or to < 1 or from > view.slotLimit or to > view.slotLimit or from == to then
        return nil, 'INVALID_ARGUMENT'
    end
    if quantity < 1 or quantity > MAX_MOVE then
        return nil, 'INVALID_ARGUMENT'
    end
    local source = Bag.stack(view, from)
    if not Bag.shows(source, payload) or quantity > source.quantity then
        return nil, 'STALE_VIEW'
    end
    if not Bag.mergeable(source, Bag.stack(view, to)) then
        return nil, 'SLOT_TAKEN'
    end
    return {
        fromSlot = from, toSlot = to, itemId = source.itemId,
        quantity = quantity, expectedVersion = view.version, instanceId = source.instanceId,
    }
end

--- A full token bucket at time `now` (ms).
function Bag.bucket(rate, now)
    return { tokens = rate.burst, at = now }
end

--- Take one token at time `now`: `true, bucket` or `false, bucket`.
--- Tokens refill by time and are never refunded.
function Bag.take(bucket, rate, now)
    local elapsed = math.max(0, now - bucket.at)
    local tokens = math.min(rate.burst, bucket.tokens + elapsed * rate.perSecond / 1000)
    if tokens < 1 then
        return false, { tokens = tokens, at = now }
    end
    return true, { tokens = tokens - 1, at = now }
end
