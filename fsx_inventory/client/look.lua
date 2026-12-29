-- SPDX-License-Identifier: Apache-2.0
-- The look of the page: the owner's settings and the player's own choices
-- (fsx_lib's FSXOptions) on their way to it, the blur of the game behind it,
-- the HUD that makes room, and each character's locked slots, kept on the
-- player's computer.

InvLook = {}

local BLUR_MS = 180
local MAX_SLOT = 64
local blurred, hidden = false, false

local function push()
    SendNUIMessage({
        fsx = 1, type = 'look', categories = Config.categories, rarities = Config.rarities,
        look = {
            size = Config.size, look = Config.look, tile = Config.tile,
            effects = Config.effects, sound = Config.sound, tools = Config.tools,
            hotbar = Config.hotbar,
        },
    })
end

local function blur(on)
    if on == blurred then return end
    blurred = on
    if on then TriggerScreenblurFadeIn(BLUR_MS + 0.0) else TriggerScreenblurFadeOut(BLUR_MS + 0.0) end
end

--- A HUD hides while this state is set.
local function page(on)
    if on == hidden then return end
    hidden = on
    LocalPlayer.state:set('fsx:page', on or nil, false)
end

--- The bag is on the screen.
function InvLook.opened()
    page(Config.look.hideHud == true)
    blur(Config.look.blur == true and not Config.effects.performance)
end

--- It is gone.
function InvLook.closed()
    page(false)
    blur(false)
end

FSXOptions.onChange(function()
    push()
    if InvClient.open then InvLook.opened() end
end)

InvPacks.onChange(push)

-- Pictures other than this package's own: { [item id] = '<resource>/<path>' }.
local pictures = {}

local function show()
    SendNUIMessage({ fsx = 1, type = 'pictures', pictures = pictures })
end

RegisterNetEvent(GetCurrentResourceName() .. ':pictures', function(list)
    pictures = type(list) == 'table' and list or {}
    show()
end)

-- The page asks once it can listen.
RegisterNUICallback('ready', function(_, cb)
    push()
    show()
    cb({ ok = true })
end)

--- The settings the player may change. `{ key, value }` changes one,
--- `{ key }` goes back to the server's value, `{ all = true }` drops every
--- choice, and nothing only reads.
RegisterNUICallback('setting', function(data, cb)
    if type(data) ~= 'table' then return cb({ ok = false }) end
    if data.all == true or type(data.key) == 'string' then
        local key = data.all ~= true and data.key or nil
        if not FSXOptions.choose(key, key and data.value) then return cb({ ok = false }) end
    end
    cb({ ok = true, view = FSXOptions.view() })
end)

-- ------------------------------------------------------------ locked slots

local function locksKey(owner)
    return 'locks:' .. (type(owner) == 'string' and owner:sub(1, 64) or '')
end

--- `list` as slot numbers, each once.
local function slots(list)
    local out, seen = {}, {}
    for _, v in ipairs(type(list) == 'table' and list or {}) do
        local n = type(v) == 'number' and math.tointeger(v)
        if n and n >= 1 and n <= MAX_SLOT and not seen[n] then
            seen[n] = true
            out[#out + 1] = n
        end
    end
    return out
end

--- The locked slots of the character named `owner`.
function InvLook.locked(owner)
    local ok, list = pcall(json.decode, GetResourceKvpString(locksKey(owner)) or '[]')
    return slots(ok and list)
end

RegisterNUICallback('locks', function(data, cb)
    if type(data) ~= 'table' then return cb({ ok = false }) end
    local list, key = slots(data.slots), locksKey(data.owner)
    if #list == 0 then DeleteResourceKvp(key) else SetResourceKvp(key, json.encode(list)) end
    cb({ ok = true })
end)
