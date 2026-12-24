# fsx_inventory

<p>
  <a href="CHANGELOG.md"><img src="https://img.shields.io/badge/Version-0.1.1-CB0219?style=flat-square&labelColor=000000" alt="Version: 0.1.1"></a>
  <a href="https://github.com/fsx-framework/fsx-core"><img src="https://img.shields.io/badge/FSX_Core-1.0+-CB0219?style=flat-square&labelColor=000000" alt="FSX Core: 1.0+"></a>
  <a href="https://github.com/fsx-framework/fsx-lib"><img src="https://img.shields.io/badge/fsx__lib-0.1+-CB0219?style=flat-square&labelColor=000000" alt="fsx_lib: 0.1+"></a>
  <a href="https://docs.fivem.net/docs/"><img src="https://img.shields.io/badge/FiveM-cerulean-F40552?style=flat-square&labelColor=000000&logo=fivem&logoColor=white" alt="FiveM: cerulean"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-Apache_2.0-555555?style=flat-square&labelColor=000000" alt="License: Apache 2.0"></a>
  <a href="https://discord.gg/6qzN7UUNaG"><img src="https://img.shields.io/badge/Discord-join-5865F2?style=flat-square&labelColor=000000&logo=discord&logoColor=white" alt="Discord: join"></a>
</p>

The inventory of FSX. The player's bag opens beside a second panel: the ground, a stash, a shop, a trunk, a glovebox, a backpack or a player being searched.

![The bag beside a stash](docs/images/inventory.jpg)

## Features

| | |
|---|---|
| **Moving items** | Drag and drop, split, swap, take all, store, sort, locked slots |
| **Finding items** | Search and categories |
| **Using items** | Animation, held object and progress bar; hunger, thirst, health, armor, parachute, screen effects |
| **Hotbar** | Keys 1 to 5 use the first five slots |
| **Players** | Give items to someone nearby, put your hands up, search a player |
| **Places** | Stashes, shops, items on the ground, trunks and gloveboxes |
| **Bags** | Backpacks and cases with slots of their own |
| **Items** | [201 ready items](docs/item-list.md) with pictures, and a folder for your own |
| **Look** | Layout, size, tilt, colours, effects and sounds, for the server and for each player |
| **Scripts** | Open stashes, search players, refuse actions, add buttons to items |

## Requirements

| | |
|---|---|
| [FSX Core](https://github.com/fsx-framework/fsx-core) | 1.0 or newer |
| [fsx_lib](https://github.com/fsx-framework/fsx-lib) | 0.1.0 or newer |
| FXServer | The build FSX Core needs, with OneSync enabled |

## Quick start

1. Copy the `fsx_inventory` folder into `resources`. Keep its name.
2. Add it to `server.cfg`, after the core and the library:

   ```cfg
   ensure fsx_core
   ensure fsx_lib
   ensure fsx_inventory
   ```

3. [Add the items](docs/installation.md#add-the-items) of `setup/` to `fsx.toml`.
4. Approve the package and restart the core:

   ```sh
   fsx-server resources sync --config fsx.toml --resources server-data/resources --apply --only fsx_inventory
   ```

Join, choose a character and press F2. [Installation](docs/installation.md) has every step.

## Documentation

| Guide | What is in it |
|---|---|
| [Installation](docs/installation.md) | Install, add the items, update, remove |
| [Controls](docs/controls.md) | Everything a player can do, with every key |
| [Configuration](docs/configuration.md) | Every setting |
| [Items](docs/items.md) | Add and change items, pictures, categories, bags that hold items |
| [Item list](docs/item-list.md) | The items it comes with |
| [Places](docs/places.md) | Stashes, shops, the ground, trunks and gloveboxes |
| [Weapons](docs/weapons.md) | Connect a weapon script |
| [Scripting](docs/scripting.md) | Functions and events for your own scripts |
| [Troubleshooting](docs/troubleshooting.md) | Problems and what to do |

## Repository layout

| Path | Contents |
|---|---|
| `fsx_inventory/` | The resource to install |
| `fsx_inventory/settings.example.cfg` | Every setting, ready to copy |
| `my_items/` | An example folder for your own items and pictures |
| `setup/` | The ready items for `fsx.toml` |
| `docs/` | The guides |

## Contributing and security

See [CONTRIBUTING.md](CONTRIBUTING.md). Report vulnerabilities privately, as described in [SECURITY.md](SECURITY.md). For questions, join the [Discord](https://discord.gg/6qzN7UUNaG).

## License

[Apache License 2.0](LICENSE).

FSX is an independent project. It is not affiliated with Rockstar Games, Take-Two Interactive or Cfx.re.
