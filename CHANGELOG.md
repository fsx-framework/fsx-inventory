# Changelog

## Unreleased

- The inventory closes when the player walks away from the stash, shop, trunk or person they opened. `leave.close` set to `false` keeps the bag open, `leave.distance` sets a distance of its own.

## 0.1.1

- Closing the inventory while it loads no longer causes an error.
- `search.down` works: players who are down can be searched when it is on.
- Installation: every module the package needs, and a character script.

## 0.1.0

First version. Needs FSX Core 1.0 and fsx_lib 0.1.0 or newer.

- **Bag:** drag and drop, split, swap, any number of moves in a row, hotbar keys 1 to 5, item pictures, weight and slots.
- **Beside it:** the ground, stashes, shops, trunks, gloveboxes, backpacks and a player you search.
- **Items:** use with an animation and a progress bar, give to someone nearby, leave on the ground. Descriptions, categories, rarities and your own buttons. Your items and pictures in a resource of your own.
- **Ready items:** 201, from food to weapons, with pictures and descriptions. Copy them into `fsx.toml` from `setup/`.
- **Tools:** search, sort, take all, store, locked slots.
- **Settings:** bag size for everyone or by group, layout, size, tilt, colours, effects, sounds, keys, markers and distances in `settings.cfg`. Players can set their own look.
- **Scripting:** open stashes, search players and refuse actions from your own packages.
