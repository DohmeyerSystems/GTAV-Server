Config = {}

-- ── Language ──────────────────────────────────────────────────────────
-- Available: 'en', 'es', 'fr', 'de', 'pt', 'ru', 'zh', 'ko', 'sv', 'no', 'fi', 'ar'
-- Set to 'custom' to use the Config.Locale table below instead of a preset file.
Config.language = 'en'

-- ── Core ──────────────────────────────────────────────────────────────
Config.debug        = false
Config.serverEvents = true  -- fires events other resources can listen to (see server_events.lua)

-- ── ACE permissions ─────────────────────────────────────────────────
Config.requireAcePerms = true

-- ── Framework & payment ──────────────────────────────────────────────
Config.framework       = 'auto'   -- 'auto' | 'qbcore' | 'qbox' | 'esx' | 'standalone'
Config.moneyType       = 'bank'   -- 'bank' | 'cash'
Config.currencySymbol  = '$'
Config.moneySystem     = 'auto'   -- 'auto' | 'bigdaddy' | 'custom'
Config.okokBankingLogs = 'auto'   -- 'auto' | true | false

Config.money = {
    enabled = true,
    payPerBoxPackaged = 10,
    payPerPalletMoved = 75,
}

Config.jobRestriction = {
    enabled = false,
    jobName = 'logistics',
    requireOnDuty = false,
}

-- ── Job features ─────────────────────────────────────────────────────
Config.enableLogisticsJob   = true
Config.allowPalletBoxPickup = false

Config.economy = {
    mode = 'infinite',
    maxStockPerType = 20,
}

Config.jobTimeoutMinutes = 30       -- auto-cancel any job after this many minutes of inactivity (0 = disabled)

-- ── API ────────────────────────────────────────────────────────────
Config.api = {
    enableAll = true,
    exports = {
        isPlayerWorking = true,
        getActiveDeliveries = true,
        getDoorStates = true,
        getStationStates = true,
        setDoorState = true,
        cancelPlayerJob = true,
        setStockCount = true,
    },
    events = {
        paymentProcessed = true,
        doorStateChanged = true,
        palletStockFull = true,
        playerStartedPacking = true,
        playerStoppedPacking = true,
    },
    clientExports = {
        isWorking = true,
        getDeliveryPhase = true,
    },
}

Config.interactionMode = 'auto'    -- 'auto' | 'ox_lib' | 'ox_target' | 'qb-target'
Config.textUI          = 'default' -- 'default' | 'ox_lib' | 'qb-drawtext' | 'custom'

-- ── Map blip ─────────────────────────────────────────────────────────
Config.blip       = true
Config.blipSprite = 473
Config.blipTitle  = 'Logistics Warehouse'

-- ── Leaderboard ──────────────────────────────────────────────────────
Config.leaderboard = {
    enabled = true,
    topCount = 20,
    oxLib = true,
    dui = true,
    resetDays = false,
    board = {
        coords = vector4(-1092.431, -2103.217, 15.192, -135),
        radius = 1.5,
    },
}

-- ── Vehicle keys ─────────────────────────────────────────────────────
Config.vehicleKeys = {
    enabled = true,
    system = 'auto',
}
Config.customForklifts = {}

-- ── Forklift shift ───────────────────────────────────────────────────
Config.forkliftShift = {
    enabled = true,
    npcModel = 's_m_m_warehouse_01',
    npcCoords = vector4(-1096.149, -2104.999, 14.672, 1.816),
    maxDistance = 300,
    parkingSpots = {
        vector4(-1097.963, -2106.53, 14.125, 82),
        vector4(-1099.393, -2107.972, 14.126, 82),
        vector4(-1100.692, -2109.244, 14.126, 82),
        vector4(-1101.923, -2110.674, 14.123, 82),
        vector4(-1104.114, -2112.853, 14.127, 82),
        vector4(-1106.869, -2115.701, 14.124, 82),
        vector4(-1108.239, -2117.022, 14.125, 82),
    },
    workOutfit = {
        [8] = {
            d = 182,
            t = 0,
        },
    },
    workOutfitFemale = {
        [8] = {
            d = 220,
            t = 0,
        },
    },
    workProps = {
        [0] = {
            d = 145,
            t = 0,
        },
    },
    workPropsFemale = {
        [0] = {
            d = 144,  -- change to correct female hat drawable
            t = 0,
        },
    },
}

