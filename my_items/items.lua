-- SPDX-License-Identifier: Apache-2.0
-- Your items. The names, weights and what they do are in the core's fsx.toml;
-- here is how they look. The inventory's own items.lua lists every key.
-- A picture is images/<item id>.png, 128 x 128 pixels.

Config.items.fish_taco = {
    category = 'food',
    rarity = 'common',
    text = 'Fried fish, cabbage and lime.',
    use = {
        anim = { dict = 'mp_player_inteat@burger', clip = 'mp_player_int_eat_burger', flag = 49 },
        prop = { model = 'prop_taco_01', bone = 28422, pos = { x = 0.0, y = 0.0, z = -0.02 }, rot = { x = 0.0, y = 0.0, z = 0.0 } },
        duration = 4000,
        label = 'Eating',
    },
}

-- Change an item that the inventory brings:
-- Config.items.water.text = 'Straight from the mountains.'

-- Add a category or a rarity:
-- table.insert(Config.categories, 1, { id = 'fishing', label = 'Fishing' })
-- Config.rarities.mythic = { label = 'Mythic', colour = '#e23b5a' }
