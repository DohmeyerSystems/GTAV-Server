-- Server-side configuration for gym system mechanics
-- This file controls exhaustion, stat progression, and gameplay balance

return {
    debug = false, -- Enable debug logging for troubleshooting (also relays client sync logs to the server console)
    ultraDebug = false, -- ULTRA sync telemetry: while a machine is in use, EVERY client (doer + viewers) dumps its anim/prop/pin state to the server console twice a second. Needs debug = true.

    enableMinigame = false, -- Enable skill check minigame when starting exercises

    gymCreator = { -- /gymcreator command
        enable = true,
        restricted = 'group.admin', -- ox_lib's addCommand restriction string, set to false to disable restriction

        ---@param source number
        ---@return boolean
        canAccess = function(source)
            -- additional checks can be added here
            return true
        end
    },

    -- Exhaustion/fatigue system - prevents spam and adds realism
    exhaustion = {
        enable = false, -- Enable exhaustion system
        recoveryRate = 0.01, -- Recovery per minute (0.01 = 1% per minute)

        enableMuscleGroups = true, -- Enable separate exhaustion tracking per muscle group
        muscleGroups = { -- Muscle groups for targeted exhaustion trackingaustion tracking
            legs = { 'leg_press', 'gymbike', 'treadmill' }, -- Leg exercises
            arms = { 'speedbag', 'gymspeedbag', 'gympullmachine1', 'gympullmachine2', 'bench', 'benchpress' }, -- Arm exercises
            back = { 'gymlatpull', 'gymrowpull', 'pullupbar' }, -- Back exercises
            core = { 'vin_chu', 'yogamat', 'pushups', 'situps' } -- Core/abs exercises
        },

        rates = { -- Exhaustion amount added per exercise completion (0-1 scale)
            vin_chu = 0.2,
            leg_press = 0.3,
            speedbag = 0.15,
            gymbike = 0.25,
            gymlatpull = 0.2,
            gympullmachine1 = 0.3,
            gympullmachine2 = 0.3,
            gymrowpull = 0.3,
            gymspeedbag = 0.3,
            bench = 0.3,
            benchpress = 0.3,
            pullupbar = 0.25,
            yogamat = 0.1,
            pushups = 0.2,
            situps = 0.2,
            treadmill = 0.15,
        }
    },

    -- Groups system - allows creating, saving, loading, and editing prop groups
    -- Groups are stored in groups/saved_groups.json (persists across restarts)
    groups = {
        enable = true, -- Enable the groups system
        -- Groups are accessed via /gymcreator -> "Manage Groups"
        -- Permission is inherited from gymCreator.restricted above

        -- Whether the original creator of a group can edit their own groups (without admin permission)
        creatorCanEdit = true,
        -- Whether the original creator of a group can delete their own groups (without admin permission)
        creatorCanDelete = false,

        -- Despawn monitoring interval (in ms) - how often to re-check for respawned world props
        -- while a player is inside a group's location. Lower = more responsive, higher = less CPU
        despawnCheckInterval = 10000, -- 10 seconds
    },

    -- Membership system - optionally restrict gym usage to members
    -- Members are stored in membership/members.json (persists across restarts)
    -- Other resources can override the check via exports (see DOCUMENTATION.md)
    membership = {
        enable = false, -- Global toggle. When true, ALL gym locations require membership.
        -- Individual config locations can opt out by setting requireMembership = false.
        -- Groups do NOT require membership by default (toggle per-group via Manage Groups menu).
        -- Custom-spawned equipment (via /gymcreator) never requires membership.

        -- Locations that NEVER require membership (by name)
        -- These are the location names used when creating gym locations (e.g., 'prison', 'vinewood')
        -- Useful for locations from external resources (prison gyms, etc.)
        exemptLocations = {
            'prison',
            'mrpd',   -- MRPD police gym — always free, no membership required
        },

        -- Admin commands for memberships
        -- /gymmembership <playerId> [days]   → grant (no days = permanent)
        -- /gymrevoke <playerId>              → revoke
        commandRestricted = 'group.admin', -- ACE restriction for the commands, set to false to disable
    },

    -- Player stats progression system.
    --
    -- The stat LIST lives in `definitions` below. The engine derives everything
    -- from it (storage defaults, the decay loop, the /gymstats menu, the training
    -- summary, the stat exports), so adding a stat is:
    --   1. one entry in `definitions` (name, decay, menu icon + colours)
    --   2. its gains per machine in `rates`
    --   3. two locale keys in every locales/*.json you ship:
    --      stats_<name>_title and stats_<name>_desc
    --   4. its gameplay effect in config/client.lua applyGymStats (optional)
    --   5. a providerMap entry per third-party provider that has an equivalent
    --      (optional: an unmapped stat is simply never pushed)
    -- Order here = display order everywhere.
    --
    -- speed         = sprint speed          (trained by leg exercises)
    -- stamina       = endurance & recovery  (trained by cardio exercises)
    -- combat        = melee damage          (trained by punching / combat dummy)
    -- strength      = damage resistance     (trained by upper body pulls & bench)
    -- lung_capacity = underwater breath     (trained by cardio: bike, rowing, treadmill)
    stats = {
        enable = true, -- Enable stat progression

        definitions = {
            -- decay       : loss per minute when not training, scaled by
            --               decrease.multiplier (internal provider only). 0 = never decays
            -- icon        : Font Awesome icon name for the /gymstats row
            -- iconColor   : hex colour of that icon
            -- colorScheme : ox_lib (mantine) colour of the progress bar
            { name = 'speed',         decay = 0.02,  icon = 'person-running', iconColor = '#3b82f6', colorScheme = 'blue'   },
            { name = 'stamina',       decay = 0.02,  icon = 'heart-pulse',    iconColor = '#22c55e', colorScheme = 'green'  },
            { name = 'combat',        decay = 0.015, icon = 'hand-fist',      iconColor = '#ef4444', colorScheme = 'red'    },
            { name = 'strength',      decay = 0.01,  icon = 'shield-halved',  iconColor = '#f59e0b', colorScheme = 'yellow' },
            { name = 'lung_capacity', decay = 0.01,  icon = 'water',          iconColor = '#06b6d4', colorScheme = 'cyan'   },
        },

        -- Third-party stat provider. When set to anything but 'internal', every
        -- rep's stat gains are pushed into that resource's own stat database
        -- (names mapped below) instead of anim_core's storage. The provider then
        -- owns progression, decay, item boosters AND gameplay effects —
        -- anim_core's own sprint/melee/resist modifiers stay at baseline and its
        -- decay loop is disabled. /gymstats shows the provider's values
        -- (vms_gym opens its own statistics menu).
        provider = 'internal', -- 'internal' | 'rtx_gym' | 'vms_gym' | 'OT_skills' | 'devhub_skillTree'

        providerMap = { -- anim_core stat -> provider stat/skill name
            rtx_gym = {
                -- Confirmed by the rtx_gym vendor (2026-07-30). Their full stat
                -- list: strenght, condition, swimming, hygiene, energy.
                -- 'strenght' is their exact (misspelled) key — do NOT correct the
                -- spelling or every push silently no-ops. rtx ships no combat
                -- stat, so combat folds onto strength exactly as it does for
                -- vms_gym. hygiene/energy have no anim_core equivalent (needs,
                -- not trained stats); swimming is the closest thing to breath.
                speed = 'condition',
                stamina = 'condition',
                combat = 'strenght',
                strength = 'strenght',
                lung_capacity = 'swimming',
            },
            vms_gym = {
                -- 'strenght' is vms_gym's exact (misspelled) skill name — do not
                -- correct the spelling or every push silently no-ops.
                -- No lung_capacity entry: vms has no swim/breath skill, so that
                -- stat is simply not pushed (folding it onto condition would
                -- double-count the bike's stamina push).
                speed = 'condition',
                stamina = 'condition',
                combat = 'strenght', -- vms has no combat skill; their strength drives melee power
                strength = 'strenght',
            },
            OT_skills = {
                -- OT_skills default skill names. combat/speed fold onto
                -- strength/stamina because OT ships no unarmed or agility skill
                -- by default. If you've registered your own (e.g. a 'fitness'
                -- skill), remap here — the names must match your OT config.
                -- lung_capacity is unmapped for the same reason; add
                -- lung_capacity = '<your skill>' if you registered one.
                strength = 'strength',
                stamina = 'stamina',
                combat = 'strength',
                speed = 'stamina',
            },
            devhub_skillTree = {
                -- devhub is category-XP, not per-stat: XP feeds a whole category
                -- and skills inside are unlocked with points. All five stats feed
                -- one category (default 'personal' = devhub's built-in fitness
                -- tree: run/swim/stamina/HP). If you built separate trees you can
                -- split them, e.g. strength/combat = 'strength', speed/stamina/
                -- lung_capacity = 'cardio'.
                strength = 'personal',
                stamina = 'personal',
                combat = 'personal',
                speed = 'personal',
                lung_capacity = 'personal',
            },
        },

        -- XP-based providers only (OT_skills, devhub_skillTree): they store XP,
        -- not a 0-100 stat, so per-rep deltas are banked as fractional XP and
        -- flushed as whole XP. Per-provider because each system needs a different
        -- magnitude per level — OT reps land near fishing pace at 1.0, but devhub
        -- levels need ~100 XP so it wants a bigger push. Tune the active one;
        -- the other providers ignore this entirely.
        xpScale = {
            OT_skills = 1.0,
            devhub_skillTree = 20,
        },

        rates = { -- Stat gains per exercise completion
            vin_chu = { combat = 0.4 },
            leg_press = { speed = 0.1 },
            speedbag = { combat = 0.4 },
            gymbike = { stamina = 0.1, lung_capacity = 0.05 },
            gymlatpull = { strength = 0.1 },
            gympullmachine1 = { strength = 0.1 },
            gympullmachine2 = { strength = 0.1 },
            gymrowpull = { stamina = 0.3, strength = 0.3, lung_capacity = 0.1 },
            gymspeedbag = { combat = 0.4 },
            bench = { strength = 0.1 },
            benchpress = { strength = 0.1 },
            pullupbar = { strength = 0.1, stamina = 0.1 },
            yogamat = { stamina = 0.1 },
            pushups = { strength = 0.2, stamina = 0.1 },
            situps = { strength = 0.2, stamina = 0.1 },
            -- treadmill: per LOOP CYCLE at WALK. run/sprint scale this via the
            -- per-mode `mult` in config_c.lua, because walk and sprint share a
            -- clip length and would otherwise tick at the same value.
            --
            -- Deliberately ~10x lower than the per-rep machines: this is PASSIVE
            -- income. A walk cycle is 2.067s, so ~29 ticks/min — at 0.01 that is
            -- +0.29 stamina/min walking, ~+0.73/min sprinting. Repping a bench
            -- by hand earns far more per minute, which is the point.
            treadmill = { stamina = 0.01, speed = 0.005, lung_capacity = 0.0025 },
        },

        decrease = {
            enable = true, -- Set to false to disable stat decay entirely
            multiplier = 1.0, -- Global multiplier for decay rates (0.5 = half speed, 2.0 = double speed)
            -- Per-stat decay rates live in definitions[].decay above (moved in 1.7.0).
        }
    },

    -- Supplements: any inventory item can grant a timed gym buff. We ship NO
    -- items — the names below are what your server already has (QBCore
    -- defaults, ox_inventory defaults, MXC utility_vending). An entry whose
    -- item does not exist on your inventory stays dormant; the boot log lists
    -- exactly which ones activated. Add your own by item name.
    --
    --   duration   minutes the buff lasts (real time, keeps running offline)
    --   cooldown   minutes before the same item can be used again
    --   gains      { stat = multiplier } applied to rep gains (highest wins, no stacking)
    --   decay      { stat = multiplier } applied to that stat's decay while active
    --   exhaustion 'clear' wipes muscle fatigue on use
    supplements = {
        enable = 'auto',      -- 'auto' | true | false. auto: on with internal stats, OFF under a third-party provider
                              -- (their booster items may already scale our pushes; set true to force it on)
        inventory = 'auto',   -- 'auto' | 'ox_inventory' | 'qb' | 'none'. How item USE is observed. auto picks
                              -- ox_inventory when started, else qb-core's useable items, else none (shop-only)

        -- use: 'eat' | 'drink' | 'coffee' -> the animation played when a shop purchase is
        -- consumed on the spot (clips in config_c.lua useAnims). Inventory use animates itself.
        items = {
            -- QBCore defaults (qb-core/shared/items.lua)
            twerks_candy  = { duration = 5,  cooldown = 5,  gains = { stamina = 1.10 }, use = 'eat' },
            snikkel_candy = { duration = 5,  cooldown = 5,  gains = { stamina = 1.10 }, use = 'eat' },
            water_bottle  = { exhaustion = 'clear', use = 'drink' },
            coffee        = { duration = 10, cooldown = 10, gains = { speed = 1.10 }, use = 'coffee' },
            kurkakola     = { duration = 10, cooldown = 5,  gains = { stamina = 1.10, speed = 1.10 }, use = 'drink' },
            -- ox_inventory defaults
            water         = { exhaustion = 'clear', use = 'drink' },
            sprunk        = { duration = 10, cooldown = 5,  gains = { stamina = 1.10, speed = 1.10 }, use = 'drink' },
            -- MXC utility_vending
            can_sprunk    = { duration = 10, cooldown = 5,  gains = { stamina = 1.10, speed = 1.10 }, use = 'drink' },
            can_cola      = { duration = 10, cooldown = 5,  gains = { stamina = 1.10, speed = 1.10 }, use = 'drink' },
            can_junk      = { duration = 10, cooldown = 5,  gains = { stamina = 1.10, speed = 1.10 }, use = 'drink' },
            can_orang     = { duration = 10, cooldown = 5,  gains = { stamina = 1.10, speed = 1.10 }, use = 'drink' },
            bottle_cola   = { duration = 10, cooldown = 5,  gains = { stamina = 1.10, speed = 1.10 }, use = 'drink' },
            bottle_sprunk = { duration = 10, cooldown = 5,  gains = { stamina = 1.10, speed = 1.10 }, use = 'drink' },
            bottle_orang  = { duration = 10, cooldown = 5,  gains = { stamina = 1.10, speed = 1.10 }, use = 'drink' },
            bottle_junk   = { duration = 10, cooldown = 5,  gains = { stamina = 1.10, speed = 1.10 }, use = 'drink' },
            bottle_tonic  = { duration = 10, cooldown = 5,  gains = { stamina = 1.10 }, use = 'drink' },
            chocolate_meteorite = { duration = 5, cooldown = 5, gains = { stamina = 1.10 }, use = 'eat' },
            chocolate_captain   = { duration = 5, cooldown = 5, gains = { stamina = 1.10 }, use = 'eat' },
            candy_zebra   = { duration = 5,  cooldown = 5,  gains = { stamina = 1.10 }, use = 'eat' },
            candy_psqs    = { duration = 5,  cooldown = 5,  gains = { stamina = 1.10 }, use = 'eat' },
            bottle_water  = { exhaustion = 'clear', use = 'drink' },
        },

        -- The shop: the placeable Supplement Shop (Gym Builder) and the map
        -- machines listed in config_c.lua shop.worldModels. A row is
        --   item  = what lands in the bag and which buff (must be mapped above; a name
        --           your inventory does not know is consumed on the spot instead),
        --   label = the name shown on the machine,
        --   prop  = the hand prop for the eat/drink animation,
        --   price.
        -- Several rows may share one item: GTA's own snacks, same buff, own price.
        shop = {
            -- false = no shop at all: placed Supplement Shops stop offering their
            -- menu, map vending machines are left alone, and the server refuses any
            -- purchase. Item buffs still work (supplements.enable governs those).
            enable = true,
            moneyType = 'bank',   -- 'bank' | 'cash'
            -- false: the item goes into the bag when the inventory knows it, and the
            -- buff waits until they use it. true: it is always consumed at the machine
            -- (the animation plays, the buff starts, nothing is added). A single row can
            -- set its own `instantUse = true`.
            instantUse = false,
            -- what every machine sells unless its prop model has its own list below
            items = {
                { item = 'twerks_candy',  label = 'Meteorite',  price = 50, prop = 'prop_choc_meto' },
                { item = 'snikkel_candy', label = 'EgoChaser',  price = 50, prop = 'prop_choc_ego' },
                { item = 'twerks_candy',  label = "P's & Q's",  price = 45, prop = 'prop_choc_pq' },
                { item = 'water_bottle',  label = 'Water',      price = 20, prop = 'prop_ld_flow_bottle' },
            },
            -- per prop model: map machines of that model, and a placed shop that uses it
            byModel = {
                prop_vend_soda_02 = {   -- Sprunk machine
                    { item = 'sprunk',    label = 'Sprunk',       price = 30, prop = 'prop_ld_can_01' },
                    { item = 'sprunk',    label = 'Sprunk Light', price = 30, prop = 'prop_ld_can_01' },
                    { item = 'sprunk',    label = 'Orang-O-Tang', price = 30, prop = 'prop_orang_can_01' },
                },
                prop_vend_soda_01 = {   -- eCola machine
                    { item = 'kurkakola', label = 'eCola',        price = 30, prop = 'prop_ecola_can' },
                    { item = 'kurkakola', label = 'eCola Light',  price = 30, prop = 'prop_ecola_can' },
                    { item = 'kurkakola', label = 'Junk Energy',  price = 40, prop = 'prop_energy_drink' },
                },
                sf_prop_sf_vend_drink_01a = {   -- drinks machine (Tuners)
                    { item = 'sprunk',    label = 'Sprunk',       price = 30, prop = 'prop_ld_can_01' },
                    { item = 'kurkakola', label = 'eCola',        price = 30, prop = 'prop_ecola_can' },
                    { item = 'sprunk',    label = 'Orang-O-Tang', price = 30, prop = 'prop_orang_can_01' },
                    { item = 'kurkakola', label = 'Junk Energy',  price = 40, prop = 'prop_energy_drink' },
                    { item = 'water_bottle', label = 'Water',     price = 20, prop = 'prop_ld_flow_bottle' },
                },
                prop_vend_water_01 = {
                    { item = 'water_bottle', label = 'Water',     price = 20, prop = 'prop_ld_flow_bottle' },
                },
                prop_vend_coffe_01 = {
                    { item = 'coffee', label = 'Espresso',   price = 35 },
                    { item = 'coffee', label = 'Americano',  price = 35 },
                    { item = 'coffee', label = 'Cappuccino', price = 45 },
                    { item = 'coffee', label = 'Latte',      price = 45 },
                    { item = 'coffee', label = 'Mocha',      price = 50 },
                },
            },
        },
    },
}
