# Places

- [Stashes](#stashes)
- [Shops](#shops)
- [Items on the ground](#items-on-the-ground)
- [Trunks and gloveboxes](#trunks-and-gloveboxes)

Sizes are in `fsx.toml`. After a change there, check it and restart the core:

```sh
fsx-server check --config fsx.toml
```

## Stashes

1. Add the stash to `fsx.toml`:

   ```toml
   [stashes.station_locker]
   label = "Station locker"
   slot_limit = 30
   mass_limit_g = 60000
   owner = "character"
   position = [452.3, -980.9, 30.7]
   radius = 1.5
   ```

2. Add its name to `fsx_stashes` in `fsx_inventory/fxmanifest.lua`:

   ```lua
   fsx_stashes { 'pier_locker', 'station_locker', '@fsx_inventory' }
   ```

3. [Approve the package](installation.md#install) again and restart the core.

| Key | Meaning |
|---|---|
| `label` | The name over the panel |
| `slot_limit` | Slots, 1 to 64 |
| `mass_limit_g` | What it can hold, in grams |
| `owner` | `"character"`: everyone has their own. `"shared"`: one for all |
| `position`, `radius` | Where the marker and the prompt are. Without a position, only [a script](scripting.md) opens it |
| `group`, `min_grade`, `on_duty` | Only members of that group, from that grade, while on duty |

For a stash in another routing bucket, set `stashBuckets` in [`config.lua`](configuration.md#configlua).

## Shops

1. Add the merchant, who keeps the stock, and what they sell to `fsx.toml`:

   ```toml
   [merchants.corner_shop]
   slot_limit = 20
   mass_limit_g = 200000

   [offers."corner.bread"]
   version = 1
   merchant = "corner_shop"
   item = "bread"
   unit_price = "250"
   currency = "USD"
   max_quantity = 5
   access = "remote"
   ```

2. Add the offer to `fsx_offers` in `fsx_inventory/fxmanifest.lua`:

   ```lua
   fsx_offers { 'pier.water', 'corner.bread' }
   ```

3. Add the shop to the list `shops` in `fsx_inventory/config.lua`:

   ```lua
   shops = {
       {
           id = 'pier',
           label = 'Pier kiosk',
           position = { x = -1686.6, y = -1072.4, z = 13.15 },
           radius = 2.0,
           offers = { 'pier.water' },
       },
       {
           id = 'corner',
           label = 'Corner shop',
           position = { x = 25.7, y = -1347.3, z = 29.5 },
           radius = 2.0,
           offers = { 'corner.bread' },
       },
   }
   ```

4. [Approve the package](installation.md#install) again.

5. Fill the stock while the core is stopped, then start it:

   ```sh
   fsx-server shop stock --config fsx.toml --merchant corner_shop --item bread --quantity 20 --reason "opening stock" --operator <your name>
   ```

| Key of an offer | Meaning |
|---|---|
| `version` | Raise it by one whenever you change the offer |
| `unit_price` | In the smallest unit: `"250"` is $2.50 |
| `max_quantity` | The most per order, 1 to 100 |
| `group`, `min_grade`, `on_duty` | Who may buy |

The size of a merchant cannot change after the first start with it, so choose it large enough.

A shop can also have a `bucket`: its routing bucket, or `'any'`. `Config.currencies` sets the symbol and the decimals of each currency.

## Items on the ground

What players drop lies where they stand and shows as a small bag. `fsx.toml` sets the size and how long it stays:

```toml
[inventory.drops]
slot_limit = 20
mass_limit_g = 100000
lifetime_minutes = 30
clear_on_restart = true
```

| Key | Meaning |
|---|---|
| `slot_limit`, `mass_limit_g` | How much fits in one place |
| `lifetime_minutes` | How long items stay after the last change. `0`: for good |
| `clear_on_restart` | Remove them when the core starts |

Without this table, nothing can be dropped. `drops.model` and `drops.marker` in [the settings](configuration.md#places) change how they look.

## Trunks and gloveboxes

They work for vehicles registered in the core. The owner, and characters with a key, can open them.

| | Where the player is | Condition |
|---|---|---|
| Trunk | Behind the vehicle | It is unlocked |
| Glovebox | In a front seat | |

`fsx.toml` sets the size for each class of vehicle. `default` counts for all others:

```toml
[vehicles.storage.default]
trunk_slots = 10
trunk_mass_g = 40000
glovebox_slots = 4
glovebox_mass_g = 2000

[vehicles.storage.van]
trunk_slots = 30
trunk_mass_g = 200000
glovebox_slots = 4
glovebox_mass_g = 2000
```

A key script tells the inventory whether a vehicle is locked, on the server. Without it, the game's own door lock counts:

```lua
Entity(vehicle).state:set('fsx:locked', true, true)
```
