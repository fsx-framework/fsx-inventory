-- SPDX-License-Identifier: Apache-2.0
-- Which trunk or glovebox the bag key means: the front seat's glovebox, or
-- the trunk of the vehicle whose boot the player stands at. The server
-- checks the vehicle again and decides. While a trunk is open its lid is
-- lifted.

InvVehicle = { asked = nil, lifted = nil }

local BOOT = 5 -- the game's door index
local LOOK = 10.0 -- metres around the player where a vehicle is looked at

local function near(a, b)
    local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

--- How far `here` is from the boot: its lid, or the middle of the tail.
local function toBoot(vehicle, here)
    local low = GetModelDimensions(GetEntityModel(vehicle))
    local best = near(here, GetOffsetFromEntityInWorldCoords(vehicle, 0.0, low.y + 0.0, 0.0))
    local bone = GetEntityBoneIndexByName(vehicle, 'boot')
    if bone ~= -1 then best = math.min(best, near(here, GetWorldPositionOfEntityBone(vehicle, bone))) end
    return best
end

local function named(vehicle, part)
    if vehicle == 0 or not NetworkGetEntityIsNetworked(vehicle) then return nil end
    InvVehicle.asked = vehicle
    return { net = NetworkGetNetworkIdFromEntity(vehicle), part = part }
end

--- `{ net, part }` for the server, or nil for the ground.
function InvVehicle.target()
    InvVehicle.asked = nil
    if not Config.vehicles.enabled then return nil end
    local ped = PlayerPedId()
    local inside = GetVehiclePedIsIn(ped, false)
    if inside ~= 0 then
        local front = GetPedInVehicleSeat(inside, -1) == ped or GetPedInVehicleSeat(inside, 0) == ped
        return front and named(inside, 'glovebox') or nil
    end
    local here = GetEntityCoords(ped)
    local best, bestDist = nil, Config.vehicles.boot
    for _, vehicle in ipairs(GetGamePool('CVehicle')) do
        if near(here, GetEntityCoords(vehicle)) <= LOOK then
            local d = toBoot(vehicle, here)
            if d <= bestDist then best, bestDist = vehicle, d end
        end
    end
    return best and named(best, 'trunk') or nil
end

--- The boot's lid, up or down. The game moves a door only on the client
--- that controls the vehicle, so control is asked for first.
local function lid(vehicle, up)
    CreateThread(function()
        local giveUp = GetGameTimer() + 500
        while DoesEntityExist(vehicle) and not NetworkHasControlOfEntity(vehicle) and GetGameTimer() < giveUp do
            NetworkRequestControlOfEntity(vehicle)
            Wait(50)
        end
        if not DoesEntityExist(vehicle) then return end
        if up then SetVehicleDoorOpen(vehicle, BOOT, false, false) else SetVehicleDoorShut(vehicle, BOOT, false) end
    end)
end

--- The second panel is now `panel` (nil: the page closed).
function InvVehicle.shown(panel)
    local trunk = type(panel) == 'table' and panel.kind == 'vehicle' and panel.part == 'trunk'
    if trunk and Config.vehicles.openBoot and InvVehicle.asked and not InvVehicle.lifted then
        -- Only a lid that was down is put down again.
        if GetVehicleDoorAngleRatio(InvVehicle.asked, BOOT) < 0.1 then
            InvVehicle.lifted = InvVehicle.asked
            lid(InvVehicle.lifted, true)
        end
    elseif not trunk and InvVehicle.lifted then
        lid(InvVehicle.lifted, false)
        InvVehicle.lifted = nil
    end
end
