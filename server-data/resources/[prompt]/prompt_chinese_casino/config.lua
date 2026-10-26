Config = {}

Config.debug = false

-- !!! SET TO FALSE BEFORE RELEASE !!!
-- Test/debug commands for placing dancers in-game (/dancerplace, /dancermove, /dancercoords, /dancerremove)
Config.testCommands = false

-- Framework detection: 'auto' | 'esx' | 'qbcore' | 'qbox' | 'standalone'
Config.framework = 'auto'

-- Interaction system: 'auto' | 'ox_target' | 'qb-target' | 'ox_lib'
Config.interactionMode = 'auto'

-- Access control (all enabled checks are AND'd together)
Config.access = {
    job = {
        enabled = false,
        jobs = { 'triad' },
        requireOnDuty = false,
    },
    item = {
        enabled = false,
        itemName = 'triad_keycard',
    },
    custom = {
        enabled = false,
    },
}

-- rcore compatibility
-- When the `rcore_casino` resource is running, swap the vanilla `tables` and
-- `roulette` entity sets for their rcore variants (`rcore_tables`,
-- `rcore_roulette`). Detection runs at startup AND listens for late starts/stops,
-- so rcore can be started before or after this map.
-- The vanilla entity set must still be ENABLED in Config.entitySets.sets below
-- for the swap to happen — disabling `tables` disables both variants.
Config.rcore = {
    enabled = true,                 -- false = never use rcore variants, even if rcore_casino is running
    resource = 'rcore_casino',
    entitySetMap = {
        tables = 'rcore_tables',
        roulette = 'rcore_roulette',
    },
}

-- Entity Sets (VIP rooms — toggleable in-game, persisted across restarts)
Config.entitySets = {
    interiorCoords = vector3(311.8349, 247.7634, 94.79919),
    useAccessControl = true, -- reuse Config.access checks for toggle permission
    targetIcon = 'fa-solid fa-door-open',
    zoneRadius = 1.5,
    sets = {
        {
            name = 'vipgame01',
            label = 'VIP Room 1',
            enabled = true, -- default state (overridden by persisted state)
            toggleCoords = vector3(373.0427, 268.3378, 91.76383),
        },
        {
            name = 'vipgame02',
            label = 'VIP Room 2',
            enabled = true,
            toggleCoords = vector3(369.8606, 260.5183, 91.76382),
        },
        {
            name = 'vipgame03',
            label = 'VIP Room 3',
            enabled = true,
            toggleCoords = vector3(364.6313, 247.4616, 91.76382),
        },
        {
            name = 'slots',
            label = 'Slot Machines',
            enabled = true,
        },
        {
            name = 'tables',
            label = 'Tables',
            enabled = true,
        },
        {
            name = 'roulette',
            label = 'Roulette',
            enabled = true,
        },
    },
}

-- ============================================
-- DANCERS — spawnable pole & private dancers
-- ============================================
Config.dancers = {
    enabled = true,
    useAccessControl = false,       -- reuse Config.access checks
    moneyType = 'cash',             -- 'cash' | 'bank'
    moneySystem = 'auto',           -- 'auto' | 'custom' (custom calls CustomDancerPayment)

    poleDancers = {
        price = 500,                -- 0 = free
        duration = 0,               -- seconds, 0 = unlimited (stays until manually removed)
        model = 's_f_y_stripper_01',
        targetIcon = 'fa-solid fa-person-dress',
        targetLabel = 'Order Dancer',
        rooms = {
            {
                id = 'vipgame01',
                label = 'VIP Room 1',
                -- uses same toggleCoords as entitySets.sets[1]
                coords = vector4(380.0469, 261.9004, 93.0587, 214.548),
                anims = {
                    { dict = 'mini@strip_club@pole_dance@pole_dance1', name = 'pd_dance_01' },
                    { dict = 'mini@strip_club@pole_dance@pole_dance2', name = 'pd_dance_02' },
                    { dict = 'mini@strip_club@pole_dance@pole_dance3', name = 'pd_dance_03' },
                },
            },
            {
                id = 'vipgame02',
                label = 'VIP Room 2',
                coords = vector4(377.0603, 254.1331, 93.0587, 200.807),
                anims = {
                    { dict = 'mini@strip_club@pole_dance@pole_dance1', name = 'pd_dance_01' },
                    { dict = 'mini@strip_club@pole_dance@pole_dance2', name = 'pd_dance_02' },
                    { dict = 'mini@strip_club@pole_dance@pole_dance3', name = 'pd_dance_03' },
                },
            },
            {
                id = 'vipgame03',
                label = 'VIP Room 3',
                coords = vector4(373.2346, 247.1407, 93.2434, 234.340),
                anims = {
                    { dict = 'mini@strip_club@pole_dance@pole_dance2', name = 'pd_dance_02' },
                },
            },
        },
    },

    privateDancers = {
        price = 1000,
        duration = 300,             -- 5 minutes, 0 = unlimited
        model = 's_f_y_stripper_01',
        targetIcon = 'fa-solid fa-martini-glass-citrus',
        targetLabel = 'Order Private Dance',
        zoneRadius = 1.5,
        tables = {
            {
                id = 'private1',
                label = 'Table 1',
                targetCoords = vector3(370.5806, 240.9002, 91.7645),
                coords = vector4(369.5048, 241.3776, 92.7641, 148.000),
                anims = {
                    { dict = 'mini@strip_club@private_dance@part1', name = 'priv_dance_p1' },
                    { dict = 'mini@strip_club@private_dance@part2', name = 'priv_dance_p2' },
                    { dict = 'mini@strip_club@private_dance@part3', name = 'priv_dance_p3' },
                },
            },
            {
                id = 'private2',
                label = 'Table 2',
                targetCoords = vector3(369.4657, 237.9309, 91.7645),
                coords = vector4(368.3899, 238.4083, 92.7641, 148.000),
                anims = {
                    { dict = 'mini@strip_club@private_dance@part1', name = 'priv_dance_p1' },
                    { dict = 'mini@strip_club@private_dance@part2', name = 'priv_dance_p2' },
                    { dict = 'mini@strip_club@private_dance@part3', name = 'priv_dance_p3' },
                },
            },
            {
                id = 'private3',
                label = 'Table 3',
                targetCoords = vector3(368.3612, 234.9893, 91.7645),
                coords = vector4(367.2854, 235.4667, 92.7641, 148.000),
                anims = {
                    { dict = 'mini@strip_club@private_dance@part1', name = 'priv_dance_p1' },
                    { dict = 'mini@strip_club@private_dance@part2', name = 'priv_dance_p2' },
                    { dict = 'mini@strip_club@private_dance@part3', name = 'priv_dance_p3' },
                },
            },
        },
    },
}

-- Elevator teleport points
-- Point A teleports to Point B and vice versa
-- If more than 2 points, player teleports to the next point in the list (wraps around)
Config.elevator = {
    points = {
        {
            coords = vector3(314.458, 310.500, 105.543),
            heading = 160.823,
            label = 'Garage Level',
        },
        {
            coords = vector3(307.672, 305.850, 89.034),
            heading = 337.215,
            label = 'Triad HQ',
        },
    },
    animation = true,
    screenFadeDuration = 500,
    holdBlackDuration = 600,
    targetIcon = 'fa-solid fa-elevator',
    targetLabel = 'Use Elevator',
    zoneSize = vec3(1.5, 1.5, 2.0),
}
