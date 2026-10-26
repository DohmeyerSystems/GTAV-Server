Config.Machines = {
    -- One entry per placed machine. Stand where the cabinet should be and use /boxarcade
    -- (debug): the machine appears instantly and the ready-to-paste line prints to F8.
    -- Entries get stable ids cfg_1..cfg_N by array position — inserting/reordering
    -- entries re-keys every machine after the change point (hooks entries key by these ids).
    --
    -- Ships with default placements at busy spots (Legion, Vespucci, Del Perro, Vinewood,
    -- the casino, Sandy Shores, Paleto, Chumash…). Remove any you don't want, or clear the
    -- whole list and place your own with /boxarcade.
    list = {
        { coords = vec3(574.06, 2743.08, 41.17), heading = 2.7 },
        { coords = vec3(580.30, 2743.71, 41.11), heading = 4.4 },
        { coords = vec3(1502.63, 3765.81, 32.99), heading = 32.1 },
        { coords = vec3(1993.99, 3052.31, 46.21), heading = 147.7 },
        { coords = vec3(-412.89, 6068.15, 30.45), heading = 314.8 },
        { coords = vec3(-2526.92, 2317.78, 32.17), heading = 184.7 },
        { coords = vec3(-3165.64, 1077.00, 19.80), heading = 67.2 },
        { coords = vec3(-3060.81, 604.61, 6.40), heading = 109.0 },
        { coords = vec3(-1421.26, -276.99, 45.22), heading = 312.1 },
        { coords = vec3(-1046.14, -244.30, 36.80), heading = 25.1 },
        { coords = vec3(-354.30, -126.36, 38.44), heading = 250.4 },
        { coords = vec3(-445.05, -17.62, 44.84), heading = 178.3 },
        { coords = vec3(244.35, -43.06, 68.85), heading = 248.6 },
        { coords = vec3(238.16, 208.23, 104.34), heading = 335.2 },
        { coords = vec3(371.34, 323.82, 102.49), heading = 343.3 },
        { coords = vec3(324.85, -283.59, 53.12), heading = 108.9 },
        { coords = vec3(387.93, -987.32, 28.42), heading = 88.1 },
        { coords = vec3(154.24, -1038.07, 28.26), heading = 161.8 },
        { coords = vec3(13.21, -1101.38, 28.80), heading = 338.8 },
        { coords = vec3(-1162.60, -1427.97, 3.58), heading = 214.3 },
        { coords = vec3(-1337.67, -1273.45, 3.85), heading = 291.6 },
        { coords = vec3(-1198.74, -1584.03, 3.34), heading = 304.7 },
        { coords = vec3(-789.27, 307.93, 84.65), heading = 356.3 },
        { coords = vec3(-119.54, -612.62, 35.24), heading = 72.5 },
        { coords = vec3(21.51, -1350.49, 28.33), heading = 1.3 },
        { coords = vec3(118.97, -1305.09, 28.18), heading = 31.2 },
        { coords = vec3(129.63, -1711.26, 28.23), heading = 320.9 },
        { coords = vec3(35.42, -1759.57, 28.25), heading = 232.1 },
        { coords = vec3(-164.56, -1675.27, 32.24), heading = 230.9 },
        { coords = vec3(-1868.45, -1221.82, 12.02), heading = 137.8 },
        { coords = vec3(-1788.90, -1185.14, 12.02), heading = 227.7 },
        { coords = vec3(297.45, -890.99, 28.19), heading = 248.9 },
        { coords = vec3(920.77, 41.30, 80.06), heading = 237.9 },
    },

    -- Permanent map blips for every machine, visible to ALL players (anim_core
    -- style). Off by default: placed machines can live in rooms owners may not
    -- want advertised. Label comes from the locale key map_blip.
    blip = { enabled = false, sprite = 740, colour = 5, scale = 0.8 },

    spawnDistance    = 60.0,   -- Points.new registration radius (streams the machine in)
    interactDistance = 2.0,

    -- Ped position on the cabinet, tuned together with the animation set.
    -- Change only if the animations get re-authored.
    playerOffset = vec3(0.0, -0.95, 1.0),
    playerRotZ   = 0.0,
}