-- ── Truck delivery ───────────────────────────────────────────────────
Config.truckDelivery = {
    enabled = true,
    useTrailer         = true,  -- true = trailer mode (flatbed + cab), false = box truck mode
    ownCabOnly         = false, -- trailer mode only: true = no job cab is spawned; the player must bring their OWN truck to hitch the trailer

    boxesPerPallet     = 20,
    maxPalletsPerType  = 6,
    palletsPerTruck    = 3,
    palletLabelMode    = 'floating', -- 'floating' | 'proximity'
    restoreStockOnFail = true,
    stockLossOnDestroyed = true, -- destroyed/timed-out deliveries forfeit the load (prevents crash-to-refund); cancel/disconnect still follow restoreStockOnFail

    truckModel = 'pounder2',

    dropOffset = vector3(0, -9.37, 1.28),

    -- ── ONX Box Trucks (6STR partnership) ────────────────────────────
    -- Auto-detects ONX trucks at startup. Set to false to disable.
    onxBoxTrucks = {
        enabled = 'auto',  -- 'auto' = detect at startup | true = force on | false = force off
        trunkDoorIndex = 5,
        liveryCategory = 48,
        liveryIndex = 9,  -- 9 = BilgeCo livery (mod48 index 9)
        dropOffset = vector3(0.0, -7.8, 1.4),
        -- palletsRequired = how many pallets the player must load for this truck.
        --   The truck will NOT be offered unless that many full pallets are in stock.
        --   Max for small trucks: 3. Max for large trucks: 5. You can lower these.
        -- cargoSlots = which vehicle mod categories get filled (one per pallet loaded).
        --   Do NOT change these unless you know the ONX mod category indices.
        models = {
            { name = 'onx_boxkee',      label = 'Yankee C105 v1',  palletsRequired = 3,  size = 'small',  cargoSlots = { 27, 28, 29 } },
            { name = 'onx_boxkee2',     label = 'Yankee C105 v2',  palletsRequired = 5,  size = 'large',  cargoSlots = { 27, 28, 29, 30, 31 } },
            { name = 'onx_boxkee3',     label = 'Yankee C105 v3',  palletsRequired = 3,  size = 'small',  cargoSlots = { 27, 28, 29 } },
            { name = 'onx_boxkee4',     label = 'Yankee C105 v4',  palletsRequired = 5,  size = 'large',  cargoSlots = { 27, 28, 29, 30, 31 } },
            { name = 'onx_tfboxson',    label = 'Bison 45XD',      palletsRequired = 3,  size = 'small',  cargoSlots = { 27, 28, 29 } },
            { name = 'onx_tfboxstorm',  label = 'Sandstorm D205',  palletsRequired = 3,  size = 'small',  cargoSlots = { 27, 28, 29 } },
            { name = 'onx_boxking',     label = 'Sandking D155',   palletsRequired = 3,  size = 'small',  cargoSlots = { 27, 28, 29 } },
        },
        -- Spawn spots per truck size (garage bays, 7 spots each).
        -- Small and large trucks need different positions to line up with the doors.
        smallTruckSpots = {
            vector4(-1073.667, -2076.008, 13.308, 313.067),
            vector4(-1078.800, -2069.992, 13.309, 314.707),
            vector4(-1084.439, -2065.136, 13.310, 312.957),
            vector4(-1089.825, -2059.806, 13.308, 314.091),
            vector4(-1095.159, -2054.537, 13.310, 314.802),
            vector4(-1100.493, -2049.268, 13.310, 314.8),
            vector4(-1105.827, -2043.999, 13.310, 314.8),
        },
        largeTruckSpots = {
            vector4(-1071.867, -2073.366, 13.298, 315.816),
            vector4(-1076.915, -2068.491, 13.301, 314.360),
            vector4(-1082.435, -2063.081, 13.311, 315.333),
            vector4(-1087.719, -2057.938, 13.311, 315.0),
            vector4(-1093.003, -2052.795, 13.311, 315.0),
            vector4(-1098.287, -2047.652, 13.311, 315.0),
            vector4(-1103.571, -2042.509, 13.311, 315.0),
        },
    },

    truckPalletSlots = {
        vector3(0, -2.35, 0.35),
        vector3(0.1, -4.46, 0.35),
        vector3(0.1, -7, 0.35),
    },

    truckSpawnSpots = {
        vector4(-1072.049, -2074.147, 13.397, 315),
        vector4(-1077.584, -2068.596, 13.397, 315),
        vector4(-1082.856, -2063.333, 13.392, 315),
        vector4(-1088.106, -2058.069, 13.39, 315),
        vector4(-1093.355, -2052.805, 13.389, 315),
        vector4(-1098.716, -2046.979, 13.389, 315.064),
        vector4(-1104.086, -2042.077, 13.393, 315),
    },

    -- Deck-level trailer spawns. The trailer spawns frozen and already settled — the old
    -- under-map coords (z≈4.3, physics-ejected onto the dock) are auto-raised at runtime
    -- for legacy configs, but update yours to these values.
    trailerSpawnSpots = {
        vector4(-1071.306, -2073.296, 15.54, 315.0),
        vector4(-1076.6612, -2067.9412, 15.54, 315.0),
        vector4(-1082.0212, -2062.5812, 15.54, 315.0),
        vector4(-1087.3712, -2057.2312, 15.54, 315.0),
        vector4(-1092.7312, -2051.8712, 15.54, 315.0),
        vector4(-1098.0812, -2046.5112, 15.54, 315.0),
        vector4(-1103.4412, -2041.1612, 15.54, 315.0),
    },

    truckParkSpots = {
        vector4(-1132.134, -2226.988, 13.301, 150.487),
        vector4(-1142.795, -2221.683, 13.302, 149.473),
        vector4(-1188.958, -2193.782, 13.299, 150.227),
    },

    loadingForkliftSpots = {
        vector4(-1130.544, -2139.062, 12.714, 45),
        vector4(-1131.644, -2140.284, 12.714, 45),
        vector4(-1132.542, -2141.418, 12.714, 45),
        vector4(-1133.47, -2142.463, 12.717, 45),
    },

    npcModel  = 's_m_m_warehouse_01',
    npcCoords = vector4(-1155.8, -2117.558, 13.262, 169.65),

    requireLicense      = false,
    licenseType         = 'drive',
    maxLoadingDistance  = 300,

    palletColumns = {
        impotent_rage_package = {
            vector4(-1142.538, -2112.963, 12.302, 45),
            vector4(-1143.884, -2114.301, 12.302, 45),
            vector4(-1145.23, -2115.639, 12.302, 45),
            vector4(-1146.576, -2116.977, 12.302, 45),
            vector4(-1147.922, -2118.315, 12.302, 45),
            vector4(-1149.268, -2119.653, 12.302, 45),
            vector4(-1150.614, -2120.991, 12.302, 45),
        },
        phone_package = {
            vector4(-1143.798, -2111.65, 12.302, 45),
            vector4(-1145.144, -2112.988, 12.302, 45),
            vector4(-1146.49, -2114.326, 12.302, 45),
            vector4(-1147.836, -2115.664, 12.302, 45),
            vector4(-1149.182, -2117.002, 12.302, 45),
            vector4(-1150.528, -2118.34, 12.302, 45),
            vector4(-1151.874, -2119.678, 12.302, 45),
        },
        beer_package = {
            vector4(-1145.058, -2110.337, 12.302, 45),
            vector4(-1146.404, -2111.675, 12.302, 45),
            vector4(-1147.75, -2113.013, 12.302, 45),
            vector4(-1149.096, -2114.351, 12.302, 45),
            vector4(-1150.442, -2115.689, 12.302, 45),
            vector4(-1151.788, -2117.027, 12.302, 45),
            vector4(-1153.134, -2118.365, 12.302, 45),
        },
    },

    destinations = {
        impotent_rage_package = {
            { coords = vector3(289.669, -998.869, 29.281), label = 'Dark Alley Drop', payment = 1700 },
            { coords = vector3(-1273.053, -1363.684, 4.358), label = 'Warehouse', payment = 1400 },
            { coords = vector3(845.682, -1154.832, 25.31), label = 'Warehouse', payment = 1400 },
            { coords = vector3(1978.426, 3037.496, 47.124), label = 'Yellow Jack Bar', payment = 3500 },
            { coords = vector3(41.259, 6450.312, 31.484), label = 'Paleto Bay', payment = 4500 },
            { coords = vector3(64.126, 121.173, 79.2), label = 'GoPostal', payment = 900 },
            -- Sandy map destinations (only active when the map resource is running)
            { coords = vector3(1448.28, 3537.38, 36.91), label = 'Sandy Apartments', payment = 2500, requiredResource = 'prompt_sandy_apts' },
        },
        beer_package = {
            { coords = vector3(1137.423, -973.995, 46.674), label = 'Liquor Store', payment = 1000 },
            { coords = vector3(-1227.055, -893.168, 12.401), label = 'Liquor Shop', payment = 800 },
            { coords = vector3(-559.989, 301.941, 83.238), label = 'Tequi-La-La', payment = 1200 },
            { coords = vector3(-39.078, -1744.907, 29.26), label = '24/7 Store', payment = 650 },
            { coords = vector3(31.907, -1306.355, 29.42), label = '24/7 Store', payment = 750 },
            { coords = vector3(1967.182, 3735.623, 32.331), label = 'Sandy Shores 24/7', payment = 2400 },
            { coords = vector3(1978.426, 3037.496, 47.124), label = 'Yellow Jack Bar', payment = 2200 },
            { coords = vector3(2656.528, 3274.65, 55.309), label = 'Gas Station', payment = 2400 },
            { coords = vector3(1712.505, 4940.687, 42.183), label = 'Grapeseed Gas Station', payment = 3000 },
            { coords = vector3(-393.02, 6059.559, 31.567), label = 'Paleto Bay Liquor', payment = 3800 },
            { coords = vector3(64.126, 121.173, 79.2), label = 'GoPostal', payment = 900 },
            -- Sandy map destinations (only active when the map resource is running)
            { coords = vector3(1970.77, 3847.07, 33.69), label = 'Sandy Market', payment = 2600, requiredResource = 'prompt_sandy_market' },
            { coords = vector3(1533.24, 3767.51, 35.42), label = 'Sandy Boathouse', payment = 2800, requiredResource = 'cfx_chuz_sandy_shores_boat_house' },
        },
        phone_package = {
            { coords = vector3(1124.529, -463.306, 66.557), label = 'Electronics Store', payment = 1000 },
            { coords = vector3(-679.222, -891.77, 24.566), label = 'Digital Den', payment = 700 },
            { coords = vector3(-1099.506, -261.843, 37.726), label = 'LifeInvader', payment = 800 },
            { coords = vector3(339.955, -1084.817, 29.499), label = 'Electronic Supply', payment = 700 },
            { coords = vector3(2.232, 6501.374, 31.523), label = 'Bay Hardware Store', payment = 3500 },
            { coords = vector3(64.126, 121.173, 79.2), label = 'GoPostal', payment = 900 },
            -- Sandy map destinations (only active when the map resource is running)
            { coords = vector3(1967.92, 3850.99, 33.68), label = 'Sandy Market', payment = 2600, requiredResource = 'prompt_sandy_market' },
        },
    },

    -- ── Trailer mode ────────────────────────────────────────────────
    trailerGarageDoors = {
        {
            coords = vector3(-1078.049, -2080.03, 13.75),
            model = 'prompt_dlclogistic_int2_prop_gdoor1',
        },
        {
            coords = vector3(-1083.405, -2074.674, 13.74),
            model = 'prompt_dlclogistic_int2_prop_gdoor1',
        },
        {
            coords = vector3(-1088.761, -2069.318, 13.76),
            model = 'prompt_dlclogistic_int2_prop_gdoor1',
        },
        {
            coords = vector3(-1094.117, -2063.961, 13.76),
            model = 'prompt_dlclogistic_int2_prop_gdoor1',
        },
        {
            coords = vector3(-1099.473, -2058.605, 13.786),
            model = 'prompt_dlclogistic_int2_prop_gdoor1',
        },
        {
            coords = vector3(-1104.829, -2053.249, 13.774),
            model = 'prompt_dlclogistic_int2_prop_gdoor1',
        },
        {
            coords = vector3(-1110.185, -2047.893, 13.762),
            model = 'prompt_dlclogistic_int2_prop_gdoor1',
        },
    },

    garageDoorButtons = {
        vector3(-1076.652, -2081.703, 15.778),
        vector3(-1082.035, -2076.32, 15.778),
        vector3(-1087.33, -2071.025, 15.778),
        vector3(-1092.761, -2065.593, 15.778),
        vector3(-1098.09, -2060.264, 15.778),
        vector3(-1103.442, -2054.912, 15.778),
        vector3(-1108.794, -2049.559, 15.778),
    },

    flatbedModel       = {
        'trailers3',
    },
    cabModel      = 'hauler',
    cabSpawnSpots = {
        vector4(-1188.264, -2192.116, 13.279, 329.513),
        vector4(-1194.092, -2190.568, 13.284, 329.759),
        vector4(-1198.524, -2186.177, 13.282, 330.242),
        vector4(-1203.282, -2182.354, 13.284, 329.939),
    },
    trailerLivery      = false, -- Apply random livery to trailer on spawn. Disable if custom trailers glitch/drag.
    trailerDoors       = true,
    trailerDoorIndices = {
        4,
        5,
    },
    trailerPalletSlots = {
        vector3(-0.007, 3.586, -1.617),
        vector3(-0.096, 0.109, -1.582),
        vector3(0.122, -3.531, -1.541),
    },

    workOutfit = {
        [8] = {
            d = 182,
            t = 0,
        },
    },
    workOutfitFemale = {
        [8] = {
            d = 220,
            t = 0,
        },
    },
    workProps = {
        [0] = {
            d = 145,
            t = 0,
        },
    },
}

