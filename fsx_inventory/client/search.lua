-- SPDX-License-Identifier: Apache-2.0
-- Hands up: a key that shows it and tells the server, which lets others
-- search the player meanwhile (Config.search). It only ever opens the
-- player's own bag to others.

local STATE = 'fsx:handsUp'
local ANIM = { dict = 'random@mugging3', clip = 'handsup_standing_base' }
local up = false

local function lower()
    if not up then return end
    up = false
    LocalPlayer.state:set(STATE, false, true)
    StopAnimTask(PlayerPedId(), ANIM.dict, ANIM.clip, 2.0)
end

local function raise()
    local ped = PlayerPedId()
    if IsEntityDead(ped) or IsPedInAnyVehicle(ped, false) then return end
    RequestAnimDict(ANIM.dict)
    local tries = 0
    while not HasAnimDictLoaded(ANIM.dict) and tries < 40 do
        tries = tries + 1
        Wait(25)
    end
    if not HasAnimDictLoaded(ANIM.dict) then return end
    TaskPlayAnim(ped, ANIM.dict, ANIM.clip, 4.0, 4.0, -1, 49, 0.0, false, false, false)
    RemoveAnimDict(ANIM.dict)
    up = true
    LocalPlayer.state:set(STATE, true, true)
    -- Another animation, a car or a fall takes the hands down as well.
    CreateThread(function()
        Wait(500)
        while up do
            if not IsEntityPlayingAnim(PlayerPedId(), ANIM.dict, ANIM.clip, 3) then lower() end
            Wait(500)
        end
    end)
end

if Config.search.enabled and Config.search.handsUp then
    FSXKeys.add({
        name = 'hands', label = 'Hands up', key = Config.keys.hands,
        when = function() return not InvClient.open and not InvAction.current end,
        onPress = function() if up then lower() else raise() end end,
    })
end

AddEventHandler('onResourceStop', function(name)
    if name == GetCurrentResourceName() then lower() end
end)
