-- SPDX-License-Identifier: Apache-2.0
-- What items look like and what using them looks like. Labels, weights,
-- stack limits and which items can be used come from the core's
-- configuration; an item missing here works too. An update replaces this
-- file: keep your own items in a resource of your own (docs/items.md).

-- The categories over the boards, in the order that sorting uses. An item
-- without a category goes by the start of its ID (weapon_, ammo_, att_), or
-- to the one named `other`.
Config.categories = {
    { id = 'weapons', label = 'Weapons' },
    { id = 'ammo', label = 'Ammo' },
    { id = 'attachments', label = 'Attachments' },
    { id = 'medical', label = 'Medical' },
    { id = 'food', label = 'Food' },
    { id = 'tools', label = 'Tools' },
    { id = 'materials', label = 'Materials' },
    { id = 'valuables', label = 'Valuables' },
    { id = 'documents', label = 'Documents' },
    { id = 'other', label = 'Other' },
}

-- The rarities an item may have. Without a colour it gets no light.
Config.rarities = {
    common = { label = 'Common' },
    uncommon = { label = 'Uncommon', colour = '#4fb477' },
    rare = { label = 'Rare', colour = '#3f8fe8' },
    epic = { label = 'Epic', colour = '#a566e6' },
    legendary = { label = 'Legendary', colour = '#f0a52b' },
}

-- By item ID:
--   text      a sentence on its card
--   category  the ID of a category above
--   rarity    the ID of a rarity above
--   picture   the name of another picture, for items that share one
--   icon      one of fsx_lib's drawn icons, for an item without a picture
--   bag       { slots, mass } in kilograms: the item holds items. It must be
--             `unique` in the core's configuration.
--   buttons   { { id, label, close } }: its own entries in the right-click
--             menu, answered by your script (docs/scripting.md). With
--             `close`, the bag closes first.
--   use       what using it looks like:
--     anim     { dict, clip, flag } (49: upper body, looped, can move)
--     prop     { model, bone, pos = { x, y, z }, rot = { x, y, z } }
--              held in the hand while it plays (bone 60309: the left hand,
--              28422: the right hand). Eating and drinking use the left
--     duration how long it takes; the cancel key or being hurt stops it
--     label    the progress bar's words
--     health   health restored when it completes, capped at the maximum
--     armour   armour it brings the player to, up to 100
--     parachute  true: the player wears a parachute afterwards
--     screen   { effect, seconds }: a screen effect of the game
-- Animation names and prop offsets are base-game assets; check them in game.

local EAT = { dict = 'mp_player_inteat@burger', clip = 'mp_player_int_eat_burger', flag = 49 }
local DRINK = { dict = 'mp_player_intdrink', clip = 'loop_bottle', flag = 49 }
local SMOKE = { dict = 'amb@world_human_aa_smoke@male@idle_a', clip = 'idle_c', flag = 49 }
local SNORT = { dict = 'anim@mp_player_intcelebrationmale@face_palm', clip = 'face_palm', flag = 49 }
local MEND = { dict = 'missmic4', clip = 'michael_tux_fidget', flag = 49 }
local DRESS = { dict = 'clothingtie', clip = 'try_tie_negative_a', flag = 49 }

local LEFT, RIGHT = 60309, 28422

--- What is held in the hand `bone`, `z` metres along it.
local function hold(model, bone, z)
    return model and { model = model, bone = bone, pos = { x = 0.0, y = 0.0, z = z }, rot = { x = 0.0, y = 0.0, z = 0.0 } } or nil
end

local function eat(model, ms, z)
    return { anim = EAT, prop = hold(model, LEFT, z or -0.02), duration = ms, label = 'Eating' }
end

local function drink(model, z)
    return { anim = DRINK, prop = hold(model, LEFT, z), duration = 3500, label = 'Drinking' }
end

local function smoke(ms, effect, seconds)
    return { anim = SMOKE, prop = hold('prop_cs_ciggy_01', RIGHT, 0.0), duration = ms, label = 'Smoking', screen = effect and { effect = effect, seconds = seconds } or nil }
end

