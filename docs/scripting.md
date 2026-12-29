# Scripting

To give, take, count or read items, use the [functions of the core](https://github.com/fsx-framework/fsx-core/blob/main/docs/scripting.md#server-functions). This guide is about what the inventory adds.

- [Functions](#functions)
- [Open a stash](#open-a-stash)
- [Search a player](#search-a-player)
- [When a player moves an item](#when-a-player-moves-an-item)
- [Refuse an action](#refuse-an-action)
- [Buttons on an item](#buttons-on-an-item)
- [States](#states)
- [Weapon scripts](#weapon-scripts)

## Functions

All of them are server exports: `exports.fsx_inventory:open(source)`.

| Function | What it does | Returns |
|---|---|---|
| `open(source)` | Opens the player's bag beside the ground | nothing |
| `openStash(source, stashId)` | [Opens a stash](#open-a-stash) | `true` if it opens |
| `openVehicle(source, netId, part)` | [Opens the trunk or glovebox](#trunks-and-gloveboxes) of a vehicle | `true` if it opens |
| `addVehicleStash(find)` | [Gives vehicles that are not registered a stash](#trunks-and-gloveboxes) | `false` if `find` is not a function |
| `search(source, target, forced)` | [Shows the bag of `target`](#search-a-player) to `source` | `true` if it opens |
| `close(source)` | Closes the inventory | `true` if it was open |
| `isOpen(source)` | | `true` while it is open |
| `addCheck(check)` | [Refuses actions](#refuse-an-action) | `false` if `check` is not a function |

Add `dependency 'fsx_inventory'` to the `fxmanifest.lua` of a script that uses them.

## Open a stash

```lua
RegisterNetEvent('my_motel:openRoom', function()
    local src = source
    if not isTenant(src) then return end
    exports.fsx_inventory:openStash(src, 'motel_locker')
end)
```

- It opens where the player stands and closes when they walk away, 3 metres by default.
- The function does not ask whether the player may open it. Check that first, as above. `group` and `owner` of the stash in `fsx.toml` still count.
- The stash must be in `fsx_stashes` of `fsx_inventory/fxmanifest.lua`. For stashes that your script makes with `FSX.stash.define`, add `'@my_motel'`. [Approve the package](installation.md#install) afterwards.

## Trunks and gloveboxes

```lua
exports.fsx_inventory:openVehicle(source, netId, 'trunk') -- or 'glovebox'
```

The rules are those of the inventory key: the player stands close to the vehicle or sits in front, has a key, and the trunk is not locked.

Only registered vehicles have a trunk and a glovebox. For others, such as the vans of a job, your script can name a stash:

```lua
exports.fsx_inventory:addVehicleStash(function(vehicle)
    if vehicle.part == 'trunk' and isJobVan(vehicle.plate) then return 'van_tools' end
end)
```

| Field | Meaning |
|---|---|
| `source` | The player |
| `netId`, `entity` | The vehicle, on the server |
| `plate` | Its plate |
| `part` | `trunk` or `glovebox` |

Everybody who reaches the vehicle can open such a stash, unless it is locked. It has to be in `fsx_stashes`, as in [Open a stash](#open-a-stash).

## Search a player

```lua
exports.fsx_inventory:search(source, target)
```

`/search` needs the other player to be down or to have their hands up. This function does not, so check first who calls it, such as a police officer on duty. The distance still counts: `search.reach` in [the settings](configuration.md#rules).

`search(source, target, false)` follows the rules of `/search`, and closes when the other player gets up or lowers their hands.

## When a player moves an item

```lua
AddEventHandler('fsx_inventory:moved', function(source) end)
```

Runs on the server after an item went into another slot of the same bag. `player.changed` does not tell about it.

## Refuse an action

A check runs on the server before an item changes hands or is used. Return `false` to refuse:

```lua
exports.fsx_inventory:addCheck(function(what)
    if what.itemId == 'evidence_bag' and what.action == 'drop' then return false end
end)
```

| Field | Meaning |
|---|---|
| `source` | The player |
| `action` | See below |
| `itemId`, `quantity` | The item, and how many |
| `instanceId` | The ID of a unique item |
| `from`, `to` | Where it comes from and goes to: `{ kind, id }`. Not for `use` |

| `action` | When |
|---|---|
| `transfer` | Between the bag and the other side |
| `swap` | Two items change places between the two sides |
| `drop` | Onto the ground |
| `give` | To another player |
| `take` | Out of the bag of a player who is searched |
| `use` | An item is used |

| `kind` | Place |
|---|---|
| `bag` | The player's bag |
| `ground` | The ground |
| `stash` | A stash. `id` is its name |
| `vehicle` | A vehicle. `part` is `trunk` or `glovebox` |
| `item` | A bag that holds items |
| `person` | Another player |

- Moves within one bag or stash are not asked about.
- Answer at once, without `Wait` or a database.
- If a check fails with an error, the action is refused.
- When your script stops, its checks end.

## Buttons on an item

1. In [your own `items.lua`](items.md#your-own-items), add up to six buttons. With `close`, the inventory closes first:

   ```lua
   Config.items.phone.buttons = {
       { id = 'number', label = 'Show my number', close = true },
   }
   ```

2. In your server script:

   ```lua
   AddEventHandler('fsx_inventory:button', function(source, button)
       if button.itemId == 'phone' and button.id == 'number' then
           showNumber(source)
       end
   end)
   ```

`button` has `id`, `itemId`, `slot`, `quantity` and, for a unique item, `instanceId`. The player has the item in their bag at that moment.

## States

| State | On | Meaning |
|---|---|---|
| `fsx:handsUp` | The player | `true` while their hands are up. The inventory sets it |
| `fsx:down` | The player | Set it while they lie on the ground: the bag stays closed |
| `fsx:cuffed` | The player | Set it while they wear handcuffs: the bag stays closed |
| `fsx:busy` | The player | Set it while your script keeps their hands busy: they cannot open the bag, your script can |
| `fsx:locked` | The vehicle | Whether it is locked. Your key script [sets it](places.md#trunks-and-gloveboxes) |

## Weapon scripts

See [Weapons](weapons.md).
