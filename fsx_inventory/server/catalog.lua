-- SPDX-License-Identifier: Apache-2.0
-- The core's catalog, read with FSX.inventory.catalog: item
-- labels, unit masses, stack limits and which items have a use; stash
-- definitions with their published position and radius; and the drop
-- settings. Icons and use actions stay in Config.items; shop locations in
-- Config.shops. Read once at start and again when the core link comes
-- back; a failed read is retried a few times with growing waits, and
-- again when a player opens the inventory while it is missing.

Catalog = {
    ready = false,
    version = 1,  -- one more with every change of what players see
    items = {},   -- id -> { id, label, mass, stack, usable, consume, handler, unique }
    stashes = {}, -- id -> { id, label, slotLimit, massLimit, owner, position?, radius, bucket? }
    drops = nil,  -- { slotLimit, massLimit, lifetimeMinutes } or nil (drops off)
    shops = {},   -- id -> { id, label, position, radius, bucket?, offers }
}

local int = Bag.int
local RETRY_MS = { 2000, 4000, 8000, 16000, 30000 }
local loading, tries = false, 0
local listeners = {}

local function between(v, lo, hi)
    v = int(v)
    return v and v >= lo and v <= hi and v or nil
end

--- A place's routing bucket: a number, nil for 'any', or reach.bucket.
local function bucketOf(v)
    if v == 'any' then return nil end
    local b = int(v)
    if b and b >= 0 then return b end
    return Config.reach.bucket
end
Catalog.bucketOf = bucketOf

local function radius(v, default)
    v = Reach.num(v) or default
    return math.max(0.5, math.min(50.0, v))
end

local function normalize(cat)
    local items, stashes = {}, {}
    for _, it in ipairs(type(cat.items) == 'table' and cat.items or {}) do
        if type(it) == 'table' and Bag.catalogKey(it.id) then
            local use = type(it.use) == 'table' and it.use or nil
            items[it.id] = {
                id = it.id, label = Bag.label(it.label), mass = between(it.massG, 1, 1000000),
                stack = between(it.stackLimit, 1, 100), usable = use ~= nil,
                consume = use and (between(use.consume, 0, 100) or 1) or nil,
                -- the resource that performs a use, or nil
                handler = use and type(use.handler) == 'string' and use.handler or nil,
                unique = it.unique == true,
            }
        end
    end
    for _, st in ipairs(type(cat.stashes) == 'table' and cat.stashes or {}) do
        if type(st) == 'table' and Bag.catalogKey(st.id) then
            stashes[st.id] = {
                id = st.id, label = Bag.label(st.label), slotLimit = between(st.slotLimit, 1, 64),
                massLimit = between(st.massLimitG, 1, 1000000), owner = st.owner,
                position = Reach.vec(st.position), radius = radius(st.radius, 2.0),
                bucket = bucketOf((Config.stashBuckets or {})[st.id]),
            }
        end
    end
    local drops
    if type(cat.drops) == 'table' then
        drops = {
            slotLimit = between(cat.drops.slotLimit, 1, 64) or 20,
            massLimit = between(cat.drops.massLimitG, 1, 1000000) or 100000,
            lifetimeMinutes = between(cat.drops.lifetimeMinutes, 0, 10080),
        }
    end
    return items, stashes, drops
end

--- Shop locations from Config.shops, checked once.
local function loadShops()
    local shops = {}
    for _, shop in ipairs(Config.shops or {}) do
        local pos = Reach.vec(shop.position)
        if type(shop) == 'table' and Bag.catalogKey(shop.id) and pos and type(shop.offers) == 'table' then
            local offers = {}
            for _, id in ipairs(shop.offers) do
                if Bag.catalogKey(id) and #offers < 32 then offers[#offers + 1] = id end
            end
            shops[shop.id] = {
                id = shop.id, label = Bag.label(shop.label or shop.id), position = pos,
                radius = radius(shop.radius, 2.0), bucket = bucketOf(shop.bucket), offers = offers,
            }
        else
            print(('[fsx_inventory] Config.shops: skipped a shop without an id, a position and offers (%s)'):format(tostring(shop and shop.id)))
        end
    end
    return shops
