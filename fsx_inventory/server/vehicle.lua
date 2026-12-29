-- SPDX-License-Identifier: Apache-2.0
-- A vehicle's trunk or glovebox as the second panel. The client only names
-- a vehicle it stands behind or sits in; this checks it from the server's
-- own view: the entity, the routing bucket, the distance, the seat and the
-- lock. Which registered vehicle it is comes from FSX.vehicles, and who
-- may open it (the owner, or a character with a key) is the core's to
-- decide on every call. A vehicle nobody registered has no storage of its
-- own: another resource may lend it a stash (Trunk.lend), else the ground
-- shows instead.

Trunk = {}

local int = Bag.int
local LOCKED = 2 -- GetVehicleDoorLockStatus: 2 and above keep people out
local FRONT = { -1, 0 }

local PARTS = { trunk = 'Trunk', glovebox = 'Glovebox' }

--- Whether `entity` is a vehicle that has the storage this package shows:
--- not a bike, a boat or an aircraft (Config.vehicles.types).
local function holds(entity)
    return entity and entity ~= 0 and DoesEntityExist(entity) and GetEntityType(entity) == 2
        and Config.vehicles.types[GetVehicleType(entity)] == true
end

local function seated(ped, entity)
    for _, seat in ipairs(FRONT) do
        if GetPedInVehicleSeat(entity, seat) == ped then return true end
    end
    return false
end

--- Whether the doors are locked: what a key script says in the
--- vehicle's state `fsx:locked` (true or false), else the game's own
--- status.
local function locked(entity)
    local state = Entity(entity).state['fsx:locked']
    if type(state) == 'boolean' then return state end
    return (int(GetVehicleDoorLockStatus(entity)) or 0) >= LOCKED
end

--- Whether player `src` at `here` reaches `part` of `entity`: the trunk
--- from close by on foot, the glovebox from a front seat.
function Trunk.near(src, entity, part, here)
    if not here or not holds(entity) or GetEntityRoutingBucket(entity) ~= here.bucket then return false end
    local ped = GetPlayerPed(src)
    if part == 'glovebox' then return seated(ped, entity) end
    if GetVehiclePedIsIn(ped, false) ~= 0 then return false end
    local at = Reach.vec(GetEntityCoords(entity))
    return at ~= nil and Reach.dist(here.pos, at) <= Config.vehicles.reach
end

-- ------------------------------------------------------------ vehicles the core does not know

local lenders = {} -- { resource, fn }

--- `fn({ source, entity, netId, plate, part })` returns the ID of a stash
--- for the trunk or glovebox of a vehicle that is not registered, or nil.
function Trunk.lend(resource, fn)
    lenders[#lenders + 1] = { resource = resource, fn = fn }
end

function Trunk.forget(resource)
    for i = #lenders, 1, -1 do
        if lenders[i].resource == resource then table.remove(lenders, i) end
    end
end

local function lent(what)
    for _, l in ipairs(lenders) do
        local ok, id = pcall(l.fn, what)
        if not ok then
            print(('[fsx_inventory] the stashes for vehicles of %s failed: %s'):format(l.resource, tostring(id)))
        elseif Bag.catalogKey(id) then
            return id
        end
    end
    return nil
end

--- The panel for the vehicle a client names (`{ net, part }`), or nil and
--- a code worth telling the player (nil: show the ground and say nothing).
function Trunk.panel(src, target, here)
    if not Config.vehicles.enabled or type(target) ~= 'table' or not PARTS[target.part] then return nil end
    local net = int(target.net)
    if not net or net < 1 or net > 65535 then return nil end
    local entity = NetworkGetEntityFromNetworkId(net)
    if not Trunk.near(src, entity, target.part, here) then return nil end
    local id = FSX.vehicles.fromEntity(entity)
    local ref = type(id) == 'string' and { kind = 'vehicle', id = id, part = target.part } or nil
    if not ref then
        id = #lenders > 0 and lent({
            source = src, entity = entity, netId = net, plate = GetVehicleNumberPlateText(entity):match('^%s*(.-)%s*$'), part = target.part,
        })
        -- a lender may take its time
        if not id or not Trunk.near(src, entity, target.part, Reach.where(src)) then return nil end
        ref = { kind = 'stash', id = id }
    end
    if target.part == 'trunk' and locked(entity) then return nil, 'VEHICLE_LOCKED' end
    return { kind = 'vehicle', id = id, part = target.part, ref = ref, label = PARTS[target.part], entity = entity }
end