-- ── Elevator ─────────────────────────────────────────────────────────
Config.elevator = {
    enabled = true,
    interaction = 'auto',
    platformInteraction = 'ox_lib',
    interiorCoords = vector3(-1052.77063, -2148.76245, 19.8103352),
    model = 'prompt_corp_elevator',
    doorModel = 'v_ilev_fib_doore_r',
    entitySet = 'elev',
    moveSpeed = 0.1,
    floorWaitTime = 3000,
    timePerFloor = 8000,
    bezierCurve = 'easeInOut',
    floorHeights = {
        13.002,
        18.982,
        25.248,
    },
    messages = {
        elevatorMoving = 'Elevator is moving',
        selectFloor = 'Select Floor',
        elevatorTitle = 'Elevator Control',
        callElevator = 'Call Elevator',
        floors = {
            firstFloor = 'Floor',
            secondFloor = 'Floor',
            thirdFloor = 'Floor',
        },
    },
    floorDoors = {
        {
            {
                coords = vector4(-1032.351, -2173.1, 11.744, -135.049),
                coords2 = vector4(-1031.296, -2172.045, 11.744, 45.025),
            },
            {
                coords = vector4(-1032.351, -2173.1, 17.724, -135.049),
                coords2 = vector4(-1031.296, -2172.045, 17.724, 45.025),
            },
            {
                coords = vector4(-1032.358, -2173.099, 23.989, -135.049),
                coords2 = vector4(-1031.296, -2172.042, 23.989, 45.025),
            },
        },
        {
            {
                coords = vector4(-1029.667, -2170.416, 11.748, -135.049),
                coords2 = vector4(-1028.606, -2169.355, 11.748, 45.025),
            },
            {
                coords = vector4(-1029.667, -2170.416, 17.728, -135.049),
                coords2 = vector4(-1028.606, -2169.355, 17.728, 45.025),
            },
            {
                coords = vector4(-1029.667, -2170.416, 23.994, -135.049),
                coords2 = vector4(-1028.606, -2169.355, 23.994, 45.025),
            },
        },
        {
            {
                coords = vector4(-1031.494, -2166.475, 11.75, 45),
                coords2 = vector4(-1032.553, -2167.532, 11.746, -135),
            },
            {
                coords = vector4(-1031.494, -2166.475, 17.73, 45),
                coords2 = vector4(-1032.553, -2167.532, 17.726, -135),
            },
            {
                coords = vector4(-1031.494, -2166.475, 23.996, 45),
                coords2 = vector4(-1032.553, -2167.532, 23.992, -135),
            },
        },
        {
            {
                coords = vector4(-1034.142, -2169.195, 11.748, 45),
                coords2 = vector4(-1035.203, -2170.256, 11.748, -135),
            },
            {
                coords = vector4(-1034.142, -2169.195, 17.728, 45),
                coords2 = vector4(-1035.203, -2170.256, 17.728, -135),
            },
            {
                coords = vector4(-1034.142, -2169.195, 23.994, 45),
                coords2 = vector4(-1035.203, -2170.256, 23.994, -135),
            },
        },
    },
    elevators = {
        {
            id = 1,
            name = 'Elevator 1',
            baseCoords = vector3(-1032.789, -2171.614, 13.002),
            heading = 45.0,
            spawnZone = {
                coords = vector3(-1032.789, -2171.614, 19),
                radius = 50,
            },
            callZone = {
                coords = vec3(-1032.789, -2173.5, 19),
                size = vec3(3, 2, 25),
                rotation = 45.0,
            },
            insideZone = {
                coords = vec3(-1032.789, -2171.614, 19),
                size = vec3(2.5, 2.5, 25),
                rotation = 45.0,
            },
        },
        {
            id = 2,
            name = 'Elevator 2',
            baseCoords = vector3(-1030.101, -2168.925, 13.002),
            heading = 45.0,
            spawnZone = {
                coords = vector3(-1030.101, -2168.925, 19),
                radius = 50,
            },
            callZone = {
                coords = vec3(-1030.101, -2170.8, 19),
                size = vec3(3, 2, 25),
                rotation = 45.0,
            },
            insideZone = {
                coords = vec3(-1030.101, -2168.925, 19),
                size = vec3(2.5, 2.5, 25),
                rotation = 45.0,
            },
        },
        {
            id = 3,
            name = 'Elevator 3',
            baseCoords = vector3(-1031.023, -2168.006, 13.002),
            heading = -135.0,
            spawnZone = {
                coords = vector3(-1031.023, -2168.006, 19),
                radius = 50,
            },
            callZone = {
                coords = vec3(-1031.023, -2166.1, 19),
                size = vec3(3, 2, 25),
                rotation = -135.0,
            },
            insideZone = {
                coords = vec3(-1031.023, -2168.006, 19),
                size = vec3(2.5, 2.5, 25),
                rotation = -135.0,
            },
        },
        {
            id = 4,
            name = 'Elevator 4',
            baseCoords = vector3(-1033.71, -2170.693, 13.002),
            heading = -135.0,
            spawnZone = {
                coords = vector3(-1033.71, -2170.693, 19),
                radius = 50,
            },
            callZone = {
                coords = vec3(-1033.71, -2168.8, 19),
                size = vec3(3, 2, 25),
                rotation = -135.0,
            },
            insideZone = {
                coords = vec3(-1033.71, -2170.693, 19),
                size = vec3(2.5, 2.5, 25),
                rotation = -135.0,
            },
        },
    },
}

