-- SPDX-License-Identifier: Apache-2.0
-- The world around the player: a prompt and a marker at each stash and
-- shop, and ground drops as local props. The server sends the places
-- (`targets`) once a character is selected, and the drops near the player,
-- in their routing bucket (`drops`); positions only ever flow from the
-- server.
--
-- fsx_lib's points show the prompts. For the drops one slow loop runs while
-- there are any: about once a second it creates a local prop (never
-- networked) for each drop within Config.drops.propRadius and deletes those
-- beyond it. A per-frame loop runs only to draw a marker on a drop within
-- Config.drops.markerDistance, and only when Config.drops.marker is on.

local EVENT = GetCurrentResourceName() .. ':'

--- Load a model by hash, waiting at most `ms`. Must run in a thread.
local function loadModel(hash, ms)
    if not IsModelInCdimage(hash) then return false end
    RequestModel(hash)
    local giveUp = GetGameTimer() + ms
    while not HasModelLoaded(hash) do
        if GetGameTimer() > giveUp then return false end
        Wait(50)
    end
    return true
end

InvProps = {
    targets = {}, -- { kind, id, label, x, y, z, radius }
    drops = {},   -- id -> { x, y, z, prop? }
}

local looping, marking = false, false
local markerNear = false
local warnedModel = false

local function num(v)
    return type(v) == 'number' and v == v and math.abs(v) <= 20000 and v or nil
end

local function dist(a, x, y, z)
    local dx, dy, dz = a.x - x, a.y - y, a.z - z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function deleteProp(d)
    if d.prop then
        if DoesEntityExist(d.prop) then DeleteEntity(d.prop) end
        d.prop = nil
    end
end

--- Whether a prompt may show now.
local function free()
    if InvClient.open then return false end
    local ped = PlayerPedId()
    return not IsEntityDead(ped) and not IsPedInAnyVehicle(ped, false)
end

--- Ask to open the place of a point; the server checks the reach itself.
local function ask(point)
    if not free() then return end
    TriggerServerEvent(EVENT .. 'interact', { kind = point.data.kind, id = point.data.id })
end

--- The points of the places the server named.
local function showPlaces()
    FSXPoints.clear()
    for _, t in ipairs(InvProps.targets) do
        local marker -- nil: the owner's marker for every place
        if not Config.places.marker[t.kind] then marker = false end
        FSXPoints.add({
            coords = { x = t.x, y = t.y, z = t.z }, radius = t.radius, label = ('Open %s'):format(t.label),
            marker = marker, visible = free, use = ask, data = { kind = t.kind, id = t.id },
        })
    end
end
InvProps.showPlaces = showPlaces

local function spawn(d)
    local hash = GetHashKey(Config.drops.model)
    if not loadModel(hash, 3000) then
        if not warnedModel then
            warnedModel = true
            print(('[fsx_inventory] the drop model %s did not load; check Config.drops.model'):format(Config.drops.model))
        end
        return
    end
    if InvProps.drops[d.id] ~= d or d.prop then -- gone, or made meanwhile
        SetModelAsNoLongerNeeded(hash)
        return
    end
    local obj = CreateObject(hash, d.x + 0.0, d.y + 0.0, d.z + 0.0, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    PlaceObjectOnGroundProperly(obj)
    FreezeEntityPosition(obj, true)
    SetEntityCollision(obj, false, false)
    d.prop = obj
end

local function updateProps(here)
    local near = false
    for _, d in pairs(InvProps.drops) do
        local away = dist(here, d.x, d.y, d.z)
        if away <= Config.drops.propRadius and not d.prop then
            spawn(d)
        elseif away > Config.drops.propRadius + 5.0 then
            deleteProp(d)
        end
        near = near or away <= Config.drops.markerDistance
    end
    markerNear = near and Config.drops.marker == true
end

--- Draw a marker over drops close by, every frame, only while one is.
local function ensureMarker()
    if marking or not markerNear then return end
    marking = true
    CreateThread(function()
        while markerNear and next(InvProps.drops) do
            local c = FSXKit.markerColour(160)
            for _, d in pairs(InvProps.drops) do
                DrawMarker(2, d.x + 0.0, d.y + 0.0, d.z + 0.35, 0.0, 0.0, 0.0, 180.0, 0.0, 0.0, 0.18, 0.18, 0.12,
                    c[1], c[2], c[3], c[4], true, true, 2, false, nil, nil, false)
            end
            Wait(0)
        end
        marking = false
    end)
end

--- Run the slow loop while there are drops to watch.
function InvProps.ensure()
    if looping or not next(InvProps.drops) then return end
    looping = true
    CreateThread(function()
        while next(InvProps.drops) do
            updateProps(GetEntityCoords(PlayerPedId()))
            ensureMarker()
            Wait(1000)
        end
        markerNear = false
        looping = false
    end)
end

--- Forget every drop and its prop.
local function resetDrops()
    for _, d in pairs(InvProps.drops) do deleteProp(d) end
    InvProps.drops = {}
end

RegisterNetEvent(EVENT .. 'targets', function(list)
    local targets = {}
    for _, t in ipairs(type(list) == 'table' and list or {}) do
        local x, y, z, r = num(t.x), num(t.y), num(t.z), num(t.radius)
        if (t.kind == 'stash' or t.kind == 'shop') and type(t.id) == 'string' and #t.id <= 48 and x and y and z and r
            and type(t.label) == 'string' and #targets < 256 then
            targets[#targets + 1] = { kind = t.kind, id = t.id, label = t.label:sub(1, 96), x = x, y = y, z = z, radius = math.min(r, 50.0) }
        end
    end
    InvProps.targets = targets
    showPlaces()
end)

RegisterNetEvent(EVENT .. 'drops', function(change)
    if type(change) ~= 'table' then return end
    if change.reset then resetDrops() end
    for _, id in ipairs(type(change.remove) == 'table' and change.remove or {}) do
        local d = InvProps.drops[id]
        if d then
            deleteProp(d)
            InvProps.drops[id] = nil
        end
    end
    for _, a in ipairs(type(change.add) == 'table' and change.add or {}) do
        local x, y, z = num(a.x), num(a.y), num(a.z)
        if type(a.id) == 'string' and #a.id <= 32 and x and y and z and not InvProps.drops[a.id] then
            InvProps.drops[a.id] = { id = a.id, x = x, y = y, z = z }
        end
    end
    InvProps.ensure()
end)

AddEventHandler('onResourceStop', function(name)
    if name == GetCurrentResourceName() then
        resetDrops()
        InvProps.targets = {}
    end
end)

FSXOptions.onChange(function(changed)
    if changed['places.marker.stash'] or changed['places.marker.shop'] then showPlaces() end
end)
