# Troubleshooting

Look at the server console first. Lines of the inventory start with `[fsx_inventory]`.

- [Opening](#opening)
- [Items](#items)
- [Stashes, shops and vehicles](#stashes-shops-and-vehicles)
- [Settings](#settings)
- [Starting the core](#starting-the-core)

## Opening

| Problem | What to do |
|---|---|
| F2 does nothing | The player may have another key: Settings > Key Bindings > FiveM. `/inventory` always works. Look for errors in the server console |
| "Select a character first." | The player has not chosen a character yet |
| "Your bag is not available right now (FORBIDDEN)." | [Approve the package](installation.md#install), then restart the core |
| Tab shows no hotbar, no cards for new items | Add `inventory` to `client_fields`. See step 3 of [Install](installation.md#install) |
| The game is slow while the inventory is open | Turn on `effects.performance`, or let the player do it. See [Effects](configuration.md#effects) |

## Items

| Problem | What to do |
|---|---|
| "That cannot be used." | The item has no `use` in `fsx.toml`. A weapon needs a [weapon script](weapons.md); a phone or a lockpick needs [a script too](items.md#items-another-script-uses) |
| An item shows letters and no picture | Its file must be `images/<item id>.png`. Run `refresh` and `ensure my_items` afterwards. See [Pictures](items.md#pictures) |
| My changes to `items.lua` do not show | "the items of ... are left out" in the server console names the error |
| An item is in Other | It has no category, or one that is not in [the list](items.md#categories) |
| "Items cannot be left on the ground here." | Add `[inventory.drops]` to `fsx.toml`. See [Items on the ground](places.md#items-on-the-ground) |
| A backpack does not open | It must be `unique` in `fsx.toml` and have a `bag` size in `items.lua`. "The storage of ... could not be made" in the console: raise `stash_limit`. See [Bags that hold items](items.md#bags-that-hold-items) |
| Nobody can be searched | They must be down or have their hands up, within 2 metres |

## Stashes, shops and vehicles

| Problem | What to do |
|---|---|
| A stash has no marker and no prompt | It needs a `position` in `fsx.toml` and its name in `fsx_stashes`. See [Stashes](places.md#stashes) |
| A shop is empty, or an offer is missing | The offer must be in `fsx.toml`, in `fsx_offers` and in `Config.shops`. The console names it. See [Shops](places.md#shops) |
| "There are not that many." | The merchant has no stock left. Fill it with `fsx-server shop stock` |
| "You are too far away." next to the place | OneSync is off, or the player is in another routing bucket. See `stashBuckets` in [config.lua](configuration.md#configlua) |
| The trunk does not open | The vehicle must be registered in the core and unlocked, and the character needs a key. Stand behind it |

## Settings

| Problem | What to do |
|---|---|
| A setting does not change | Run `exec settings.cfg` in the server console. The line needs `setr`, and no `#` in front |
| One player sees another look | They chose it themselves. [Lock the setting](configuration.md#what-players-can-change) to use yours |
| A new default key does not reach a player | FiveM keeps the key they had. They change it in the game's settings |
| Bags do not get the size of `bag.slots` | The package needs `inventory.capacity`: [approve it](installation.md#install) again. A bag that holds more keeps its old size until it fits |

## Starting the core

`fsx-server check --config fsx.toml` names the problem before you restart.

| It says | What to do |
|---|---|
| "... is not a configured item" | A table still uses an item you removed. See [Add the items](installation.md#add-the-items) |
| "... is not a configured stash" | Add the stash to `fsx.toml`, or take its name out of `fsx_stashes` and approve the package again |
| "... differs from the stored definition and the world holds this item" | Someone has the item. Set `mass_g`, `stack_limit` and `unique` back to what they were |
| "... is defined in this world; it cannot be removed from the config" | Put that item back into `fsx.toml`. Items stay in the file for good, even when nobody has one |
| A key is there twice | An item is in the file twice. Remove one |

Still stuck? Ask on the [Discord](https://discord.gg/6qzN7UUNaG).
