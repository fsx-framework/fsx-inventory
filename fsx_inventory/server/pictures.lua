-- SPDX-License-Identifier: Apache-2.0
-- Which items have a picture other than this package's own: one in the
-- images folder of an owner's item resource (packs.lua), or one that the
-- item names with `picture`. Players' pages get the list once and again
-- when it changes; only the server can see which files exist.

Pictures = {}

local RES = GetCurrentResourceName()
local list, version = {}, 0
local told = {} -- player source -> the version their page has

local function exists(resource, path)
    return LoadResourceFile(resource, path) ~= nil
end

--- `<resource>/<path>` of the picture of item `id`, or nil for the usual one.
local function find(id)
    local named = (Config.items[id] or {}).picture
    local name = Bag.catalogKey(named) and named or id
    for i = #InvPacks.names, 1, -1 do -- the last one has the last word
        local path = ('images/%s.png'):format(name)
        if exists(InvPacks.names[i], path) then return InvPacks.names[i] .. '/' .. path end
    end
    local path = ('assets/items/%s.png'):format(name)
    return name ~= id and exists(RES, path) and RES .. '/' .. path or nil
end

--- Send the list to player `src`, unless they have it or there is none.
function Pictures.send(src)
    if told[src] == version or (told[src] == nil and next(list) == nil) then return end
    told[src] = version
    TriggerClientEvent(RES .. ':pictures', src, list)
end

--- Player `src` started afresh or left.
function Pictures.forget(src)
    told[src] = nil
end

local function same(a, b)
    for id, at in pairs(a) do if b[id] ~= at then return false end end
    for id in pairs(b) do if a[id] == nil then return false end end
    return true
end

function Pictures.read()
    local new = {}
    for id in pairs(Catalog.items) do new[id] = find(id) end
    if same(new, list) then return end
    list, version = new, version + 1
    for _, id in ipairs(GetPlayers()) do Pictures.send(tonumber(id)) end
end

Catalog.onLoad(Pictures.read)
InvPacks.onChange(function()
    if Catalog.ready then Pictures.read() end
end)
