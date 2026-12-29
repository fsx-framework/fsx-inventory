# Configuration

- [Change a setting](#change-a-setting)
- [What players can change](#what-players-can-change)
- [Settings](#settings): [bag](#bag), [size](#size), [look](#look), [slots](#slots), [effects](#effects), [sound](#sound), [closed bag](#while-the-bag-is-closed), [tools](#tools), [places](#places), [rules](#rules)
- [Keys](#keys)
- [Colours and markers](#colours-and-markers)
- [config.lua](#configlua)
- [What the core decides](#what-the-core-decides)

## Change a setting

Copy the line you want from [`settings.example.cfg`](../fsx_inventory/settings.example.cfg) into your `settings.cfg` and change the value:

```cfg
setr fsx:fsx_inventory:bag.slots "40"
setr fsx:fsx_inventory:look.tilt "0"
```

Then run `exec settings.cfg` in the server console. It applies at once, for everyone. Only [keys](#keys) need a restart.

A wrong value is ignored: the default stays, and the server console names the setting.

## What players can change

Players change these in the game, with the slider button: [size](#size), [look](#look), [slots](#slots), [effects](#effects), [sound](#sound) and [while the bag is closed](#while-the-bag-is-closed). Everything else is yours alone.

| | |
|---|---|
| Your value | What every player starts with |
| A player's value | Counts over yours, for that player. Kept on their computer, for all their characters |
| A locked setting | Your value for everyone. Players no longer see it |

Lock settings by name, or all of them with `*`:

```cfg
setr fsx:fsx_inventory:locked "look.tilt look.layout"
```

## Settings

### Bag

| Setting | Default | Values | Meaning |
|---|---|---|---|
| `bag.slots` | `50` | 0–64 | Slots of every character's bag. `0` keeps the size in `fsx.toml` |
| `bag.mass` | `30` | 0–1,000 kg | What a bag can hold. `0` keeps the size in `fsx.toml` |

The core allows 64 slots at most. A bag that holds more than a new size keeps its old size until it fits.

**A larger bag for a group.** Add this at the end of `config.lua`. `grade` is the lowest grade that gets it:

```lua
Config.bag.groups = {
    police = { slots = 60, mass = 45, grade = 1 },
}
```

Backpacks have their size [in `items.lua`](items.md#bags-that-hold-items). Stashes, vehicles and the ground have theirs [in `fsx.toml`](places.md).

### Size

| Setting | Default | Values | Meaning |
|---|---|---|---|
| `size.columns` | `5` | 4–10 | Slots side by side |
| `size.rows` | `5` | 3–8 | Rows before a board scrolls |
| `size.tile` | `115` | 60–150 px | Size of a slot. The screen shrinks when both boards do not fit |
| `size.gap` | `8` | 0–24 px | Space between slots |
| `size.text` | `100` | 80–140 % | Size of the text |

### Look

| Setting | Default | Values | Meaning |
|---|---|---|---|
| `look.layout` | `centre` | `centre`, `edges`, `side` | Where the boards are: in the centre, at the sides of the screen, or both on the right with the character in view |
| `look.tile` | `glass` | `glass`, `solid`, `clear`, `outline` | The look of the slots |
| `look.opacity` | `74` | 0–100 % | How dark the boards are |
| `look.corners` | `10` | 0–28 px | How round the corners are |
| `look.tilt` | `7` | 0–25° | How far the boards turn towards the player |
| `look.lean` | `2` | 0–20° | How far they lean back |
| `look.backdrop` | `45` | 0–100 % | How dark the game gets behind them |
| `look.blur` | `true` | `true`, `false` | Blur the game behind them |
| `look.hideHud` | `true` | `true`, `false` | Hide the HUD while the bag is open. Works with every HUD that reads the state `fsx:page` |
| `look.accent` | empty | a colour | A colour such as `#2f80ed`. Empty uses `theme.accent` |

### Slots

| Setting | Default | Values | Meaning |
|---|---|---|---|
| `tile.names` | `true` | `true`, `false` | Names on the slots |
| `tile.weights` | `true` | `true`, `false` | Weights on the slots |
| `tile.picture` | `70` | 40–100 % | Size of the pictures, in percent of a slot |
| `tile.rarity` | `light` | `light`, `line`, `off` | How rarity shows |

### Effects

| Setting | Default | Values | Meaning |
|---|---|---|---|
| `effects.open` | `rise` | `rise`, `unfold`, `slide`, `zoom`, `fade`, `off` | How the screen opens |
| `effects.hover` | `lift` | `lift`, `light`, `turn`, `off` | What a slot does under the pointer |
| `effects.speed` | `100` | 50–200 % | Speed of the effects |
| `effects.performance` | `false` | `true`, `false` | For slow computers: no effects and no blur |

### Sound

| Setting | Default | Values | Meaning |
|---|---|---|---|
| `sound.enabled` | `true` | `true`, `false` | Sounds |
| `sound.volume` | `35` | 0–100 % | Volume |

### While the bag is closed

| Setting | Default | Values | Meaning |
|---|---|---|---|
| `changes.enabled` | `true` | `true`, `false` | Cards for items that came or went |
| `changes.showMs` | `2600` | 500–10,000 ms | How long those cards show |
| `hotbar.showMs` | `1600` | 300–10,000 ms | How long the hotbar shows after using a slot |
| `hotbar.peekMs` | `3000` | 300–10,000 ms | How long it shows after its own key |
| `hotbar.bottom` | `8.5` | 0–90 % | How far it is from the lower edge of the screen. The cards show above it |

### Tools

| Setting | Default | Values | Meaning |
|---|---|---|---|
| `tools.search` | `true` | `true`, `false` | The search field |
| `tools.categories` | `true` | `true`, `false` | The categories |
| `tools.sort` | `true` | `true`, `false` | The Sort buttons |
| `tools.all` | `true` | `true`, `false` | Take all and Store |
| `tools.locks` | `true` | `true`, `false` | Locked slots |

### Places

| Setting | Default | Values | Meaning |
|---|---|---|---|
| `places.marker.shop` | `true` | `true`, `false` | A marker at shops |
| `places.marker.stash` | `true` | `true`, `false` | A marker at stashes |
| `drops.model` | `prop_paper_bag_small` | a model name | The prop for items on the ground |
| `drops.marker` | `false` | `true`, `false` | A marker over them as well |

### Rules

| Setting | Default | Values | Meaning |
|---|---|---|---|
| `give.showNames` | `true` | `true`, `false` | Character names when giving, and in messages. `false` shows "Player 1" |
| `reach.give` | `3` | 1–10 m | How near someone must stand to be given items |
| `reach.drop` | `2.5` | 1–10 m | How near items on the ground must be |
| `search.enabled` | `true` | `true`, `false` | `/search` and the hands-up key |
| `search.down` | `true` | `true`, `false` | A player who is down can be searched |
| `search.handsUp` | `true` | `true`, `false` | A player with their hands up can be searched |
| `search.reach` | `2` | 1–5 m | How near they must be |
| `leave.close` | `true` | `true`, `false` | The inventory closes when the player leaves the stash, shop, trunk or person they opened. `false` keeps the bag open and closes only the other side |
| `leave.distance` | `0` | 0–50 m | Also leave a stash, a shop or a trunk this far from where it was opened. `0` counts only the reach of the place |
| `shut.down` | `true` | `true`, `false` | Players who are down cannot open their bag |
| `shut.cuffed` | `true` | `true`, `false` | Players in handcuffs cannot open their bag |
| `shut.busy` | `true` | `true`, `false` | Players whose hands are busy cannot open their bag |
| `vehicles.enabled` | `true` | `true`, `false` | Trunks and gloveboxes |
| `vehicles.openBoot` | `true` | `true`, `false` | Lift the lid while the trunk is open |

## Keys

| Setting | Default | Meaning |
|---|---|---|
| `key.open` | `F2` | Opens and closes the bag |
| `key.hotbar` | `TAB` | Shows the hotbar |
| `key.hands` | `X` | Hands up, and down again |
| `key.slot1` to `key.slot5` | `1` to `5` | Uses that slot |

These count for players who join for the first time. FiveM keeps the keys of everyone else; they change them in the game's settings, under Key Bindings > FiveM.

The key at stashes and shops is `keys.interact` in [`config.lua`](#configlua). The key that stops an action is `progress.cancelKey` of [fsx_lib](https://github.com/fsx-framework/fsx-lib/blob/main/docs/configuration.md#keys).

## Colours and markers

The inventory uses the colours and markers of [fsx_lib](https://github.com/fsx-framework/fsx-lib/blob/main/docs/configuration.md#colours). To change them for the inventory only:

```cfg
setr fsx:fsx_inventory:theme.accent "#2f80ed"
setr fsx:fsx_inventory:marker.accent "#2f80ed"
setr fsx:fsx_inventory:marker.point.type "27"
```

## config.lua

These are not in `settings.cfg`. An update replaces the file, so note your changes. Restart the package after a change. Distances are in metres, times in milliseconds.

**Often changed**

| Key | Default | Meaning |
|---|---|---|
| `command` | `inventory` | The command that opens the bag |
| `keys.interact` | `E` | The key at stashes and shops |
| `bag.groups` | none | [Larger bags for groups](#bag) |
| `search.command` | `search` | The command to search a player. Empty: none |
| `shops` | the pier kiosk | [Shops](places.md#shops) |
| `currencies` | `USD` | Symbol and decimals of each currency |
| `details` | serial, ammo, condition, attachments | [Rows on the card](items.md#rows-on-the-card) |
| `stashBuckets` | none | The routing bucket of a stash: a number, or `'any'` |
| `use.default` | 2 seconds, "Using" | The action of an item without one of its own |

**Distances and limits**

| Key | Default | Meaning |
|---|---|---|
| `reach.stash` | 3 | How far a player may walk from a stash that a script opened |
| `reach.bucket` | 0 | The routing bucket of every other stash and shop |
| `reach.feet` | 0.95 | How far below the middle of the player new items lie |
| `reach.tickMs` | 1000 | How often the distance to an open panel is checked |
| `vehicles.boot` | 1.8 | How near the trunk a player must stand |
| `vehicles.reach` | 7 | The farthest a vehicle may be, from its middle |
| `vehicles.types` | `automobile` | [Vehicle types](https://docs.fivem.net/natives/?_0xA273060E) that have a trunk and a glovebox |
| `drops.propRadius` | 50 | From how far items on the ground show |
| `drops.streamRadius` | 60 | From how far they are sent to a player |
| `drops.maxStreamed` | 32 | The most of them for one player |
| `drops.streamMs` | 2000 | How often that list is renewed |
| `drops.markerDistance` | 3 | From how far their marker shows |
| `give.maxChoices` | 5 | The most people in the list when giving |
| `give.chooserMs` | 15000 | How long the player has to choose |
| `use.minMs`, `use.maxMs` | 500, 15000 | The shortest and longest action |
| `use.toleranceMs` | 250 | How much too early an action may end |
| `use.graceMs` | 3000 | How long the server waits after its end |
| `use.deadHealth` | 100 | At this health or less, a player is down |
| `rate.burst`, `rate.perSecond` | 6, 3 | Requests a player can make at once, and per second after that |
| `rate.moves` | 96, 16 | The same for moving, taking and buying |
| `settle.delaysMs` | 500 to 8000 | Waits before asking the core again how a change ended |
| `list.maxPages`, `list.maxRestarts` | 8, 3 | Limits for reading one bag or stash |

## What the core decides

The core keeps the items and checks every move, so these are in `fsx.toml`. They count for other inventories as well.

| What | In `fsx.toml` | Guide |
|---|---|---|
| Items: name, weight, stack size | `[items.<id>]` | [Items](items.md#keys-in-fsxtoml) |
| What food, drinks and medicine give | `use.status` of the item | [Items](items.md#keys-in-fsxtoml) |
| Size of a bag, when `bag.slots` or `bag.mass` is `0` | `[inventory.default_bag]` | [Bag](#bag) |
| Items on the ground: size, how long they stay | `[inventory.drops]` | [Places](places.md#items-on-the-ground) |
| Size of trunks and gloveboxes | `[vehicles.storage.<class>]` | [Places](places.md#trunks-and-gloveboxes) |
| Stashes: size, place, who may open them | `[stashes.<id>]` | [Places](places.md#stashes) |
| Shops: stock and prices | `[merchants.<id>]`, `[offers."<id>"]` | [Places](places.md#shops) |
| Items of a new character | `items` of `[identity.starter]`, such as `items = { water = 2 }` | |
| Decimals of the money | `minor_digits` of `[economy]` | `digits` in `currencies` of [`config.lua`](#configlua) must be the same |

Check the file after a change, then restart the core:

```sh
fsx-server check --config fsx.toml
```
