// SPDX-License-Identifier: Apache-2.0
// The picture of an item, in this order:
//   0. the owner's own or the one the item names (setPictures);
//   1. ALIASES: an item ID whose library picture has another name;
//   2. LIBRARY: a picture with the item's own name, underscores aside, so
//      `weapon_assaultrifle` finds weapon_assault_rifle.png, and `att_grip`
//      attachment_grip.png;
//   3. `assets/items/<item id>.png`.
// An item without a picture falls back to fsx_lib's drawn icon or monogram.

const BASE = 'nui://fsx_inventory/assets/items/';
const ITEM_ID = /^[a-z][a-z0-9._-]{0,47}$/;

export const ALIASES = Object.freeze({
  water: 'drink_bottled_water',
  bread: 'weapon_bread_loaf',
  briefcase: 'weapon_briefcase_leather',
  sprunk: 'drink_sprunk',
  burger: 'food_cheeseburger',
  fries: 'food_fries',
  pizza: 'food_ham_pizza_slice',
  donut: 'food_donut',
  cigarette: 'tobacco_cigarette',
  bandage: 'medical_bandage',
  medkit: 'medical_kit',
  phone: 'electronics_phone',
  radio: 'electronics_radio',
  electronics: 'electronics_usb_drive_black',
  id_card: 'card_identity',
  driver_license: 'card_identity',
  bank_card: 'card_bank',
  lockpick: 'tool_lockpick_set',
  door_lockpick: 'tool_lockpick_set',
  repairkit: 'tool_repair_kit_advanced',
  weapon_repairkit: 'tool_repair_kit_advanced',
  wrench: 'weapon_wrench',
  jerrycan: 'weapon_petrol_can',
  scrap_metal: 'material_scrap_metal',
  cash_roll: 'currency_cash',
  weed_bag: 'drug_weed',
  weed_leaf: 'drug_weed',
  coke_bag: 'drug_cocaine',
  weapon_bat: 'weapon_baseball_bat',
  ammo_pistol: 'ammo_9mm',
  ammo_smg: 'ammo_45_caliber',
  chicken_burger: 'food_chicken_burger',
  whole_pizza: 'food_ham_pizza',
  pizza_box: 'food_ham_pizza_box',
  mustard: 'food_mustard',
  body_armor: 'equipment_body_armor',
  parachute: 'equipment_parachute',
  cigarette_pack: 'tobacco_redwood_cigarettes',
  meth_bag: 'drug_meth',
  hard_case: 'weapon_briefcase_hard',
  paper_bag: 'container_paper_bag',
  handcuffs: 'weapon_handcuffs',
  zip_tie: 'equipment_zip_tie',
  usb_drive: 'electronics_usb_drive_black',
  dirty_cash: 'currency_dirty_cash',
  underwear: 'clothing_panties',
  weapon_knuckle: 'weapon_brass_knuckles',
  weapon_bottle: 'weapon_broken_bottle',
  weapon_doubleaction: 'weapon_double_action_revolver',
  weapon_dbshotgun: 'weapon_double_barrel_shotgun',
  weapon_firework: 'weapon_firework_launcher',
  weapon_proxmine: 'weapon_proximity_mine',
  weapon_ball: 'weapon_baseball',
  ammo_rifle_heavy: 'ammo_rifle_2',
  ammo_22: 'ammo_22_caliber',
  ammo_38: 'ammo_38_caliber',
  ammo_44: 'ammo_44_caliber',
  ammo_50: 'ammo_50_caliber',
  att_scope: 'attachment_scope_medium',
  att_clip: 'attachment_magazine_extended_straight',
});

