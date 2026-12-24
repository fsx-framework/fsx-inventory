-- SPDX-License-Identifier: Apache-2.0
-- fsx_inventory: the bag beside a second panel (the ground, a stash, a
-- shop, a trunk or a glovebox), with drag and drop, giving, using items
-- with an animation, a hotbar, and drops shown on the ground.
fx_version 'cerulean'
game 'gta5'

version '0.1.1'
fsx_sdk '>=1.0.0 <2.0.0'
description 'FSX inventory'

-- What this package may do, approved by the server owner with
-- `fsx-server resources sync`. The stash and the offers belong to the
-- places in config.lua and the core's configuration: change them together.
--   Without shops:    leave out 'shop', 'shop.read', 'shop.buy' and
--                     fsx_offers, and set Config.shops = {}
--   Without vehicles: leave out 'vehicles' and 'vehicle.read', and set
--                     vehicles.enabled to false
--   Without bag items: leave out 'stash.manage' and '@fsx_inventory'
--   With the core's bag size: leave out 'inventory.capacity', and set
--                     bag.slots and bag.mass to 0
fsx_requires { 'inventory', 'shop', 'vehicles' }
fsx_grants {
    'profile.read', 'inventory.read', 'inventory.move', 'inventory.transfer',
    'inventory.drop', 'inventory.give', 'inventory.use', 'shop.read', 'shop.buy',
    'operation.read', 'operation.resolve', 'vehicle.read',
    'inventory.capacity', 'groups.read', 'stash.manage',
}
fsx_stashes { 'pier_locker', '@fsx_inventory' }
fsx_offers { 'pier.water' }

-- fsx_core cannot be a `dependency` here: it is server only, and this
-- package has client scripts. Ensure it before this one in server.cfg.
dependency 'fsx_lib'
nui_callback_strict_mode 'true'

fsx_settings 'settings.json'
shared_script 'config.lua'
shared_script 'items.lua'
shared_script 'weapons.lua'
shared_script 'packs.lua'
shared_script '@fsx_lib/modules/options/shared.lua'

server_script '@fsx_core/server/sdk.lua'
server_script 'server/bag.lua'
server_script 'server/views.lua'
server_script 'server/checks.lua'
server_script 'server/reach.lua'
server_script 'server/vehicle.lua'
server_script 'server/catalog.lua'
server_script 'server/pictures.lua'
server_script 'server/ops.lua'
server_script 'server/settle.lua'
server_script 'server/pouch.lua'
server_script 'server/capacity.lua'
server_script 'server/drops.lua'
server_script 'server/queue.lua'
server_script 'server/main.lua'
server_script 'server/swap.lua'
server_script 'server/requests.lua'
server_script 'server/give.lua'
server_script 'server/use.lua'
server_script 'server/weapon.lua'
server_script 'server/shop.lua'
server_script 'server/search.lua'
server_script 'server/rules.lua'

client_script '@fsx_core/client/sdk.lua'
client_script '@fsx_core/client/lib.lua'
client_script '@fsx_lib/modules/base/shared.lua'
client_script '@fsx_lib/modules/base/client.lua'
client_script '@fsx_lib/modules/points/client.lua'
client_script '@fsx_lib/modules/keys/client.lua'
client_script '@fsx_lib/modules/style/theme.lua'
client_script 'client/props.lua'
client_script 'client/action.lua'
client_script 'client/vehicle.lua'
client_script 'client/look.lua'
client_script 'client/main.lua'
client_script 'client/changes.lua'
client_script 'client/search.lua'

ui_page 'html/index.html'

files {
    'settings.json',
    'html/index.html',
    'html/css/screen.css',
    'html/css/tile.css',
    'html/css/drawer.css',
    'html/css/overlays.css',
    'html/app.js',
    'html/lib/grid.js',
    'html/lib/item-images.js',
    'html/lib/messages.js',
    'html/lib/actions.js',
    'html/lib/ghost.js',
    'html/lib/weights.js',
    'html/lib/panels.js',
    'html/lib/predict.js',
    'html/lib/look.js',
    'html/lib/tools.js',
    'html/lib/sound.js',
    'html/lib/money.js',
    'html/ui/state.js',
    'html/ui/view.js',
    'html/ui/drag.js',
    'html/ui/overlays.js',
    'html/ui/hud.js',
    'html/ui/tile.js',
    'html/ui/icons.js',
    'html/ui/look.js',
    'html/ui/screen.js',
    'html/ui/tip.js',
    'html/ui/toolbar.js',
    'html/ui/drawer.js',
    -- Item pictures by item id (html/lib/item-images.js). Owners keep theirs
    -- in a resource of their own (docs/items.md).
    'assets/items/*.png',
}
