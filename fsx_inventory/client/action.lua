-- SPDX-License-Identifier: Apache-2.0
-- Using an item, on the player's side. The server starts it (`useStart`
-- with a token, the item and the duration) once it has checked the item
-- and the player. fsx_lib plays the action of Config.items[id].use with a
-- progress bar; this script reports `useDone` when the time is up, or
-- `useCancel` when the player stops it, is hurt or dies. Only the server's
-- `used`, after the core committed the use, applies effects such as health.

local EVENT = GetCurrentResourceName() .. ':'

InvAction = { current = nil }

--- Take `cur` off as the action in hand; false when it was already.
local function clear(cur)
    if InvAction.current ~= cur then return false end
    InvAction.current = nil
    InvClient.send({ type = 'using', using = false })
    return true
end

--- Stop the current action. `tellServer` reports it.
local function cancel(tellServer)
    local cur = InvAction.current
    if not cur or not clear(cur) then return end
    exports.fsx_lib:cancelProgress()
    if tellServer then TriggerServerEvent(EVENT .. 'useCancel', cur.token) end
end

--- Play the action of `use`, then tell the server how it ended.
local function play(cur, use)
    local function ended(completed)
        if clear(cur) then TriggerServerEvent(EVENT .. (completed and 'useDone' or 'useCancel'), cur.token) end
    end
    local called, started, why = pcall(function()
        return exports.fsx_lib:progressAsync({
            label = cur.label, duration = cur.duration, canCancel = true, anim = use.anim, prop = use.prop,
        }, ended)
    end)
    if called and started then return end
    ended(false)
    if called and why == 'BUSY' then InvClient.send({ type = 'notice', notice = { code = 'BUSY' } }) end
end

RegisterNetEvent(EVENT .. 'useStart', function(u)
    if type(u) ~= 'table' or type(u.token) ~= 'string' or #u.token > 32 or type(u.itemId) ~= 'string' or #u.itemId > 48 then
        return
    end
    local duration = math.tointeger(u.duration)
    if not duration or duration < 1 or duration > 60000 then return end
    if InvAction.current then return TriggerServerEvent(EVENT .. 'useCancel', u.token) end
    if InvClient.open then InvClient.close(true) end -- the player watches the action
    local hint = Config.items[u.itemId]
    local cur = {
        token = u.token, itemId = u.itemId, duration = duration,
        label = type(u.label) == 'string' and u.label:sub(1, 48) or 'Using',
    }
    InvAction.current = cur
    InvClient.send({ type = 'using', using = true })
    play(cur, type(hint) == 'table' and type(hint.use) == 'table' and hint.use or {})
end)

-- The server ended it first (a timeout, too soon, the player's death).
RegisterNetEvent(EVENT .. 'useEnd', function(e)
    local cur = InvAction.current
    if cur and type(e) == 'table' and e.token == cur.token then cancel(false) end
end)

local shown -- the screen effect that is on

--- Show `screen` ({ effect, seconds }) of a used item; the newest one counts.
local function screenEffect(screen)
    if type(screen) ~= 'table' or type(screen.effect) ~= 'string' then return end
    if shown then AnimpostfxStop(shown.effect) end
    local mine = { effect = screen.effect }
    shown = mine
    AnimpostfxPlay(mine.effect, 0, true)
    SetTimeout(math.floor(math.max(1, math.min(tonumber(screen.seconds) or 10, 600)) * 1000), function()
        if shown ~= mine then return end
        shown = nil
        AnimpostfxStop(mine.effect)
    end)
end

AddEventHandler('onResourceStop', function(name)
    if name == GetCurrentResourceName() and shown then AnimpostfxStop(shown.effect) end
end)

-- The core committed the use: the action's effects apply now.
RegisterNetEvent(EVENT .. 'used', function(u)
    if type(u) ~= 'table' then return end
    local heal = math.tointeger(u.health)
    local ped = PlayerPedId()
    if heal and heal > 0 and not IsEntityDead(ped) then
        local health, max = GetEntityHealth(ped), GetEntityMaxHealth(ped)
        SetEntityHealth(ped, math.min(max, health + math.min(heal, 200)))
    end
    local hint = Config.items[u.itemId]
    local use = type(hint) == 'table' and hint.use
    if type(use) ~= 'table' or IsEntityDead(ped) then return end
    local armour = math.tointeger(use.armour)
    if armour and armour > GetPedArmour(ped) then SetPedArmour(ped, math.min(armour, 100)) end
    if use.parachute == true then GiveWeaponToPed(ped, GetHashKey('GADGET_PARACHUTE'), 1, false, false) end
    screenEffect(use.screen)
end)

-- Damage stops the action. The game raises this event for hits; the check
-- runs only then, never per frame.
AddEventHandler('gameEventTriggered', function(name, args)
    if not InvAction.current or name ~= 'CEventNetworkEntityDamage' or type(args) ~= 'table' then return end
    if args[1] == PlayerPedId() then cancel(true) end
end)