local function snort(effect, seconds)
    return { anim = SNORT, duration = 3000, label = 'Using', screen = { effect = effect, seconds = seconds } }
end

-- The items of setup/items.toml. Weapons, ammunition and attachments are in
-- weapons.lua.
Config.items = {
    -- Food and drink
    water = {
        category = 'food', rarity = 'common', icon = 'water',
        text = 'Cold tap water in a sealed bottle.',
        use = drink('prop_ld_flow_bottle', 0.05),
    },
    sprunk = {
        category = 'food', rarity = 'common', icon = 'water',
        text = 'Lemon-lime soda with a lot of sugar.',
        use = drink('prop_ld_can_01', 0.03),
    },
    bread = {
        category = 'food', rarity = 'common', icon = 'bread',
        text = 'A soft roll. Fills you up a little.',
        use = eat('prop_cs_burger_01', 4000),
    },
    burger = {
        category = 'food', rarity = 'common', icon = 'bread',
        text = 'Beef, cheese and too much sauce.',
        use = eat('prop_cs_burger_01', 5000),
    },
    chicken_burger = {
        category = 'food', rarity = 'common',
        text = 'Crispy chicken with lettuce and mayo.',
        use = eat('prop_cs_burger_01', 5000),
    },
    fries = {
        category = 'food', rarity = 'common', icon = 'bread',
        text = 'Salted and still warm.',
        use = eat('prop_food_chips', 4000, -0.1),
    },
    pizza = {
        category = 'food', rarity = 'common', icon = 'bread',
        text = 'One slice with ham.',
        use = eat('prop_sandwich_01', 4000),
    },
    whole_pizza = {
        category = 'food', rarity = 'uncommon',
        text = 'A whole ham pizza. Nobody has to know.',
        use = eat('prop_sandwich_01', 10000),
    },
    pizza_box = {
        category = 'food', rarity = 'uncommon',
        text = 'A ham pizza, boxed and lukewarm.',
        use = eat('prop_sandwich_01', 10000),
    },
    taco = {
        category = 'food', rarity = 'common',
        text = 'Crunchy, with extra salsa.',
        use = eat('prop_taco_01', 4000),
    },
    donut = {
        category = 'food', rarity = 'common', icon = 'bread',
        text = 'Pink icing and sprinkles.',
        use = eat('prop_donut_01', 3500),
    },
    mustard = {
        category = 'food', rarity = 'common',
        text = 'Better on something. Still counts as food.',
        use = eat(nil, 3000),
    },
    -- Medicine and protection
    bandage = {
        category = 'medical', rarity = 'uncommon', icon = 'bandage',
        text = 'Stops the bleeding and closes small wounds.',
        use = { anim = MEND, duration = 4000, label = 'Bandaging', health = 15 },
    },
    medkit = {
        category = 'medical', rarity = 'rare',
        text = 'Everything a paramedic needs for one patient.',
        use = { anim = MEND, duration = 9000, label = 'Treating wounds', health = 100 },
    },
    body_armor = {
        category = 'tools', rarity = 'rare',
        text = 'Stops a few rounds. Replaces what is left of the old one.',
        use = { anim = DRESS, duration = 6000, label = 'Putting on armor', armour = 100 },
    },
    parachute = {
        category = 'tools', rarity = 'rare',
        text = 'Packed and ready. Put it on before you jump.',
        use = { anim = DRESS, duration = 5000, label = 'Putting on a parachute', parachute = true },
    },
    -- Smoking and drugs
    cigarette = {
        category = 'other', rarity = 'common',
        text = 'Calms the nerves for a while.',
        use = smoke(8000),
    },
    cigarette_pack = {
        category = 'other', rarity = 'common',
        text = 'Redwood, twenty in a pack.',
    },
    weed_bag = {
        category = 'other', rarity = 'uncommon',
        text = 'Slows the evening down and makes you hungry.',
        use = smoke(8000, 'DrugsDrivingIn', 40),
    },
    coke_bag = {
        category = 'other', rarity = 'rare',
        text = 'Fast, loud and short.',
        use = snort('DrugsTrevorClownsFight', 30),
    },
    meth_bag = {
        category = 'other', rarity = 'rare',
        text = 'Blue. That says enough.',
        use = snort('DrugsMichaelAliensFight', 40),
    },
    -- Bags that hold items
    backpack = {
        category = 'tools', rarity = 'rare',
        text = 'Holds what your pockets cannot.',
        bag = { slots = 20, mass = 15 },
    },
    briefcase = {
        category = 'tools', rarity = 'uncommon',
        text = 'Leather, with a brass lock.',
        bag = { slots = 8, mass = 5 },
    },
    hard_case = {
        category = 'tools', rarity = 'rare',
        text = 'Aluminium, padded inside.',
        bag = { slots = 12, mass = 10 },
    },
    paper_bag = {
        category = 'tools', rarity = 'common',
        text = 'Good for one trip to the shop.',
        bag = { slots = 5, mass = 3 },
    },
    -- Tools
    phone = {
        category = 'tools', rarity = 'uncommon', icon = 'phone',
        text = 'Calls, messages and a cracked corner.',
    },
    radio = {
        category = 'tools', rarity = 'uncommon', icon = 'radio',
        text = 'Talks to everyone on the same channel.',
    },
    lockpick = {
        category = 'tools', rarity = 'uncommon',
        text = 'Thin steel. It bends sooner or later.',
    },
    repairkit = {
        category = 'tools', rarity = 'uncommon',
        text = 'Tools and tape for a broken down vehicle.',
    },
    jerrycan = {
        category = 'tools', rarity = 'common',
        text = 'A can of fuel. Keep it away from fire.',
    },
    handcuffs = {
        category = 'tools', rarity = 'uncommon',
        text = 'Steel, with a double lock.',
    },
    zip_tie = {
        category = 'tools', rarity = 'common',
        text = 'Holds cables. And wrists.',
    },
    usb_drive = {
        category = 'tools', rarity = 'uncommon',
        text = 'No label. Somebody will want it back.',
    },
    -- Keys and documents
    id_card = {
        category = 'documents', rarity = 'common',
        text = 'Who you are, according to the state.',
    },
    driver_license = {
        category = 'documents', rarity = 'common',
        text = 'Allows you to drive on public roads.',
    },
    bank_card = {
        category = 'documents', rarity = 'common',
        text = 'Opens your account at any cash machine.',
    },
    wallet = {
        category = 'documents', rarity = 'common', icon = 'wallet',
        text = 'Worn leather, with room for a few cards.',
    },
    key_car = {
        category = 'documents', rarity = 'uncommon',
        text = 'Two buttons and a scratched badge.',
    },
    key_standard = {
        category = 'documents', rarity = 'common',
        text = 'Fits one door.',
    },
    key_antique = {
        category = 'documents', rarity = 'rare',
        text = 'Heavy iron. The lock must be old too.',
    },
    -- Money and materials
    cash_roll = {
        category = 'valuables', rarity = 'rare',
        text = 'Rolled notes with a rubber band around them.',
    },
    dirty_cash = {
        category = 'valuables', rarity = 'rare',
        text = 'Marked notes. No bank takes them.',
    },
    scrap_metal = {
        category = 'materials', rarity = 'common',
        text = 'Worth something to the right person.',
    },
    -- Odds and ends
    underwear = {
        category = 'other', rarity = 'common',
        text = 'Not yours, probably.',
    },
    trash_burger = {
        category = 'other', rarity = 'common',
        text = 'Someone had enough.',
    },
    trash_chips_bag = {
        category = 'other', rarity = 'common',
        text = 'Only crumbs left.',
    },
    trash_crushed_can = {
        category = 'other', rarity = 'common',
        text = 'Worth a few cents.',
    },
    trash_garbage_bag = {
        category = 'other', rarity = 'common',
        text = 'Tied shut. Leave it that way.',
    },
    trash_mixed = {
        category = 'other', rarity = 'common',
        text = 'Boxes, wrappers and a juice carton.',
    },
    trash_moldy_bread = {
        category = 'other', rarity = 'common',
        text = 'It has fur.',
    },
}
