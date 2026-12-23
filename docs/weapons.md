# Weapons

[`setup/weapons.toml`](../setup/weapons.toml) has 108 weapons, 20 kinds of ammunition and 23 attachments. Players can carry, store, give and trade them. To draw and fire a gun, you need a weapon script.

## Connect a weapon script

In `setup/weapons.toml`, or in `fsx.toml` if you copied it already:

1. Replace every `# use =` with `use =`.
2. Replace every `my_weapons` with the name of your weapon script.
3. Give the script a table with `inventory.use`. Without it the core refuses the file:

   ```toml
   [resources.my_weapons]
   requires = ["inventory"]
   grants = ["inventory.read", "inventory.use", "operation.read", "operation.resolve"]
   ```

4. Check the file and restart the core.

Using a weapon now closes the bag and hands it to that script. The core's guide says how a script [receives a use](https://github.com/fsx-framework/fsx-core/blob/main/docs/scripting.md).

## A weapon in fsx.toml

```toml
[items.weapon_pistol]
label = "Pistol"
mass_g = 900
stack_limit = 1
unique = true
weapon = { hash = "WEAPON_PISTOL", ammo_item = "ammo_pistol" }
use = { consume = 0, handler = "my_weapons" }
```

| Key | Meaning |
|---|---|
| `unique` | Each weapon has its own serial number, ammo and condition |
| `weapon.hash` | The game's name of the weapon |
| `weapon.ammo_item` | The ammunition that loads it |
| `weapon.throwable` | `true` for a weapon that is thrown |

## What the bag shows

The slot and the card of a weapon show what the script wrote into its metadata:

| Metadata | Where it shows |
|---|---|
| `serial` | On the card, and as Copy serial in the menu |
| `ammo` | On the slot and the card |
| `durability` | A bar on the slot, 0 to 100, and on the card |
| `components` | A list of attachment items: their number on the card, and Remove in the menu |

[`Config.details`](items.md#rows-on-the-card) changes the rows of the card.

## Remove attachments and unload

Both entries of the menu call your weapon script. It needs these server exports. Return `true` when the script takes the request:

```lua
exports('detach', function(source, instanceId, attachment)
    -- take the attachment off and give the item back
    return true
end)

exports('unload', function(source, instanceId)
    -- set the ammo to 0 and give the rounds back
    return true
end)
```
