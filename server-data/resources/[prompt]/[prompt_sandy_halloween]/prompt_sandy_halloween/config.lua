Config = Config or {}

-- dev: /hsound <name> [distance] plays any Halloween sound in 3D. Set false for release.
Config.TestCommands = false

-- Construction variants report the same map id as the full map, so ownership alone can't tell them apart.
-- Each one streams models nobody else has; once one of these models EXISTS in the game, that variant is
-- installed and its Halloween IPL is removed. Nothing is ever held back waiting: decorations load as before
-- and are only taken away on proof, so a slow stream can never hide them on a server with the full map.
Config.ConstructionVariants = {
    { ipl = 'sandy_halloween_downtown', markers = { 'prompt_sandy_l_fncdoor_gate', 'sm_cs4_sandydt_decal' } },           -- prompt_sandy_downtown_construction
    { ipl = 'sandy_halloween_corner',   markers = { 'i45pt_sandy_bowling_cons', 'prompt_wst_i45pt_pub_construction' } }, -- prompt_sandy_corner_construction
}

-- 3:11 knocks: every player inside these zones hears three slow knocks at this in-game time
Config.Knocks = {
    Enabled = true,
    Hour = 3,
    Minute = 11,
    Zones = { 'SANDY' },     -- GetNameOfZone names
    SearchRadius = 6.0,      -- metres to look for a wall/door around the player
    Debug = false,
}

-- Loch Ness: every MinMinutes-MaxMinutes (real time) the server picks a roar; everyone who owns the
-- beaches map hears the same roar at night, from the monster in the lake, loud across the whole town
Config.Lochness = {
    Enabled = true,
    MinMinutes = 15,
    MaxMinutes = 30,
    NightFrom = 21,          -- in-game hours, window wraps midnight
    NightTo = 5,
    Position = { x = 1263.810, y = 4114.221, z = 37.531 },   -- where the roar comes from (the visible monster)
    IdleMinSeconds = 60,     -- growls/breaths from the monster at night, heard only near the lake
    IdleMaxSeconds = 180,    -- (skipped while the scare director is in its quiet after a scare)
    IdleHearRange = 400.0,   -- metres from the monster; farther players don't play them
}

-- Prop sounds: rope creaks at hanging corpses, chains at cages, bubbling barrels, house fire, ghost wails.
-- A spot only runs while a player is within Range (and only if its map is owned). Loops play
-- continuously; one-shot props play as groups: a short burst when you arrive, then a steady rhythm.
Config.PropSounds = {
    Enabled = true,
    Range = 40.0,            -- metres; stops again past Range + 10
    ClusterRadius = 15.0,    -- props this close together sound as one group (church corpses + cage + ghosts)
    BurstMin = 2,            -- on approach a group plays 2-3 sounds within ~10 s ...
    BurstMax = 3,
    AmbientGap = { 15, 25 }, -- ... then one sound every 15-25 s while you stay
    ReburstAfter = 120,      -- seconds away before the approach burst plays again
    MinSpacing = 3,          -- seconds between any two prop sounds (groups never overlap)
    GhostFrom = 22,          -- ghosts are night-only models (22:00-04:00)
    GhostTo = 4,
    NightFrom = 21,          -- area sounds (crypt drone, sheriff radio, university laugh, hospital whispers)
    NightTo = 5,
}

-- The burning-house model only shows 01:00-03:00 (ytyp time flags); its smoke, glow and crackle follow it.
Config.HousesFire = { From = 1, To = 3 }

-- Zones for the scare director (cl_director.lua) and the midnight church bell.
Config.Ambience = {
    Zones = { 'SANDY' },
    OutsideZones = { 'DESRT', 'ALAMO', 'HARMO', 'SLAB' },   -- Grand Senora, Alamo Sea, Harmony, Stab City
    Bell = true,
    BellPosition = { x = 1801.2, y = 3907.8, z = 48.0 },   -- above the church (church map)
}

-- Scare director: one brain per player decides what plays and when, so sounds never pile up.
-- Tension (0-100) builds at night on foot (faster alone, near Halloween props, standing still) and
-- drains in vehicles / daytime. Low = far sounds, mid = nearer sounds + props, high = something close
-- to you, then a forced quiet. Loch Ness roars, the bell, the 3:11 knocks and the screamer are peaks.
Config.Director = {
    Enabled = true,
    Intensity = 'normal',    -- 'calm' | 'normal' | 'intense'
    NightFrom = 21,
    NightTo = 5,
    Rise = { base = 0.15, alone = 0.05, props = 0.10, still = 0.15 },  -- tension per second (paused during quiet)
    Decay = 2.0,             -- tension lost per second when not active
    ReleaseTension = 15,     -- tension right after a peak
    QuietAfterPeak = { 60, 90 },                                       -- seconds of 'quiet' after a peak ...
    QuietFarGap = { 40, 60 },                                          -- ... where only far sounds play, this often
    Gaps = { low = { 25, 45 }, mid = { 20, 35 }, high = { 15, 25 } },  -- seconds between events
    Distances = { far = { 80, 150 }, mid = { 30, 80 }, close = { 4, 10 } },
    OutsideScale = 1.4,      -- out in the desert zones sounds come from farther away
}

-- Situations (night, only the player it happens to hears it)
Config.Situations = {
    Enabled = true,
    NightFrom = 21,
    NightTo = 5,
    Footsteps = {
        Enabled = true,      -- the director plays them at peak tension (outside, on foot)
        Distance = 3.0,      -- metres behind the player
    },
    Screamer = {
        Enabled = true,      -- turn off for streamers / serious RP
        DelaySeconds = { 5, 20 },   -- inside the interior this long before the scream
        Interiors = { 'prompt_sandy_rc_shell_col', 'int_church_coll', 'i45pt_s_hsp_shell_col' },  -- root cellar, church, hospital
    },
}
