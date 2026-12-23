-- SPDX-License-Identifier: Apache-2.0
-- The inventory's client side: the keys, and the bridge between the
-- server's messages and this resource's NUI page. It takes keyboard and
-- mouse focus only while the inventory is open, and releases it on Escape
-- or the key, the server's close, the player's death and resource stop.
--
-- The keys (Config.keys, fsx_lib's FSXKeys). Each sends a request the
-- server does not trust: it finds the actor from the source and measures
-- reach itself.
--   open            open the inventory; the page closes it on the same key
--   slot1 .. slot5  use that bag slot, the inventory closed; with the
--                   `inventory` client field the strip shows at once from it
--                   and the request names the stack, so the server need not
--                   list the bag first
--   hotbar          show the hotbar strip, using nothing
-- The key at a stash or a shop is FSXPoints' (client/props.lua), and the key
-- that stops an item in use is fsx_lib's.
--
-- Messages to the page: { fsx = 1, type = ..., ... }; NUI callbacks from
-- the page pass on only typed fields. The page and this script only
-- request; the server decides.

local RES = GetCurrentResourceName()
local EVENT = RES .. ':'

InvClient = { open = false }

local openKey -- the key that opens the bag

local function send(message)
    message.fsx = 1
    SendNUIMessage(message)
end
InvClient.send = send

local function close(tellServer)
    if not InvClient.open then return false end
    InvClient.open = false
    SetNuiFocus(false, false)
    InvLook.closed()
    send({ type = 'close' })
    InvVehicle.shown(nil)
    if tellServer then TriggerServerEvent(EVENT .. 'close') end
    return true
end
InvClient.close = close

--- The player's own bag key as the page hears it (KeyboardEvent.key or
--- .code): "I" is "i" there unless Shift is down, "Page Up" is "PageUp".
local function closeKeys()
    local text = openKey:text()
    if #text == 1 then return { text, text:lower() } end
    return { (text:gsub(' ', '')) }
end

local fresh -- the item list, until the page has it

RegisterNetEvent(EVENT .. 'open', function(payload)
    if type(payload) ~= 'table' or type(payload.view) ~= 'table' then return end
    fresh = payload.items or fresh
    if IsEntityDead(PlayerPedId()) then
        TriggerServerEvent(EVENT .. 'close')
        return
    end
    InvClient.open = true
    send({
        type = 'open', view = payload.view, panel = payload.panel, items = fresh,
        currencies = payload.currencies, closeKeys = closeKeys(), locked = InvLook.locked(payload.view.owner),
    })
    fresh = nil
    SetNuiFocus(true, true)
    InvLook.opened()
    InvVehicle.shown(payload.panel)
end)

-- For the open page only.
for _, kind in ipairs({ 'view', 'delta', 'result', 'panel', 'chooser', 'confirm' }) do
    RegisterNetEvent(EVENT .. kind, function(payload)
        if InvClient.open and type(payload) == 'table' then
            send({ type = kind, [kind] = payload })
            if kind == 'panel' then InvVehicle.shown(payload) end
        end
    end)
end

-- Notices show whether the page is open or not; the hotbar strip only
-- while it is closed.
RegisterNetEvent(EVENT .. 'notice', function(notice)
    if type(notice) == 'table' then send({ type = 'notice', notice = notice }) end
end)

RegisterNetEvent(EVENT .. 'hotbar', function(hotbar)
    if type(hotbar) == 'table' and not InvClient.open then
        hotbar.showMs = Config.hotbar.showMs
        send({ type = 'hotbar', hotbar = hotbar })
    end
end)

RegisterNetEvent(EVENT .. 'close', function()
    close(false)
end)

-- ------------------------------------------------------------ keys

local function closed() return not InvClient.open end

-- The request names at most a vehicle beside the player; the server knows
-- who pressed the key and checks the vehicle itself.
openKey = FSXKeys.add({
    name = 'open', label = 'Open your bag', key = Config.keys.open,
    when = closed, -- the page closes it on the same key
    onPress = function() TriggerServerEvent(EVENT .. 'request', InvVehicle.target()) end,
})
FSXPoints.key(Config.keys.interact, 'Open a stash or a shop')