/** Every library picture in assets/items/. */
export const LIBRARY = Object.freeze(`
ammo_22_caliber ammo_38_caliber ammo_44_caliber ammo_45_caliber ammo_50_caliber ammo_9mm ammo_beanbag ammo_emp
ammo_firework ammo_flare ammo_grenade ammo_heavy_sniper ammo_laser ammo_musket ammo_railgun ammo_rifle
ammo_rifle_2 ammo_rocket ammo_shotgun ammo_sniper attachment_barrel attachment_flashlight attachment_grip
attachment_magazine_drum attachment_magazine_extended_curved attachment_magazine_extended_straight
attachment_muzzle_bell attachment_muzzle_fat attachment_muzzle_flat attachment_muzzle_heavy
attachment_muzzle_precision attachment_muzzle_slanted attachment_muzzle_split attachment_muzzle_squared
attachment_muzzle_tactical attachment_scope_advanced attachment_scope_holographic attachment_scope_large
attachment_scope_medium attachment_scope_night_vision attachment_scope_small attachment_scope_thermal
attachment_suppressor backpack card_bank card_identity clothing_panties container_paper_bag currency_cash
currency_dirty_cash drink_bottled_water drink_sprunk drug_cocaine drug_meth drug_weed electronics_phone
electronics_radio electronics_usb_drive_black equipment_body_armor equipment_parachute equipment_zip_tie
food_cheeseburger food_chicken_burger food_donut food_fries food_ham_pizza food_ham_pizza_box
food_ham_pizza_slice food_mustard key_antique key_car key_standard material_scrap_metal medical_bandage
medical_kit taco tobacco_cigarette tobacco_redwood_cigarettes tool_lockpick_set tool_repair_kit_advanced
trash_burger trash_chips_bag trash_crushed_can trash_garbage_bag trash_mixed trash_moldy_bread wallet
weapon_acid_package weapon_advanced_rifle weapon_ap_pistol weapon_assault_rifle weapon_assault_rifle_mk2
weapon_assault_shotgun weapon_assault_smg weapon_auto_shotgun weapon_baseball weapon_baseball_bat
weapon_battle_axe weapon_brass_knuckles weapon_bread_loaf weapon_briefcase_hard weapon_briefcase_leather
weapon_broken_bottle weapon_bullpup_rifle weapon_bullpup_rifle_mk2 weapon_bullpup_shotgun weapon_bz_gas
weapon_candy_cane weapon_carbine_rifle weapon_carbine_rifle_mk2 weapon_ceramic_pistol weapon_combat_mg
weapon_combat_mg_mk2 weapon_combat_pdw weapon_combat_pistol weapon_combat_shotgun weapon_compact_launcher
weapon_compact_rifle weapon_crowbar weapon_dagger weapon_digi_scanner weapon_double_action_revolver
weapon_double_barrel_shotgun weapon_emp_launcher weapon_fertilizer_can weapon_fire_extinguisher
weapon_firework_launcher weapon_flare weapon_flare_gun weapon_flashlight weapon_gadget_pistol weapon_garbage_bag
weapon_gas_grenade weapon_golf_club weapon_grenade weapon_grenade_launcher weapon_grenade_launcher_smoke
weapon_gusenberg weapon_hammer weapon_handcuffs weapon_hatchet weapon_hazard_can weapon_heavy_pistol
weapon_heavy_rifle weapon_heavy_shotgun weapon_heavy_sniper weapon_heavy_sniper_mk2 weapon_homing_launcher
weapon_knife weapon_machete weapon_machine_pistol weapon_marksman_pistol weapon_marksman_rifle
weapon_marksman_rifle_mk2 weapon_metal_detector weapon_mg weapon_micro_smg weapon_military_rifle weapon_mini_smg
weapon_minigun weapon_molotov weapon_musket weapon_navy_revolver weapon_nightstick weapon_petrol_can
weapon_pipe_bomb weapon_pistol weapon_pistol_50 weapon_pistol_mk2 weapon_pistol_xm3 weapon_pool_cue
weapon_precision_rifle weapon_proximity_mine weapon_pump_shotgun weapon_pump_shotgun_mk2 weapon_railgun
weapon_railgun_xm3 weapon_ray_carbine weapon_ray_minigun weapon_ray_pistol weapon_revolver weapon_revolver_mk2
weapon_rpg weapon_sawn_off_shotgun weapon_smg weapon_smg_mk2 weapon_smoke_grenade weapon_sniper_rifle
weapon_snowball weapon_sns_pistol weapon_sns_pistol_mk2 weapon_special_carbine weapon_special_carbine_mk2
weapon_sticky_bomb weapon_stone_hatchet weapon_stun_gun weapon_switchblade weapon_tec_pistol
weapon_vintage_pistol weapon_wrench
`.trim().split(/\s+/));

const squeeze = (name) => name.replaceAll('_', '');
const bySqueezed = new Map(LIBRARY.map((name) => [squeeze(name), name]));

const OWN = /^[A-Za-z0-9_-]{1,64}\/(images|assets\/items)\/[a-z][a-z0-9._-]{0,47}\.png$/;
let own = new Map();

/** Pictures from elsewhere, `{ [itemId]: '<resource>/<path>' }`; they come first. */
export function setPictures(raw) {
  const list = raw !== null && typeof raw === 'object' ? Object.entries(raw) : [];
  own = new Map(list.filter(([id, at]) => ITEM_ID.test(id) && typeof at === 'string' && OWN.test(at)).map(([id, at]) => [id, `nui://${at}`]));
}

/** The picture URL for an item id, or null for an invalid id. */
export function itemImage(id) {
  if (typeof id !== 'string' || !ITEM_ID.test(id)) return null;
  if (own.has(id)) return own.get(id);
  const alias = Object.hasOwn(ALIASES, id) ? ALIASES[id] : null;
  return `${BASE}${alias ?? bySqueezed.get(squeeze(id.replace(/^att_/, 'attachment_'))) ?? id}.png`;
}
