# Installation

- [Before you start](#before-you-start)
- [Install](#install)
- [Add the items](#add-the-items)
- [Check that it works](#check-that-it-works)
- [Leave parts out](#leave-parts-out)
- [Update](#update)
- [Remove](#remove)

## Before you start

| You need | |
|---|---|
| [FSX Core](https://github.com/fsx-framework/fsx-core) | 1.0 or newer, with the modules `identity`, `groups`, `economy`, `inventory`, `shop` and `vehicles`. The ready food and drinks also need `status` |
| [fsx_lib](https://github.com/fsx-framework/fsx-lib) | 0.1.0 or newer |
| A character script | For example [fsx-characters](https://github.com/fsx-framework/fsx-characters) |
| FXServer | The build FSX Core needs, with OneSync enabled |

`fsx.toml` needs this line, so that you can approve packages:

```toml
resource_policy = "resources.approved.toml"
```

The package opens the stash `pier_locker` and sells the offer `pier.water`. Both are in the core's example configuration. If you removed them, also remove them from `fsx_stashes` and `fsx_offers` in `fsx_inventory/fxmanifest.lua`, and the kiosk from `shops` in `config.lua`.

## Install

1. Copy the `fsx_inventory` folder into your server's `resources`. Keep the folder name.

2. Add it to `server.cfg`, after the core and the library:

   ```cfg
   exec settings.cfg

   ensure fsx_core
   ensure fsx_lib
   set fsx_presentation fsx_lib
   ensure fsx_inventory
   ```

3. In `fsx.toml`, let each player's game know its own bag. The hotbar key and the cards for new items need it. If these tables are there already, add to their lists:

   ```toml
   [adapter]
   client_fields = ["inventory"]

   [resources.fsx_core]
   grants = ["inventory.read"]
   ```

4. [Add the items](#add-the-items).

5. Approve the package:

   ```sh
   fsx-server resources sync --config fsx.toml --resources server-data/resources --apply --only fsx_inventory
   ```

6. Check the file, then restart the core and the server:

   ```sh
   fsx-server check --config fsx.toml
   ```

## Add the items

| File | Items |
|---|---|
| [`setup/items.toml`](../setup/items.toml) | 50: food, medicine, armor, drugs, bags, tools, documents, materials |
| [`setup/weapons.toml`](../setup/weapons.toml) | 151: weapons, ammunition, attachments |

An item can be in `fsx.toml` only once. The core's example and the two files both have `water`, `id_card` and `weapon_pistol`, so keep one of each:

| Your server | What to do |
|---|---|
| Nobody has any items yet | Delete these three from `fsx.toml`, with their `.use` and `.weapon` tables. Then copy both files to the end of it |
| Players or shops already have items | Copy both files to the end of `fsx.toml`. Then delete from the copy these three, and every other item you had before |

Leave all other items in `fsx.toml`, also `ammo_9mm`. The core does not start when an item it already knows is missing.

The [item list](item-list.md) shows what is in the two files.

## Check that it works

1. Stop the core and give yourself two bottles of water:

   ```sh
   fsx-server inventory issue --config fsx.toml --character <character ID> --item water --quantity 2 --reason "test" --operator <your name>
   ```

2. Start the core and the server, join and choose your character.
3. Press F2. The bag opens with the water in it.
4. Drag one bottle onto the ground, close the bag and press 1. Your character drinks the other one.

The kiosk on the pier, at `-1686.6, -1072.4, 13.2`, sells water once it has [stock](places.md#shops).

## Leave parts out

| Without | Remove in `fxmanifest.lua` | Set in `config.lua` |
|---|---|---|
| Shops | `'shop'`, `'shop.read'`, `'shop.buy'`, the `fsx_offers` line | `shops = {}` |
| Trunks and gloveboxes | `'vehicles'`, `'vehicle.read'` | `enabled = false` in `vehicles` |
| Bags that hold items | `'stash.manage'`, `'@fsx_inventory'` | |
| A bag size of its own | `'inventory.capacity'`, `'groups.read'` | `bag = { slots = 0, mass = 0, groups = {} }` |

Approve the package again afterwards.

## Update

1. Read the [changelog](../CHANGELOG.md).
2. Note what you changed in `config.lua` and `fxmanifest.lua`.
3. Replace the folder and make those changes again. `settings.cfg` and [your own items](items.md#your-own-items) stay as they are.
4. Approve the package again, then restart the core and the server.

## Remove

Remove the `ensure` line and the folder. The items stay in the core's database.
