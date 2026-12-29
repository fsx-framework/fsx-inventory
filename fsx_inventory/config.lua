-- SPDX-License-Identifier: Apache-2.0
-- fsx_inventory's places, items and rules. What settings.json lists can be
-- set in settings.cfg without editing this file. Distances are in metres and
-- times in milliseconds. Items are in items.lua.
Config = {
    -- The typed command that opens the bag, in chat or in F8.
    command = 'inventory',

    -- The default keys. Players change theirs in the game's settings, under
    -- Key Bindings > FiveM. Another default for new players, in settings.cfg:
    --   setr fsx:fsx_inventory:key.open "I"
    -- (key.open, key.hotbar, key.hands and key.slot1 to key.slot5)
    keys = { open = 'F2', interact = 'E', hotbar = 'TAB', hands = 'X', slots = { '1', '2', '3', '4', '5' } },

    -- The size of every character's bag: slots (1 to 64) and kilograms. 0
    -- leaves it to the core's configuration. A member of a group listed here
    -- gets its size when that is larger, from `grade` upwards:
    --   groups = { police = { slots = 60, mass = 45, grade = 1 } }
    -- The size of what lies on the ground is [inventory.drops] in the core's
    -- configuration.
    bag = { slots = 50, mass = 30, groups = {} },

    -- Searching a player nearby with /search: someone who is `down`, or who
    -- has their hands up (the `hands` key). Another resource may open a
    -- search of its own (docs/scripting.md).
    search = { enabled = true, command = 'search', reach = 2.0, down = true, handsUp = true },

    -- How long the hotbar shows: after using a slot, and after its own key.
    -- The hotbar key and the cards below need `inventory` in the core's
    -- [adapter] client_fields. `bottom` is its height over the lower edge of
    -- the screen, in percent.
    hotbar = { showMs = 1600, peekMs = 3000, bottom = 8.5 },

    -- A small card for what came into or left the bag while it is closed.
    changes = { enabled = true, showMs = 2600 },

    -- Whether a marker shows at stashes and at shops. Its look is fsx_lib's.
    places = { marker = { stash = true, shop = true } },

    -- Requests per player (opening, gives, uses, purchases): a bucket of
    -- `burst` that refills `perSecond` tokens. `moves` is for moving items,
    -- where sorting a bag asks for many at once. The core has its own limits
    -- as well.
    rate = { burst = 6, perSecond = 3, moves = { burst = 96, perSecond = 16 } },

    -- After OUTCOME_UNKNOWN, a request is settled with
    -- FSX.operation.resolve by its original ID. Waits between attempts
    -- while the core is busy or unreachable; after the last, it is parked
    -- until the player opens the bag or acts again.
    settle = { delaysMs = { 500, 1000, 2000, 4000, 8000 } },

    -- Listing: most pages to read for one container (64 slots at 16 a page
    -- is 4), and how often to restart after STALE_CURSOR.
    list = { maxPages = 8, maxRestarts = 3 },

    -- Reach, checked on the server from server-side positions only. A
    -- stash's radius comes from the core's catalog, a shop's from
    -- Config.shops. `feet` is how far below the ped's origin a new drop
    -- lies. `tickMs`: how often an open inventory checks that the player
    -- is still in reach of its second panel. Stashes and shops are in
    -- routing bucket `bucket` unless set otherwise below; drops and
    -- players carry their own bucket. `stash` is how far a player may walk
    -- from where another resource opened a stash for them.
    reach = { drop = 2.5, give = 3.0, stash = 3.0, feet = 0.95, tickMs = 1000, bucket = 0 },

    -- Out of reach of an open stash, shop, trunk or searched player the
    -- inventory closes; with `close = false` only that side goes away.
    -- `distance`: also once the player is this many metres from where they
    -- opened a stash, a shop or a trunk, however far its reach is. 0: only
    -- the reach counts.
    leave = { close = true, distance = 0 },

    -- The bag stays closed while the player state `fsx:down`, `fsx:cuffed`
    -- or `fsx:busy` is set (docs/scripting.md). Another resource may open it
    -- for a player who is busy.
    shut = { down = true, cuffed = true, busy = true },

    -- Trunks and gloveboxes of registered vehicles (the core's
    -- [vehicles.storage] sizes them), opened with the bag key by the owner
    -- or a character with a key: the trunk from behind the vehicle while it
    -- is unlocked, the glovebox from a front seat. `boot`: how close to the
    -- boot the client looks for a vehicle; `reach`: the server's limit from
    -- the vehicle's middle. `types` are GetVehicleType names that have
    -- them. `openBoot` lifts the lid while the trunk is open.
    vehicles = { enabled = true, boot = 1.8, reach = 7.0, types = { automobile = true }, openBoot = true },

    -- The routing bucket of a stash, when it is not reach.bucket: a number,
    -- or 'any' for a stash reached from every bucket:
    --   stashBuckets = { motel_locker = 'any' }
    stashBuckets = {},

    -- Ground drops. Each open drop near a player shows as a local prop
    -- (never networked), created within `propRadius` and removed beyond
    -- it. The server sends each client the drops within `streamRadius` in
    -- its routing bucket, nearest first, at most `maxStreamed`, every
    -- `streamMs`. With `marker`, a marker is drawn on drops within
    -- `markerDistance` (the only per-frame work, and only then).
    drops = {
        model = 'prop_paper_bag_small',
        propRadius = 50.0,
        streamRadius = 60.0,
        maxStreamed = 32,
        streamMs = 2000,
        marker = false,
        markerDistance = 3.0,
    },

    -- Giving: with `showNames`, the chooser lists nearby characters by
    -- name (needs profile.read); otherwise "Player 1", "Player 2".
    give = { showNames = true, maxChoices = 5, chooserMs = 15000 },

    -- Using items. A use asks the core first (FSX.inventory.requestUse):
    -- an item whose `use` names another resource is used by that resource;
    -- every other one plays its action here and is used when it completes.
    -- The server checks the time an action took against its duration,
    -- less `toleranceMs`, and forgets an action whose client never answers
    -- within its duration plus `graceMs`. A player ped dies at
    -- `deadHealth` health or less. Items with a catalog use but no action
    -- below play `default`.
    use = {
        toleranceMs = 250,
        graceMs = 3000,
        deadHealth = 100,
        minMs = 500,
        maxMs = 15000,
        default = { duration = 2000, label = 'Using' },
    },

    -- Shops: where they are and which of the core's offers they sell. List
    -- each offer in fxmanifest.lua too (fsx_offers). `bucket` is
    -- the shop's routing bucket (reach.bucket when left out), or 'any'.
    shops = {
        {
            id = 'pier',
            label = 'Pier kiosk',
            position = { x = -1686.6, y = -1072.4, z = 13.15 },
            radius = 2.0,
            offers = { 'pier.water' },
        },
    },

    -- Money in minor units, shown with these digits and symbol per
    -- currency (the core's [economy] minor_digits).
    currencies = { USD = { digits = 2, symbol = '$' } },

    -- Tooltip rows of a unique item (a weapon, say), from its metadata,
    -- in this order: `key` is the metadata key, `label` the
    -- row's name, `suffix` follows a number, and `count` shows a list as
    -- how many it holds. Keys an item lacks are skipped; at most 6 rows.
    details = {
        { key = 'serial', label = 'Serial' },
        { key = 'ammo', label = 'Ammo' },
        { key = 'durability', label = 'Condition', suffix = ' %' },
        { key = 'components', label = 'Attachments', count = true },
    },
}
