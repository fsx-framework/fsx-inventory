-- SPDX-License-Identifier: Apache-2.0
-- Items that owners keep in a resource of their own (docs/items.md). Its
-- manifest names the file:
--   fsx_items 'items.lua'
-- That file is written like this package's items.lua and runs after it, so
-- it adds items, changes them and has the last word. Its pictures are
-- images/<item id>.png. Read on both sides when such a resource starts or
-- stops; a file with an error is left out as a whole.

InvPacks = { names = {} } -- the resources in use, by name

local RES = GetCurrentResourceName()
local PARTS = { 'items', 'categories', 'rarities', 'details' }
local listeners = {}

local function copy(v)
    if type(v) ~= 'table' then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = copy(x) end
    return out
end

local own = {}
for _, part in ipairs(PARTS) do own[part] = copy(Config[part]) end

--- `parts` after the file of resource `name` ran on it, or nil and why not.
local function run(name, parts)
    local file = GetResourceMetadata(name, 'fsx_items', 0)
    local text = LoadResourceFile(name, file)
    if not text then return nil, ('%s is missing, or not under files in its fxmanifest.lua'):format(file) end
    local out = copy(parts)
    local fn, problem = load(text, ('@%s/%s'):format(name, file), 't', {
        Config = out, ipairs = ipairs, math = math, pairs = pairs, print = print, string = string, table = table,
        tonumber = tonumber, tostring = tostring, type = type,
    })
    if not fn then return nil, problem end
    local ok, err = pcall(fn)
    if not ok then return nil, tostring(err) end
    for _, part in ipairs(PARTS) do
        if type(out[part]) ~= 'table' then return nil, ('Config.%s is no longer a table'):format(part) end
    end
    for id, item in pairs(out.items) do
        if type(item) ~= 'table' then return nil, ('Config.items.%s is not a table'):format(tostring(id)) end
    end
    return out
end

--- Read every such resource again; `gone` is one that is stopping.
local function read(gone)
    local names, parts = {}, own
    for i = 0, GetNumResources() - 1 do
        local name = GetResourceByFindIndex(i)
        local state = name and name ~= RES and name ~= gone and GetResourceState(name)
        if (state == 'started' or state == 'starting') and GetResourceMetadata(name, 'fsx_items', 0) then names[#names + 1] = name end
    end
    table.sort(names)
    InvPacks.names = {}
    for _, name in ipairs(names) do
        local out, problem = run(name, parts)
        if out then
            parts = out
            InvPacks.names[#InvPacks.names + 1] = name
        else
            print(('[fsx_inventory] the items of %s are left out: %s'):format(name, problem))
        end
    end
    for _, part in ipairs(PARTS) do Config[part] = copy(parts[part]) end
end

--- Call `fn()` after each later change.
function InvPacks.onChange(fn)
    listeners[#listeners + 1] = fn
end

local function changed(name, gone)
    if name == RES or not GetResourceMetadata(name, 'fsx_items', 0) then return end
    read(gone)
    for _, fn in ipairs(listeners) do fn() end
end

local CLIENT = not IsDuplicityVersion()
AddEventHandler(CLIENT and 'onClientResourceStart' or 'onResourceStart', function(name) changed(name) end)
AddEventHandler(CLIENT and 'onClientResourceStop' or 'onResourceStop', function(name) changed(name, name) end)
read()
