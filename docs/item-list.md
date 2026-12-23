# Item list

The items in [`setup/items.toml`](../setup/items.toml) and [`setup/weapons.toml`](../setup/weapons.toml). [Installation](installation.md#add-the-items) says how to add them, and [Items](items.md#change-an-item) how to change them.

- **Weight** is for one, and **Stack** is how many fit in one slot.
- An item with nothing under **Using it** can be carried, stored and traded.
- Weapons, ammunition and attachments need a [weapon script](weapons.md) to be used.

| File | Items |
|---|---|
| [`setup/items.toml`](../setup/items.toml) | [Food and drink](#food-and-drink), [Medicine](#medicine), [Tools and gear](#tools-and-gear), [Valuables](#valuables), [Documents](#documents), [Materials](#materials), [Other](#other) |
| [`setup/weapons.toml`](../setup/weapons.toml) | [Handguns](#handguns), [Submachine guns](#submachine-guns), [Rifles and machine guns](#rifles-and-machine-guns), [Shotguns](#shotguns), [Long range](#long-range), [Heavy weapons](#heavy-weapons), [Thrown](#thrown), [Close up](#close-up), [Everyday equipment](#everyday-equipment), [Ammunition](#ammunition), [Attachments](#attachments) |

## Food and drink

| Item | Name | Weight | Stack | Rarity | Using it |
|---|---|---|---|---|---|
| `water` | Water | 500 g | 10 | common | Thirst +35 |
| `sprunk` | Sprunk | 350 g | 10 | common | Thirst +30 |
| `bread` | Bread | 250 g | 10 | common | Hunger +25 |
| `burger` | Burger | 350 g | 10 | common | Hunger +40 |
| `chicken_burger` | Chicken burger | 350 g | 10 | common | Hunger +35 |
| `fries` | Fries | 200 g | 10 | common | Hunger +20 |
| `pizza` | Pizza slice | 250 g | 10 | common | Hunger +30 |
| `whole_pizza` | Pizza | 1 kg | 2 | uncommon | Hunger +80 |
| `pizza_box` | Pizza to go | 1.1 kg | 2 | uncommon | Hunger +80 |
| `taco` | Taco | 300 g | 10 | common | Hunger +30 |
| `donut` | Donut | 120 g | 10 | common | Hunger +15 |
| `mustard` | Mustard | 300 g | 5 | common | Hunger +5 |

## Medicine

| Item | Name | Weight | Stack | Rarity | Using it |
|---|---|---|---|---|---|
| `bandage` | Bandage | 100 g | 20 | uncommon | Health +15 |
| `medkit` | First aid kit | 1.2 kg | 5 | rare | Health +100 |

## Tools and gear

| Item | Name | Weight | Stack | Rarity | Using it |
|---|---|---|---|---|---|
| `body_armor` | Body armor | 4 kg | 1 | rare | Armor 100 |
| `parachute` | Parachute | 7 kg | 1 | rare | Puts on a parachute |
| `backpack` | Backpack | 800 g | 1 | rare | Holds 20 slots, 15 kg |
| `briefcase` | Briefcase | 1.2 kg | 1 | uncommon | Holds 8 slots, 5 kg |
| `hard_case` | Hard case | 2.5 kg | 1 | rare | Holds 12 slots, 10 kg |
| `paper_bag` | Paper bag | 50 g | 1 | common | Holds 5 slots, 3 kg |
| `phone` | Phone | 200 g | 1 | uncommon | Needs [a script](items.md#items-another-script-uses) |
| `radio` | Radio | 400 g | 1 | uncommon | Needs [a script](items.md#items-another-script-uses) |
| `lockpick` | Lockpick | 50 g | 10 | uncommon | Needs [a script](items.md#items-another-script-uses) |
| `repairkit` | Repair kit | 2.5 kg | 2 | uncommon | Needs [a script](items.md#items-another-script-uses) |
| `jerrycan` | Jerrycan | 3 kg | 1 | common | Needs [a script](items.md#items-another-script-uses) |
| `handcuffs` | Handcuffs | 300 g | 5 | uncommon | Needs [a script](items.md#items-another-script-uses) |
| `zip_tie` | Zip tie | 10 g | 20 | common | Needs [a script](items.md#items-another-script-uses) |
| `usb_drive` | USB drive | 20 g | 10 | uncommon |  |

## Valuables

| Item | Name | Weight | Stack | Rarity | Using it |
|---|---|---|---|---|---|
| `cash_roll` | Cash roll | 20 g | 50 | rare |  |
| `dirty_cash` | Dirty cash | 20 g | 50 | rare |  |

## Documents

| Item | Name | Weight | Stack | Rarity | Using it |
|---|---|---|---|---|---|
| `id_card` | ID card | 10 g | 1 | common |  |
| `driver_license` | Driving licence | 10 g | 1 | common |  |
| `bank_card` | Bank card | 10 g | 1 | common |  |
| `wallet` | Wallet | 150 g | 1 | common |  |
| `key_car` | Car key | 30 g | 1 | uncommon |  |
| `key_standard` | Key | 20 g | 1 | common |  |
| `key_antique` | Old key | 60 g | 1 | rare |  |

## Materials

| Item | Name | Weight | Stack | Rarity | Using it |
|---|---|---|---|---|---|
| `scrap_metal` | Scrap metal | 300 g | 50 | common |  |

## Other

| Item | Name | Weight | Stack | Rarity | Using it |
|---|---|---|---|---|---|
| `cigarette` | Cigarette | 5 g | 20 | common | An animation |
| `cigarette_pack` | Pack of cigarettes | 100 g | 10 | common |  |
| `weed_bag` | Bag of weed | 30 g | 20 | uncommon | Hunger −10, Screen effect for 40 seconds |
| `coke_bag` | Bag of cocaine | 30 g | 20 | rare | Thirst −10, Screen effect for 30 seconds |
| `meth_bag` | Bag of meth | 30 g | 20 | rare | Thirst −15, Screen effect for 40 seconds |
| `underwear` | Underwear | 50 g | 5 | common |  |
| `trash_burger` | Half a burger | 150 g | 10 | common |  |
| `trash_chips_bag` | Empty chips bag | 10 g | 20 | common |  |
| `trash_crushed_can` | Crushed can | 20 g | 20 | common |  |
| `trash_garbage_bag` | Garbage bag | 2 kg | 5 | common |  |
| `trash_mixed` | Litter | 300 g | 10 | common |  |
| `trash_moldy_bread` | Mouldy bread | 200 g | 10 | common |  |

## Handguns

| Item | Name | Weight | Ammunition | Rarity |
|---|---|---|---|---|
| `weapon_pistol` | Pistol | 900 g | `ammo_pistol` | rare |
| `weapon_pistol_mk2` | Pistol Mk II | 950 g | `ammo_pistol` | epic |
| `weapon_combatpistol` | Combat pistol | 900 g | `ammo_pistol` | rare |
| `weapon_appistol` | AP pistol | 1.1 kg | `ammo_pistol` | epic |
| `weapon_pistol50` | Pistol .50 | 1.9 kg | `ammo_50` | epic |
| `weapon_heavypistol` | Heavy pistol | 1.3 kg | `ammo_pistol` | rare |
| `weapon_snspistol` | SNS pistol | 500 g | `ammo_22` | uncommon |
| `weapon_snspistol_mk2` | SNS pistol Mk II | 550 g | `ammo_22` | rare |
| `weapon_vintagepistol` | Vintage pistol | 900 g | `ammo_pistol` | rare |
| `weapon_ceramicpistol` | Ceramic pistol | 600 g | `ammo_pistol` | epic |
| `weapon_gadgetpistol` | Perico pistol | 900 g | `ammo_pistol` | legendary |
| `weapon_pistolxm3` | WM 29 pistol | 900 g | `ammo_pistol` | rare |
| `weapon_marksmanpistol` | Marksman pistol | 1.4 kg | `ammo_22` | rare |
| `weapon_revolver` | Heavy revolver | 1.6 kg | `ammo_44` | epic |
| `weapon_revolver_mk2` | Heavy revolver Mk II | 1.7 kg | `ammo_44` | epic |
| `weapon_doubleaction` | Double action revolver | 1.1 kg | `ammo_38` | rare |
| `weapon_navyrevolver` | Navy revolver | 1.3 kg | `ammo_38` | epic |
| `weapon_flaregun` | Flare gun | 800 g | `ammo_flare` | uncommon |
| `weapon_stungun` | Stun gun | 500 g |  | uncommon |

## Submachine guns

| Item | Name | Weight | Ammunition | Rarity |
|---|---|---|---|---|
| `weapon_microsmg` | Micro SMG | 1.5 kg | `ammo_smg` | rare |
| `weapon_minismg` | Mini SMG | 1.4 kg | `ammo_smg` | rare |
| `weapon_smg` | SMG | 2.7 kg | `ammo_smg` | epic |
| `weapon_smg_mk2` | SMG Mk II | 2.8 kg | `ammo_smg` | epic |
| `weapon_assaultsmg` | Assault SMG | 2.9 kg | `ammo_smg` | epic |
| `weapon_combatpdw` | Combat PDW | 2.7 kg | `ammo_smg` | epic |
| `weapon_machinepistol` | Machine pistol | 1.4 kg | `ammo_smg` | rare |
| `weapon_tecpistol` | Tactical SMG | 1.5 kg | `ammo_smg` | rare |

## Rifles and machine guns

| Item | Name | Weight | Ammunition | Rarity |
|---|---|---|---|---|
| `weapon_assaultrifle` | Assault rifle | 3.5 kg | `ammo_rifle_heavy` | epic |
| `weapon_assaultrifle_mk2` | Assault rifle Mk II | 3.7 kg | `ammo_rifle_heavy` | epic |
| `weapon_carbinerifle` | Carbine rifle | 3.2 kg | `ammo_rifle` | epic |
| `weapon_carbinerifle_mk2` | Carbine rifle Mk II | 3.4 kg | `ammo_rifle` | epic |
| `weapon_advancedrifle` | Advanced rifle | 3.3 kg | `ammo_rifle` | epic |
| `weapon_specialcarbine` | Special carbine | 3.4 kg | `ammo_rifle` | epic |
| `weapon_specialcarbine_mk2` | Special carbine Mk II | 3.5 kg | `ammo_rifle` | epic |
| `weapon_bullpuprifle` | Bullpup rifle | 3.3 kg | `ammo_rifle` | epic |
| `weapon_bullpuprifle_mk2` | Bullpup rifle Mk II | 3.4 kg | `ammo_rifle` | epic |
| `weapon_compactrifle` | Compact rifle | 2.6 kg | `ammo_rifle_heavy` | rare |
| `weapon_militaryrifle` | Military rifle | 3.6 kg | `ammo_rifle` | epic |
| `weapon_heavyrifle` | Heavy rifle | 3.9 kg | `ammo_rifle_heavy` | epic |
| `weapon_mg` | Machine gun | 7.5 kg | `ammo_rifle_heavy` | legendary |
| `weapon_combatmg` | Combat MG | 8 kg | `ammo_rifle_heavy` | legendary |
| `weapon_combatmg_mk2` | Combat MG Mk II | 8.3 kg | `ammo_rifle_heavy` | legendary |
| `weapon_gusenberg` | Gusenberg sweeper | 4.8 kg | `ammo_smg` | epic |

## Shotguns

| Item | Name | Weight | Ammunition | Rarity |
|---|---|---|---|---|
| `weapon_pumpshotgun` | Pump shotgun | 3.3 kg | `ammo_shotgun` | epic |
| `weapon_pumpshotgun_mk2` | Pump shotgun Mk II | 3.5 kg | `ammo_shotgun` | epic |
| `weapon_sawnoffshotgun` | Sawed-off shotgun | 2.2 kg | `ammo_shotgun` | rare |
| `weapon_bullpupshotgun` | Bullpup shotgun | 3.4 kg | `ammo_shotgun` | epic |
| `weapon_assaultshotgun` | Assault shotgun | 4.2 kg | `ammo_shotgun` | epic |
| `weapon_heavyshotgun` | Heavy shotgun | 3.9 kg | `ammo_shotgun` | epic |
| `weapon_dbshotgun` | Double barrel shotgun | 2.7 kg | `ammo_shotgun` | rare |
| `weapon_autoshotgun` | Sweeper shotgun | 3.8 kg | `ammo_shotgun` | epic |
| `weapon_combatshotgun` | Combat shotgun | 3.7 kg | `ammo_shotgun` | epic |

## Long range

| Item | Name | Weight | Ammunition | Rarity |
|---|---|---|---|---|
| `weapon_sniperrifle` | Sniper rifle | 6.5 kg | `ammo_sniper` | legendary |
| `weapon_heavysniper` | Heavy sniper | 11 kg | `ammo_heavysniper` | legendary |
| `weapon_heavysniper_mk2` | Heavy sniper Mk II | 11.5 kg | `ammo_heavysniper` | legendary |
| `weapon_marksmanrifle` | Marksman rifle | 5 kg | `ammo_sniper` | epic |
| `weapon_marksmanrifle_mk2` | Marksman rifle Mk II | 5.2 kg | `ammo_sniper` | epic |
| `weapon_precisionrifle` | Precision rifle | 5.5 kg | `ammo_sniper` | epic |
| `weapon_musket` | Musket | 4.5 kg | `ammo_musket` | rare |

## Heavy weapons

| Item | Name | Weight | Ammunition | Rarity |
|---|---|---|---|---|
| `weapon_rpg` | RPG | 7 kg | `ammo_rocket` | legendary |
| `weapon_hominglauncher` | Homing launcher | 9 kg | `ammo_rocket` | legendary |
| `weapon_grenadelauncher` | Grenade launcher | 5.5 kg | `ammo_grenade` | legendary |
| `weapon_grenadelauncher_smoke` | Smoke launcher | 5.5 kg | `ammo_grenade` | epic |
| `weapon_compactlauncher` | Compact launcher | 2.7 kg | `ammo_grenade` | legendary |
| `weapon_minigun` | Minigun | 18 kg | `ammo_rifle_heavy` | legendary |
| `weapon_firework` | Firework launcher | 5 kg | `ammo_firework` | epic |
| `weapon_railgun` | Railgun | 7.5 kg | `ammo_railgun` | legendary |
| `weapon_railgunxm3` | Coil railgun | 7.5 kg | `ammo_railgun` | legendary |
| `weapon_emplauncher` | EMP launcher | 5 kg | `ammo_emp` | legendary |
| `weapon_raypistol` | Up-n-atomizer | 1.2 kg | `ammo_laser` | legendary |
| `weapon_raycarbine` | Unholy hellbringer | 3.5 kg | `ammo_laser` | legendary |
| `weapon_rayminigun` | Widowmaker | 12 kg | `ammo_laser` | legendary |

## Thrown

| Item | Name | Weight | Stack | Rarity |
|---|---|---|---|---|
| `weapon_grenade` | Grenade | 400 g | 5 | epic |
| `weapon_bzgas` | BZ gas | 500 g | 5 | rare |
| `weapon_smokegrenade` | Tear gas | 500 g | 5 | uncommon |
| `weapon_molotov` | Molotov | 700 g | 5 | rare |
| `weapon_stickybomb` | Sticky bomb | 800 g | 5 | epic |
| `weapon_proxmine` | Proximity mine | 900 g | 5 | epic |
| `weapon_pipebomb` | Pipe bomb | 700 g | 5 | epic |
| `weapon_flare` | Flare | 200 g | 5 | uncommon |
| `weapon_acidpackage` | Newspaper | 300 g | 5 | rare |
| `weapon_snowball` | Snowball | 100 g | 5 | common |
| `weapon_ball` | Baseball | 150 g | 5 | common |
| `weapon_gasgrenade` | X gas | 500 g | 5 | rare |

## Close up

| Item | Name | Weight | Stack | Rarity |
|---|---|---|---|---|
| `weapon_knife` | Knife | 300 g | 1 | uncommon |
| `weapon_switchblade` | Switchblade | 200 g | 1 | uncommon |
| `weapon_dagger` | Antique dagger | 400 g | 1 | rare |
| `weapon_machete` | Machete | 700 g | 1 | uncommon |
| `weapon_hatchet` | Hatchet | 900 g | 1 | uncommon |
| `weapon_battleaxe` | Battle axe | 2 kg | 1 | rare |
| `weapon_stone_hatchet` | Stone hatchet | 1.2 kg | 1 | rare |
| `weapon_bat` | Baseball bat | 900 g | 1 | uncommon |
| `weapon_crowbar` | Crowbar | 1.8 kg | 1 | uncommon |
| `weapon_hammer` | Hammer | 800 g | 1 | common |
| `weapon_wrench` | Pipe wrench | 1.5 kg | 1 | common |
| `weapon_golfclub` | Golf club | 500 g | 1 | common |
| `weapon_poolcue` | Pool cue | 500 g | 1 | common |
| `weapon_nightstick` | Nightstick | 600 g | 1 | uncommon |
| `weapon_knuckle` | Brass knuckles | 250 g | 1 | uncommon |
| `weapon_bottle` | Broken bottle | 300 g | 1 | common |
| `weapon_candycane` | Candy cane | 400 g | 1 | uncommon |
| `weapon_flashlight` | Flashlight | 400 g | 1 | common |

## Everyday equipment

| Item | Name | Weight | Stack | Rarity |
|---|---|---|---|---|
| `weapon_fireextinguisher` | Fire extinguisher | 5 kg | 1 | common |
| `weapon_hazardcan` | Hazardous jerrycan | 5 kg | 1 | uncommon |
| `weapon_fertilizercan` | Fertilizer can | 5 kg | 1 | common |
| `weapon_metaldetector` | Metal detector | 2.5 kg | 1 | uncommon |
| `weapon_digiscanner` | Digiscanner | 900 g | 1 | rare |
| `weapon_garbagebag` | Bag of garbage | 2 kg | 1 | common |

## Ammunition

| Item | Name | Weight | Stack | Rarity |
|---|---|---|---|---|
| `ammo_pistol` | Pistol rounds | 8 g | 100 | uncommon |
| `ammo_smg` | SMG rounds | 8 g | 100 | uncommon |
| `ammo_rifle` | Rifle rounds | 12 g | 100 | rare |
| `ammo_rifle_heavy` | Heavy rifle rounds | 16 g | 100 | rare |
| `ammo_shotgun` | Shotgun shells | 35 g | 50 | uncommon |
| `ammo_beanbag` | Beanbag shells | 35 g | 50 | uncommon |
| `ammo_sniper` | Sniper rounds | 25 g | 50 | epic |
| `ammo_heavysniper` | Heavy sniper rounds | 110 g | 20 | epic |
| `ammo_22` | .22 rounds | 4 g | 100 | common |
| `ammo_38` | .38 rounds | 10 g | 100 | uncommon |
| `ammo_44` | .44 rounds | 15 g | 100 | uncommon |
| `ammo_50` | .50 rounds | 20 g | 100 | rare |
| `ammo_musket` | Musket balls | 15 g | 50 | common |
| `ammo_flare` | Flare cartridges | 50 g | 20 | uncommon |
| `ammo_grenade` | Launcher grenades | 250 g | 10 | epic |
| `ammo_rocket` | Rockets | 2.5 kg | 2 | legendary |
| `ammo_firework` | Firework rockets | 800 g | 5 | rare |
| `ammo_railgun` | Railgun charges | 300 g | 10 | legendary |
| `ammo_emp` | EMP charges | 400 g | 10 | epic |
| `ammo_laser` | Energy cells | 200 g | 20 | legendary |

## Attachments

| Item | Name | Weight | Stack | Rarity |
|---|---|---|---|---|
| `att_suppressor` | Suppressor | 250 g | 1 | rare |
| `att_flashlight` | Weapon light | 120 g | 1 | uncommon |
| `att_grip` | Grip | 150 g | 1 | uncommon |
| `att_barrel` | Heavy barrel | 500 g | 1 | rare |
| `att_clip` | Extended magazine | 250 g | 1 | rare |
| `att_magazine_extended_curved` | Extended curved magazine | 300 g | 1 | rare |
| `att_magazine_drum` | Drum magazine | 600 g | 1 | epic |
| `att_scope_small` | Small scope | 150 g | 1 | uncommon |
| `att_scope` | Medium scope | 250 g | 1 | rare |
| `att_scope_large` | Large scope | 400 g | 1 | rare |
| `att_scope_advanced` | Advanced scope | 500 g | 1 | epic |
| `att_scope_holographic` | Holographic sight | 200 g | 1 | rare |
| `att_scope_night_vision` | Night vision scope | 600 g | 1 | epic |
| `att_scope_thermal` | Thermal scope | 700 g | 1 | legendary |
| `att_muzzle_flat` | Flat muzzle brake | 150 g | 1 | uncommon |
| `att_muzzle_tactical` | Tactical muzzle brake | 150 g | 1 | uncommon |
| `att_muzzle_fat` | Fat-end muzzle brake | 180 g | 1 | uncommon |
| `att_muzzle_precision` | Precision muzzle brake | 150 g | 1 | rare |
| `att_muzzle_heavy` | Heavy duty muzzle brake | 250 g | 1 | rare |
| `att_muzzle_slanted` | Slanted muzzle brake | 150 g | 1 | uncommon |
| `att_muzzle_split` | Split-end muzzle brake | 150 g | 1 | uncommon |
| `att_muzzle_squared` | Squared muzzle brake | 150 g | 1 | uncommon |
| `att_muzzle_bell` | Bell-end muzzle brake | 200 g | 1 | rare |