end
Catalog.shops = loadShops()

--- Call `fn()` after every successful read.
function Catalog.onLoad(fn)
    listeners[#listeners + 1] = fn
end

--- Read the catalog (again). Concurrent requests fold into one read.
function Catalog.load()
    if loading then return end
    loading = true
    CreateThread(function()
        local cat, err = FSX.inventory.catalog()
        loading = false
        if Inv.stopped then return end
        if not cat then
            local code = err and err.code or 'UNAVAILABLE'
            if code == 'FORBIDDEN' or code == 'UNSUPPORTED' then
                print(('[fsx_inventory] cannot read the item catalog (%s): check inventory.read in [resources.fsx_inventory]'):format(code))
                return
            end
            -- Retry while the link is up, for a while: the link coming
            -- back (core.availability) or the next opening reads it again.
            tries = tries + 1
            if Inv.linkReady and tries <= #RETRY_MS then
                SetTimeout(RETRY_MS[tries], function()
                    if not Catalog.ready then Catalog.load() end
                end)
            end
            return
        end
        tries = 0
        Catalog.items, Catalog.stashes, Catalog.drops = normalize(cat)
        if cat.configDigest ~= Catalog.digest and Catalog.digest ~= nil then
            print('[fsx_inventory] the core catalog changed; item details are read again')
        end
        Catalog.digest = cat.configDigest
        Catalog.ready, Catalog.version = true, Catalog.version + 1
        for _, fn in ipairs(listeners) do fn() end
    end)
end

--- An item's definition, or nil.
function Catalog.item(id)
    return Catalog.items[id]
end

function Catalog.usable(id)
    local it = Catalog.items[id]
    return it ~= nil and it.usable
end

--- Unit mass in grams, or nil.
function Catalog.mass(id)
    local it = Catalog.items[id]
    return it and it.mass or nil
end

--- The words on an item's own buttons, or nil.
local function buttonsOf(hint)
    if type(hint.buttons) ~= 'table' or #hint.buttons == 0 then return nil end
    local out = {}
    for i, b in ipairs(hint.buttons) do out[i] = Bag.label(b.label) end
    return out
end

--- What the page needs to draw items: `{ [id] = { label, mass, stack,
--- usable, icon, text, category, rarity, buttons, bag } }`, all but the first four from
--- items.lua. With `only`, a set of IDs, just those.
function Catalog.forPage(only)
    local out = {}
    for id, it in pairs(Catalog.items) do
        local hint = Config.items[id] or {}
        out[id] = (not only or only[id]) and {
            label = it.label, mass = it.mass, stack = it.stack, usable = it.usable, icon = hint.icon,
            text = hint.text, category = hint.category, rarity = hint.rarity,
            buttons = buttonsOf(hint), bag = Pouch.of(id) ~= nil or nil,
        } or nil
    end
    return out
end

--- The whole list for the page of session `s`, or nil when it has the
--- newest one already. The session forgets it when the client starts again.
function Catalog.news(s)
    if s.items == Catalog.version then return nil end
    s.items = Catalog.version
    return Catalog.forPage()
end

InvPacks.onChange(function() Catalog.version = Catalog.version + 1 end)

--- The places a client shows a help prompt for: stashes with a published
--- position and the configured shops, as `{ kind, id, label, x, y, z,
--- radius }`.
function Catalog.targets()
    local out = {}
    for id, st in pairs(Catalog.stashes) do
        if st.position then
            out[#out + 1] = { kind = 'stash', id = id, label = st.label, x = st.position.x, y = st.position.y, z = st.position.z, radius = st.radius }
        end
    end
    for id, shop in pairs(Catalog.shops) do
        out[#out + 1] = { kind = 'shop', id = id, label = shop.label, x = shop.position.x, y = shop.position.y, z = shop.position.z, radius = shop.radius }
    end
    table.sort(out, function(a, b) return a.kind .. a.id < b.kind .. b.id end)
    return out
end
