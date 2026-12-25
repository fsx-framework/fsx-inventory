# Controls

- [Open and close](#open-and-close)
- [Move items](#move-items)
- [Sort, take and store](#sort-take-and-store)
- [Find items](#find-items)
- [Use items](#use-items)
- [The right-click menu](#the-right-click-menu)
- [Give items](#give-items)
- [Buy items](#buy-items)
- [Search a player](#search-a-player)
- [Look and sound](#look-and-sound)
- [Keyboard only](#keyboard-only)
- [Change the keys](#change-the-keys)

## Open and close

| What | How |
|---|---|
| Open the bag beside the ground | F2, or `/inventory` |
| Open a stash or a shop | E, next to it |
| Open a trunk | F2, behind the vehicle |
| Open a glovebox | F2, in a front seat |
| Open a backpack or a case | Right-click it > Open |
| Close | F2 or Escape |
| See the shortcuts | H |

The inventory closes when the player walks too far away from the panel, or only the panel does: see `leave.close` in [the settings](configuration.md#rules).

## Move items

| What | How |
|---|---|
| A whole stack | Drag it |
| A number you choose | Type it under the name in the middle, then drag. Or Alt+drag and choose |
| Half | Shift+drag |
| One | Ctrl+drag |
| To the other side | Ctrl+click |
| Half to the other side | Ctrl+Shift+click |

- On the same item, the stacks join.
- On another item, the two change places. That needs a whole stack and one free slot.
- One move takes up to 100 of an item.

## Sort, take and store

| Button | What it does |
|---|---|
| Sort | Joins stacks and puts them in order by category, name and amount |
| Take all | Moves everything from the other side into the bag, as far as it fits |
| Store | Moves the items that the other side already has some of |

Sorting leaves the first five slots of the bag where they are.

**Locked slots.** Right-click a slot and choose Lock slot. Sort, Store, Ctrl+click and Drop then leave it alone; dragging still works. Locks are kept on the player's computer, for each character.

## Find items

Type into the search field, or press Ctrl+F. It looks at names, item IDs, rarities and serial numbers on both sides. Everything else turns dark.

The categories beside it show one kind of item. Only categories that have something in them appear, and Other.

Hold the pointer over an item to see its card: description, rarity, weight and, for a weapon, serial number, ammo, condition and attachments.

## Use items

| What | How |
|---|---|
| Use an item | Alt+click, the Use button, or right-click > Use |
| Use one of the first five slots | 1 to 5, with the bag closed |
| See the hotbar | Tab, with the bag closed |
| Stop | X |

The bag closes and a progress bar shows. The item is used up at the end. A player who stops, or is hurt meanwhile, keeps it.

## The right-click menu

| Entry | Shows for |
|---|---|
| Use | Items that can be used |
| Open | Backpacks and cases |
| Buttons of your own | Items that [have them](scripting.md#buttons-on-an-item) |
| Give | Every item |
| Split | Stacks of two or more. The other part goes to the first free slot |
| Drop | Beside the ground |
| Remove an attachment | Weapons that have one |
| Unload | Weapons with rounds in them |
| Copy serial | Items with a serial number. Ctrl+C over the item does the same |
| Lock slot, Unlock slot | Every slot of the bag |

## Give items

Click a stack, type an amount if you want, and press Give. It goes to the nearest player within 3 metres. With several players in reach, a list of up to five appears.

## Buy items

Drag an offer into the bag. That buys one, or the amount typed in the middle. The card shows the price and the most per order. If the price changed meanwhile, the player is asked again.

## Search a player

1. The other player puts their hands up with X, or is down.
2. Stand within 2 metres and type `/search`.
3. Drag items out of their bag into yours.

The other player gets a message when the search starts and for everything that is taken. Nothing can be put into their bag.

## Look and sound

The slider button in the middle opens a panel where players change the size, the layout, the look, the effects and the sounds. A change shows at once and stays for all their characters. "Back to the server's look" undoes everything.

![The panel for look and sound](images/look.jpg)

Owners choose the defaults and [what players may change](configuration.md#what-players-can-change).

## Keyboard only

These keys work in the bag. Items on the other side need the mouse.

| Key | What it does |
|---|---|
| Arrow keys | Go from slot to slot |
| Enter or Space | Pick up a stack, and put it down on another slot |
| Escape | Put it back |
| Menu key, or Shift+F10 | The right-click menu |
| Tab | Go to the buttons |

## Change the keys

Each player changes their keys in the game's settings, under Key Bindings > FiveM. Owners set the [defaults](configuration.md#keys).