--- Slots 1-5 of the player's own bag from the `inventory` client field,
--- when the adapter tracks it: `{ slots, items }` for the strip, or nil.
local function fieldHotbar()
    local inv = FSX and FSX.client and FSX.client.get('inventory')
    if type(inv) ~= 'table' or type(inv.items) ~= 'table' then return nil end
    local slots, items = {}, {}
    for _, it in ipairs(inv.items) do
        local slot, quantity = math.tointeger(it.slot), math.tointeger(it.quantity)
        if slot and slot >= 1 and slot <= 5 and quantity and quantity > 0 and type(it.itemId) == 'string' and #it.itemId <= 48 then
            slots[#slots + 1] = {
                slot = slot, itemId = it.itemId, label = type(it.label) == 'string' and it.label:sub(1, 96) or it.itemId,
                quantity = quantity, instanceId = type(it.instanceId) == 'string' and it.instanceId or nil,
                ammo = type(it.metadata) == 'table' and math.tointeger(it.metadata.ammo) or nil,
                condition = type(it.metadata) == 'table' and math.tointeger(it.metadata.durability) or nil,
            }
            local hint = Config.items[it.itemId]
            items[it.itemId] = { label = slots[#slots].label, icon = type(hint) == 'table' and hint.icon or nil }
        end
    end
    return { slots = slots, items = items }
end

--- Hotbar key n: from the client field, show the strip and name the
--- stack (an empty slot asks nothing); without it, let the server list
--- the bag.
local function hotbarKey(n)
    local bar = fieldHotbar()
    if not bar then return TriggerServerEvent(EVENT .. 'hotbar', n) end
    send({ type = 'hotbar', hotbar = { slots = bar.slots, active = n, items = bar.items, showMs = Config.hotbar.showMs } })
    for _, st in ipairs(bar.slots) do
        if st.slot == n then
            return TriggerServerEvent(EVENT .. 'hotbar', { slot = n, itemId = st.itemId, instanceId = st.instanceId })
        end
    end
end

for n = 1, 5 do
    FSXKeys.add({
        name = 'slot' .. n, label = ('Use hotbar slot %d'):format(n), key = Config.keys.slots[n], when = closed,
        onPress = function() hotbarKey(n) end,
    })
end

FSXKeys.add({
    name = 'hotbar', label = 'Show the hotbar', key = Config.keys.hotbar, when = closed,
    onPress = function()
        local bar = fieldHotbar()
        if bar then send({ type = 'hotbar', hotbar = { slots = bar.slots, items = bar.items, showMs = Config.hotbar.peekMs } }) end
    end,
})

-- ------------------------------------------------------------ page requests

local function int(v)
    return type(v) == 'number' and math.tointeger(v) or nil
end

local function word(v, max)
    return type(v) == 'string' and #v <= max and v or nil
end

local function side(v)
    return (v == 'bag' or v == 'panel') and v or nil
end

--- A page callback that passes on only typed fields: `shape` maps each
--- field to its check, and every field is required but those of `extra`.
local function forward(name, shape, extra)
    RegisterNUICallback(name, function(data, cb)
        if not InvClient.open or type(data) ~= 'table' then return cb({ ok = false }) end
        local out = {}
        for field, check in pairs(shape) do
            out[field] = check(data[field])
            if out[field] == nil then return cb({ ok = false }) end
        end
        for field, check in pairs(extra or {}) do out[field] = check(data[field]) end
        TriggerServerEvent(EVENT .. name, out)
        cb({ ok = true })
    end)
end

local slot = int
local function item(v) return word(v, 48) end
local function tokenOf(v) return word(v, 32) end
local function instance(v) return word(v, 64) end

-- `seq` numbers a move, so its answer finds it; a unique stack is named by
-- its instance.
local MOVE = { seq = int, instanceId = instance }

forward('move', { fromSlot = slot, toSlot = slot, quantity = int, itemId = item }, MOVE)
forward('transfer', { from = side, fromSlot = slot, to = side, toSlot = slot, itemId = item, quantity = int }, MOVE)
forward('swap', { from = side, fromSlot = slot, fromItem = item, to = side, toSlot = slot, toItem = item }, MOVE)
forward('drop', { fromSlot = slot, itemId = item, quantity = int }, MOVE)
forward('give', { fromSlot = slot, itemId = item, quantity = int }, MOVE)
forward('giveTo', { token = tokenOf, choice = int })
forward('use', { slot = slot, itemId = item }, MOVE)
forward('strip', { slot = slot, itemId = item, attachment = item }, MOVE) -- '': its ammo
forward('take', { slot = slot, itemId = item, quantity = int }, MOVE)
forward('openItem', { slot = slot, itemId = item, instanceId = instance })
forward('press', { slot = slot, itemId = item, index = int }, MOVE)
forward('buy', { offerId = item, offerVersion = int, quantity = int })
forward('buyConfirm', { token = tokenOf })

-- What the page has to say while it is closed: fsx_lib shows it.
local KINDS = { success = true, warning = true, error = true }
RegisterNUICallback('toast', function(data, cb)
    local text = type(data) == 'table' and word(data.text, 240)
    if not text or not KINDS[data.kind] then return cb({ ok = false }) end
    FSXBase.toast(text, data.kind)
    cb({ ok = true })
end)

RegisterNUICallback('close', function(_, cb)
    close(true)
    cb({ ok = true })
end)

-- Death closes the inventory. The game raises this event for damage; the
-- check runs only then, never per frame.
AddEventHandler('gameEventTriggered', function(name, args)
    if not InvClient.open or name ~= 'CEventNetworkEntityDamage' or type(args) ~= 'table' then return end
    local ped = PlayerPedId()
    if args[1] == ped and IsEntityDead(ped) then close(true) end
end)

-- This side started (or restarted): ask for the places and drops.
AddEventHandler('onClientResourceStart', function(name)
    if name == RES then TriggerServerEvent(EVENT .. 'hello') end
end)

AddEventHandler('onResourceStop', function(name)
    if name == RES then
        InvClient.open = false
        SetNuiFocus(false, false)
        InvLook.closed()
    end
end)