-- ── Locale ───────────────────────────────────────────────────────────
Config.Locale = {
    paymentReceived = 'Payment Received',
    boxPackaged = 'Box packaged',
    palletDelivered = 'Pallet delivered',
    stationQueueFull = 'Station queue full.',
    warehouseStockFull = 'Warehouse stock is full.',
    boxPacked = 'Box packed!',
    noForklifts = 'No available forklifts right now.',
    shiftStarted = 'Shift started. Get in your forklift!',
    shiftEnded = 'Shift ended.',
    palletPickedUp = 'Pallet picked up.',
    palletDeliveredNotify = 'Pallet delivered!',
    forkliftParkingSpots = 'Forklift parking: %d / %d spots free',
    logistics = 'Logistics',
    startPackingAt = 'Press [%s] to start packing at %s.',
    movePlatformDown = 'Press [%s] to move platform down.',
    movePlatformUp = 'Press [%s] to move platform up.',
    getInForklift = 'Get into the forklift to begin the job.',
    pickupLocationAisle = 'Proceed to the highlighted pickup location in Aisle %s.',
    pickupLocation = 'Proceed to the highlighted pickup location.',
    dropLocationAisle = 'Proceed to the highlighted drop location in Aisle %s.',
    dropLocation = 'Proceed to the highlighted drop location.',
    endForkliftJob = 'Press [%s] to end forklift job.',
    startJobLoadDeliveries = 'Press [%s] to start forklift job: Load deliveries.',
    startJobStockStorage = 'Press [%s] to start forklift job: Stock storage.',
    startShiftPrompt = 'Press [%s] to start shift.',
    endShiftPrompt = 'Press [%s] to end shift.',
    impotentRageBoxCount = 'Impotent Rage Box Count: %d',
    pickupImpotentRage = 'Press [~g~%s~w~] to pickup Impotent Rage box.',
    beerBoxCount = 'Beer Box Count: %d',
    pickupBeer = 'Press [~g~%s~w~] to pickup Pisswasser box.',
    phoneBoxCount = 'Phone Box Count: %d',
    pickupPhone = 'Press [~g~%s~w~] to pickup Phone box.',
    dropBox = 'Press [~r~%s~w~] to drop box.',
    startPacking = 'Start Packing',
    movePlatform = 'Move Platform',
    startShift = 'Start Shift',
    endShift = 'End Shift',
    forkliftJob = 'Forklift Job',
    loadDeliveries = 'Load Deliveries',
    loadDeliveriesDesc = 'Move pallets from storage to delivery area',
    stockStorage = 'Stock Storage',
    stockStorageDesc = 'Move pallets to storage aisles',
    pickupBlip = 'Pickup Location',
    deliveryBlip = 'Delivery Location',
    goToFloor = 'Go to floor %d',
    truckDeliveryNoLicense = 'You need a truck license to make deliveries.',
    truckDeliveryAlreadyActive = 'Finish your current delivery first.',
    truckDeliveryNotEnough = 'Not enough pallets. Need %d full pallets.',
    truckDeliveryNoPallets = 'No pallets available. Pack boxes at the packing station first.',
    truckDeliveryNeedMore = 'Not enough pallets: %d/%d. Pack more boxes.',
    truckDeliveryReady = '%d pallets ready (need %d)',
    truckDeliveryWaitingPallets = 'Waiting for pallets — use the packing station to fill pallets.',
    truckDeliverySelectProduct = 'Select Delivery',
    truckDeliveryStart = 'Start Delivery',
    truckDeliveryLoading = 'Load pallets into the truck using the forklift.',
    truckDeliveryFull = 'Truck loaded! Get in to deliver.',
    truckDeliveryDriving = 'Deliver to %s.',
    truckDeliveryReturn = 'Return the truck to the warehouse.',
    truckDeliveryComplete = 'Delivery complete! Payment: %s%d',
    truckDeliveryFailed = 'Delivery failed.',
    truckDeliveryJobStarted = 'Delivery job started — head to the loading area.',
    truckDeliveryNoSpots = 'All truck spots are in use. Try again later.',
    truckDeliveryParking = 'Parking...',
    truckDeliveryParkingCab = 'Parking cab...',
    truckDeliveryUnloading = 'Unloading...',
    truckDeliveryCompletePayment = 'Delivery complete! Payment incoming.',
    truckDeliveryDetaching = 'Stay in the zone — trailer detaching in 10 seconds.',
    truckDeliveryDetachingCountdown = 'Detaching trailer... %ds',
    truckDeliveryDropOff = 'Drop-off in progress',
    truckDeliveryTrailerDetached = 'Trailer detached',
    truckDeliveryTrailerReattached = 'Trailer re-attached automatically.',
    truckDeliveryOwnVehicle = 'Using your own vehicle — job cab removed.',
    truckDeliveryTimedOut = 'Delivery timed out — job cancelled.',
    truckDeliveryCannotCloseDoor = 'Cannot close — delivery in progress at this bay.',
    truckDeliveryCancelTitle = 'Active Delivery',
    truckDeliveryCancelOption = 'Cancel Delivery',
    truckDeliveryCancelDesc = 'Abandon the current delivery. Stock will be restored.',
    openGarageDoor = 'Open garage door',
    closeGarageDoor = 'Close garage door',
    packingSessionTimedOut = 'Packing session timed out.',
    forkliftShiftTimedOut = 'Forklift shift timed out — ending shift.',
    leaderboardBoxesPacked = 'Boxes Packed',
    leaderboardPalletsMoved = 'Pallets Moved',
    leaderboardTrucksDelivered = 'Trucks Delivered',
    viewLeaderboard = 'View Leaderboard',
    stopPackingPrompt = 'Press X to stop packing.',
    palletsFull = 'All pallets full. Deliver or store upstairs.',
    packSelectProduct = 'Select Product to Pack',
    palletLabel = '%s %d/%d',
    palletLabelFull = '%s %d/%d [FULL]',

    -- Product names (used in packing menu, delivery menu, pallet labels)
    productName_impotentRage = 'Impotent Rage',
    productName_beer = 'Pisswasser',
    productName_phones = 'Phones',
    stockFormat = 'Stock: %d / %d',

    -- Truck delivery prompts
    truckDeliveryCancelHint = '~r~Type /logisticscancel to cancel or talk to the NPC.',
    truckDeliveryGetInForklift = 'Get in the forklift.',
    truckDeliveryPickupPallet = 'Pick up a pallet from the staging area.',
    truckDeliveryDeliverToSlot = 'Deliver to slot %d/%d inside the trailer.',
    truckDeliveryDeliverToDrop = 'Deliver the pallet to the truck drop zone.',
    truckDeliveryReturnCab = 'Return the cab to the warehouse.',
    truckDeliveryExitCab = 'Exit the cab to complete the delivery.',
    truckDeliveryReturnTruck = 'Return the truck to the warehouse.',
    truckDeliveryHitchTrailer = 'Hitch the trailer to the cab or use your own truck.',
    truckDeliveryDriveToTrailer = 'Drive to the trailer and hitch it.',
    truckDeliveryInteractHint = 'Press [%s] to talk to delivery coordinator.',
    truckDeliveryBlipCab = 'Delivery Cab',

    -- Step/marker labels
    stepForklift = 'Forklift',
    stepPalletPickup = 'Pallet Pickup',
    stepDelivery = 'Delivery',
    stepTrailer = 'Trailer',
    stepWarehouse = 'Warehouse',
    stepTruck = 'Truck',

    -- Forklift aisle labels
    forkliftDropAisle = 'Drop\nAisle %s',
    forkliftPickupAisle = 'Pickup\nAisle %s',

    -- Leaderboard (DUI board + menu)
    leaderboardTitle = 'Warehouse BEST Workers',
    leaderboardLoading = 'Loading data...',
    leaderboardYou = 'YOU',
    leaderboardDeliveries = 'Deliveries',
    leaderboardNoEntries = 'No entries yet',
    leaderboardMenuTitle = 'Logistics Leaderboards',
    leaderboardNoEntriesYou = '(You have no entries yet)',
    leaderboardConsoleHeader = 'PROMPT LOGISTICS - TOP %d',
    leaderboardYouMarker = '(You)',
    leaderboardPlayersRanked = '%d players ranked',

    -- Transaction logging (okokBanking)
    transactionSenderName = 'Prompt Logistics Corp',
    transactionReason = 'Logistics Payment',

    -- Job restriction
    jobRestrictionBlocked = 'You need the "%s" job to work here.',
    jobRestrictionOffDuty = 'You must be on duty to work here.',
}

-- ── Language loader ──────────────────────────────────────────────────
-- If Config.language is set to a language code, load the preset file
-- from localization/<code>.lua and use it as Config.Locale.
-- If 'custom' or nil, the Config.Locale table above is used as-is.
do
    local lang = Config.language
    if lang and lang ~= 'custom' then
        local raw = LoadResourceFile(GetCurrentResourceName(), 'localization/' .. lang .. '.lua')
        if raw then
            local fn, err = load(raw, '@localization/' .. lang .. '.lua')
            if fn then
                local ok, preset = pcall(fn)
                if ok and type(preset) == 'table' then
                    Config.Locale = preset
                else
                    print('[Logistics] WARNING: localization/' .. lang .. '.lua returned invalid data — using Config.Locale fallback')
                end
            else
                print('[Logistics] WARNING: localization/' .. lang .. '.lua syntax error: ' .. tostring(err))
            end
        else
            if lang ~= 'en' then
                print('[Logistics] WARNING: localization/' .. lang .. '.lua not found — using Config.Locale fallback')
            end
        end
    end
end
