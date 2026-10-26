-- ════════════════════════════════════════════════════════════════════════════
--  ELEVATOR — multi-floor MRPD lift   (OPEN config)
--  Floor display NAMES are localized — localization/<lang>.lua -> elevator_floor_*.
-- ════════════════════════════════════════════════════════════════════════════

Config.Elevator = {
    InteriorCoords = vector4(444.40, -968.71, 28.11, 0.0),   -- used to find the MLO interior

    ElevatorModel = 'prompt_mrpd_prop_elevatorcabin',
    DoorModel     = 'prompt_mrpd_prop_liftdoor',
    EntitySet     = 'lifts',          -- baked entity set, hidden while the dynamic lift runs

    MsPerUnit   = 1400,               -- travel speed (ms per vertical unit)
    BezierCurve = 'linear',           -- 'linear' | 'easeIn' | 'easeOut' | (anything else = ease both)

    -- Interaction: by default the elevator uses your target system (ox_target/qb-target)
    -- when present, with an ox_lib menu fallback. ForceMenu = true always uses the ox_lib
    -- menu (ignores the target system); AutoOpenMenu then opens the floor menu the moment
    -- you step into the cabin ([E] reopens it if you close it).
    ForceMenu    = false,
    AutoOpenMenu = true,

    StateBagPrefix = 'mrpd_elevator_',

    -- Cabin Z per floor (building-wide index; floor NAMES come from elevator_floor_<n>).
    -- Each elevator lists the floors it serves in Elevators[n].floors.
    FloorHeights = {
        [1] = 22.360273361206,   -- Garage
        [2] = 28.114360809326,   -- Lobby
        [3] = 38.588199615479,   -- Bureau
        [4] = 43.685073852539,   -- Rooftop
        [5] = 32.587933,         -- elevator 2 upper floor
    },

    -- Cabin-local (rotated by the elevator's heading at runtime).
    CabinDoorOffsets = {
        { x = 1.317,  y = -1.568, z = 0.0, heading = 180.0 },
        { x = -1.317, y = -1.568, z = 0.0, heading = 0.0 },
    },

    -- DUI render target (in-cabin floor display)
    DUI = {
        url     = 'modules/elevator/html/elevator_display.html',
        width   = 256,
        height  = 128,
        txdName = 'prompt_mrpd_elev_txd',
        texName = 'prompt_mrpd_elev_tex',
        origTxd = 'prompt_mrpd_hallway_txd',
        origTex = 'script_rt_pd_elevator',
    },

    CabinButtonRadius = 0.045,         -- ox_target sphere radius for the in-cabin floor buttons (bigger = easier to click)

    -- Cabin-local button positions, bottom to top. Button N = the Nth entry of that elevator's
    -- `floors` list (elevator 2 serves two floors, so only buttons 1 and 2 get a target).
    CabinButtonOffsets = {
        [1] = { x = 1.637513, y = 0.000835, z = 1.456308 },
        [2] = { x = 1.637513, y = 0.000835, z = 1.527532 },
        [3] = { x = 1.637513, y = 0.000835, z = 1.597874 },
        [4] = { x = 1.637513, y = 0.000835, z = 1.671258 },
    },

    FloorDoors = {
        [1] = {
            [1] = { coords = vector4(445.73361206055, -970.42095947266, 22.368560791016, 180.0), coords2 = vector4(443.07290649414, -970.42095947266, 22.368560791016, 0.0) },
            [2] = { coords = vector4(445.73361206055, -970.42095947266, 28.122596740723, 180.0), coords2 = vector4(443.07287597656, -970.42095947266, 28.122596740723, 0.0) },
            [3] = { coords = vector4(445.73361206055, -970.42095947266, 38.596435546875, 180.0), coords2 = vector4(443.07290649414, -970.42095947266, 38.596435546875, 0.0) },
            [4] = { coords = vector4(445.73559570312, -970.42095947266, 43.689838409424, 180.0), coords2 = vector4(443.07092285156, -970.42095947266, 43.689838409424, 0.0) },
        },
        [2] = {
            [2] = { coords = vector4(430.438278, -1008.320332, 28.114362, 180.0), coords2 = vector4(427.777560, -1008.320332, 28.114362, 0.0) },
            [5] = { coords = vector4(430.438278, -1008.320334, 32.587935, 180.0), coords2 = vector4(427.777560, -1008.320332, 32.587935, 0.0) },
        },
    },

    Elevators = {
        {
            id = 1,
            name = 'MRPD Elevator',
            baseCoords = vector3(444.40325927734, -968.71398925781, 22.360273361206),
            heading = 0.0,
            floors = { 1, 2, 3, 4 },            -- FloorHeights keys served, in cabin-button order (omit = all)
            motion = 'velocity',                -- physics-carried ride, riders move smoothly (omit = per-frame teleport)
            -- Random breakdown (needs motion = 'velocity'). A ride requested from INSIDE the cabin can
            -- seize between floors: red emergency light + ERROR on the screens, a sudden slip, then it
            -- crawls down to the nearest floor below and opens there. Remove the block to disable.
            -- Test: /mrpd_elevator_break 1  (console, ACE command.mrpd_elevator_break, or anyone with showcase on)
            breakdown = {
                chance         = 0.05,             -- per cabin ride
                stuckMs        = { 12000, 20000 }, -- time stuck, random in range
                slipMeters     = 1.5,              -- the drop (never below the lowest floor)
                slipMs         = 500,
                crawlMsPerUnit = 4000,             -- emergency lowering speed (~0.25 m/s)
                -- Stock GTA sounds, played from the cabin. name + soundset (+ script audio bank when
                -- the sound needs one). Set an entry to false to mute it. Single-player-only soundsets
                -- (e.g. Prologue_Sounds) are silent in FiveM — use multiplayer/DLC sets.
                -- Alternatives: alarm  { name = 'Alarm_Loop', set = 'DLC_H4_Island_Alarms_Sounds' }
                --                      { name = 'Alarm_Loop_Low', set = 'Avi1_Taxis_Sounds' }
                --               impact { name = 'Container_Land', set = 'CONTAINER_LIFTER_SOUNDS', bank = 'CONTAINER_LIFTER' }
                --               restore { name = 'Backup_Generator_Start', set = 'Facility_Raid_Sounds', bank = 'DLC_MP2023_1/DLC_MP2023_1_FM' }
                sounds = {
                    seize  = { name = 'CABLE_SNAPS',        set = 'CONSTRUCTION_ACCIDENT_1_SOUNDS', bank = 'CONSTRUCTION_ACCIDENT_1' },
                    alarm  = { name = 'Warning_Alarm_Loop', set = 'DLC_H4_Submarine_Crush_Depth_Sounds' },   -- repeats until the lowering starts
                    slip   = { name = 'WEAKEN',             set = 'CONSTRUCTION_ACCIDENT_1_SOUNDS', bank = 'CONSTRUCTION_ACCIDENT_1' },
                    impact = { name = 'PIPES_LAND',         set = 'CONSTRUCTION_ACCIDENT_1_SOUNDS', bank = 'CONSTRUCTION_ACCIDENT_1' },  -- the slip's hard stop
                    restore = { name = 'PowerUp',           set = 'DLC_H4_scripted_island_power_sounds', bank = 'DLC_HEI4/DLCHEI4_GENERIC_01' },  -- power back, lowering starts
                },
            },
            spawnZone  = { coords = vector3(444.40325927734, -968.71398925781, 33.0), radius = 60.0 },
            callZone   = { coords = vec3(444.32, -971.68, 33.0), size = vec3(4.0, 4.0, 30.0), rotation = 354.5 },
            insideZone = { coords = vec3(444.40, -968.71, 33.0), size = vec3(2.8, 2.8, 30.0), rotation = 0.0 },
        },
        {
            id = 2,
            name = 'MRPD Elevator 2',
            baseCoords = vector3(429.107918, -1009.978653, 28.114360809326),
            heading = 180.0,
            floors = { 2, 5 },                  -- Lobby <-> upper floor (cabin buttons 1 / 2)
            callButtons = { [2] = 2, [5] = 3 }, -- call button model per floor: prompt_mrpd_elev_button_<n> (omit = cabin button number)
            floorLabels = { [2] = 'elevator2_floor_1', [5] = 'elevator2_floor_2' },   -- its panel says 1 / 2 (localization keys)
            msPerUnit = 2000,                   -- slower than MsPerUnit: its one 4.5 m trip takes ~9 s (omit = MsPerUnit)
            motion = 'velocity',                -- physics-carried ride, riders move smoothly (omit = per-frame teleport)
            spawnZone  = { coords = vector3(429.107918, -1009.978653, 30.35), radius = 60.0 },
            callZone   = { coords = vec3(429.19, -1007.01, 30.35), size = vec3(4.0, 4.0, 12.0), rotation = 0.0 },
            insideZone = { coords = vec3(429.11, -1009.98, 30.35), size = vec3(2.8, 2.8, 12.0), rotation = 0.0 },
        },
    },
}
