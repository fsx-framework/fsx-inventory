# Items

- [Where things are](#where-things-are)
- [Add an item](#add-an-item)
- [Change an item](#change-an-item)
- [Keys in fsx.toml](#keys-in-fsxtoml)
- [Keys in items.lua](#keys-in-itemslua)
- [What using an item does](#what-using-an-item-does)
- [Pictures](#pictures)
- [Categories](#categories)
- [Rarities](#rarities)
- [Rows on the card](#rows-on-the-card)
- [Bags that hold items](#bags-that-hold-items)
- [Items another script uses](#items-another-script-uses)
- [Your own items](#your-own-items)

The [item list](item-list.md) shows the 201 items it comes with.

## Where things are

An item has two parts:

| Where | What | After a change |
|---|---|---|
| `fsx.toml` | Name, weight, stack size, whether it can be used, hunger and thirst | `fsx-server check --config fsx.toml`, then restart the core |
| `items.lua` in [your own folder](#your-own-items) | Description, picture, category, rarity, animation, health, armor, effects | `refresh` and `ensure my_items` in the server console |

Only the first part is needed. An item without the second one shows its first letters and is in the category Other.

## Add an item

A fish taco that fills hunger, with a picture:

1. In `fsx.toml`:

   ```toml
   [items.fish_taco]
   label = "Fish taco"
   mass_g = 300
   stack_limit = 10
   use = { consume = 1, status = { hunger = 30 } }
   ```

2. Check the file and restart the core:

   ```sh
   fsx-server check --config fsx.toml
   ```

3. Copy the folder [`my_items`](../my_items) into `resources`. Its `items.lua` has the look of the taco, and `images/fish_taco.png` is its picture.

4. In `server.cfg`, below the inventory:

   ```cfg
   ensure fsx_inventory
   ensure my_items
   ```

To put items into a player's bag, use `fsx-server inventory issue` as in [Installation](installation.md#check-that-it-works), a [shop](places.md#shops) or a script.

## Change an item

| To change | Edit |
|---|---|
| Name, weight, stack size | The item in `fsx.toml` |
| How much hunger or thirst it gives | `use.status` in `fsx.toml` |
| Description, category, rarity, animation, health, effects | `items.lua` in [your own folder](#your-own-items) |
| The picture | `images/<item id>.png` in your own folder |

Weight, stack size and `unique` can only change while nobody has the item, also no shop and no stash. An item that was once in `fsx.toml` has to stay there.

In your own `items.lua` you name only what changes:

```lua
Config.items.water.text = 'Straight from the mountains.'
Config.items.bandage.use.health = 30
Config.items.bandage.use.duration = 2000
Config.items.weed_bag.use.screen.seconds = 90
Config.items.coke_bag.use.screen = nil
```

## Keys in fsx.toml

| Key | Meaning |
|---|---|
| `label` | The name |
| `mass_g` | Weight of one, in grams |
| `stack_limit` | How many fit in one slot, 1 to 100 |
| `unique` | `true`: each one is its own item, with its own details. Needs `stack_limit = 1` |
| `use.consume` | How many a use takes. `0` keeps the item |
| `use.status` | Points it adds, or takes with a minus: `{ hunger = 25, thirst = -5 }` |
| `use.handler` | The [script that uses it](#items-another-script-uses) |
| `weapon` | See [Weapons](weapons.md) |

Without `use`, an item cannot be used. `hunger` and `thirst` are names under `[status]` in the core's example. If yours have other names, change the items as well.

An item ID starts with a small letter and has small letters, digits, `_`, `-` and `.`, up to 48 characters.

## Keys in items.lua

```lua
Config.items.bread = {
    text = 'A soft roll. Fills you up a little.',
    category = 'food',
    rarity = 'common',
    use = {
        anim = { dict = 'mp_player_inteat@burger', clip = 'mp_player_int_eat_burger', flag = 49 },
        prop = { model = 'prop_cs_burger_01', bone = 60309, pos = { x = 0.0, y = 0.0, z = -0.02 }, rot = { x = 0.0, y = 0.0, z = 0.0 } },
        duration = 4000,
        label = 'Eating',
    },
}
```

All keys are optional:

| Key | Meaning |
|---|---|
| `text` | A sentence on the card, up to 240 characters |
| `category` | A [category](#categories) |
| `rarity` | A [rarity](#rarities) |
| `picture` | The name of [another picture](#pictures) |
| `icon` | One of fsx_lib's drawn icons, for an item without a picture |
| `use` | [What using it does](#what-using-an-item-does) |
| `bag` | Its size as a [bag that holds items](#bags-that-hold-items) |
| `buttons` | Up to six [entries in the right-click menu](scripting.md#buttons-on-an-item) |

## What using an item does

These go into `use` in `items.lua`:

| Key | Meaning |
|---|---|
| `anim` | The animation: `dict`, `clip` and `flag`. With flag 49 the player can walk meanwhile |
| `prop` | What the player holds: `model`, `bone`, `pos` and `rot`. Bone 60309 is the left hand, which the game's eating and drinking animations use, and 28422 the right hand |
| `duration` | How long it takes, 500 to 15,000 milliseconds |
| `label` | The words on the progress bar |
| `health` | Health it gives back, up to 200 |
| `armour` | Armor the player has afterwards, up to 100 |
| `parachute` | `true`: puts a parachute on |
| `screen` | A screen effect of the game, and for how many seconds, up to 600 |

```lua
Config.items.moonshine = {
    use = {
        duration = 5000,
        label = 'Drinking',
        screen = { effect = 'DrugsDrivingIn', seconds = 40 },
    },
}
```

An item without `use` in `items.lua` takes 2 seconds and shows "Using". `use.default` in [`config.lua`](configuration.md#configlua) changes that.

`health`, `armour`, `parachute` and `screen` apply at the end, together with hunger and thirst. A player who stops, or is hurt meanwhile, keeps the item.

## Pictures

Put `images/<item id>.png` into [your own folder](#your-own-items): 128 x 128 pixels, with a transparent background. This also replaces a picture of the inventory: `images/water.png` becomes the picture of `water`.

Several items can share a picture. `picture` is the name of a file in your `images`, or in the inventory's `assets/items`:

```lua
Config.items.stale_bread = { picture = 'trash_moldy_bread' }
```

## Categories

The filters over the bag. Sort follows their order.

| Categories | |
|---|---|
| `weapons`, `ammo`, `attachments` | An item without a category goes there if its ID starts with `weapon_`, `ammo_` or `att_` |
| `medical`, `food`, `tools`, `materials`, `valuables`, `documents` | |
| `other` | Items without a category, or with one that is not in the list |

Add one in your own `items.lua`. The number is its place in the row:

```lua
table.insert(Config.categories, 1, { id = 'fishing', label = 'Fishing' })
Config.items.fishing_rod = { category = 'fishing' }
```

## Rarities

The light behind an item and the word on its card.

| Rarity | Colour |
|---|---|
| `common` | none |
| `uncommon` | `#4fb477` |
| `rare` | `#3f8fe8` |
| `epic` | `#a566e6` |
| `legendary` | `#f0a52b` |

```lua
Config.rarities.mythic = { label = 'Mythic', colour = '#e23b5a' }
```

## Rows on the card

The card of a unique item, such as a weapon, shows rows from its metadata. Add one in your own `items.lua`. Up to six rows show:

```lua
table.insert(Config.details, { key = 'engraving', label = 'Engraving' })
```

| Key | Meaning |
|---|---|
| `key` | The name in the metadata |
| `label` | The name on the card |
| `suffix` | What follows a number, such as `' %'` |
| `count` | `true`: shows how many entries a list has |

## Bags that hold items

A backpack or a case with slots of its own. Right-click it and choose Open.

1. In `fsx.toml`, make it `unique`:

   ```toml
   [items.backpack]
   label = "Backpack"
   mass_g = 800
   stack_limit = 1
   unique = true
   ```

2. In your own `items.lua`, set its slots, up to 64, and how many kilograms it holds, up to 1,000:

   ```lua
   Config.items.backpack.bag = { slots = 30, mass = 25 }
   ```

- The contents stay in the bag when it is given away, stored or dropped.
- The bag weighs the same, full or empty.
- A bag cannot go into another bag.
- A new size counts the next time the bag is opened. One that holds more keeps its old size until it fits.

**How many bags.** Every bag that was opened once counts as one stash, and a package may have 64. For more:

1. Move the table `[resources.fsx_inventory]` from `resources.approved.toml` into `fsx.toml`.
2. Add a line to it, with up to 4,096:

   ```toml
   stash_limit = 2000
   ```

3. Check the file and restart the core.

You then edit this table yourself: when an update asks for a new permission, add it there.

## Items another script uses

A phone that opens its own screen, for example. Name the script in `fsx.toml`:

```toml
[items.phone.use]
consume = 0
handler = "my_phone"

[resources.my_phone]
requires = ["inventory"]
grants = ["inventory.read", "inventory.use", "operation.read", "operation.resolve"]
```

The script hears of each use on the server:

```lua
FSX.inventory.onUse('phone', function(ctx)
    TriggerClientEvent('my_phone:open', ctx.source)
    return true
end)
```

`ctx` has `source`, `actor`, `slot`, `itemId`, `quantity`, `label` and, for a unique item, `instanceId` and `metadata`. The script needs the [server functions](https://github.com/fsx-framework/fsx-core/blob/main/docs/scripting.md) of the core. The inventory closes before the script runs, and the `use` of `items.lua` does not play.

The phone, radio, lockpick, repair kit, jerrycan, handcuffs and zip tie of the [item list](item-list.md) wait for such a script.

## Your own items

Keep your items and pictures in a folder of your own. An update of the inventory does not touch it, and what it says counts over the inventory's own files.

```text
my_items/
  fxmanifest.lua
  items.lua
  images/
    fish_taco.png
```

The folder may have any name. Its `fxmanifest.lua` needs these lines:

```lua
fsx_items 'items.lua'

files {
    'items.lua',
    'images/*.png',
}
```

`items.lua` can add to and change `Config.items`, `Config.categories`, `Config.rarities` and `Config.details`.

- You can have several such folders. Where two change the same thing, the last one by name counts.
- If the file has an error, the server console says so, and that whole file is left out.
