-- ════════════════════════════════════════════════════════════════════════════
--  GYM — animated equipment via anim_core, static entity-set fallback  (OPEN config)
--  Menu strings are localized — localization/<lang>.lua -> gym_*.
-- ════════════════════════════════════════════════════════════════════════════

Config.Gym = {
    -- 'auto'   = use anim_core if present, else fall back to the static `gym` entity set
    -- 'static' = always use the static entity set; ignore anim_core even if running
    Mode = 'auto',

    -- MRPD gym location (same interior as briefing / command center)
    GymLocations = {
        ['mrpd'] = {
            enabled = true,
            coords = vec3(439.128, -964.922, 23.368),
            interiorCoords = vec3(449.8008, -988.727051, 26.10148),  -- probe point for the GARAGE interior (where the gym set lives)
            entitySets = {
                gym = true,
            },

            props = {},

            -- Props tied to entity sets (anim_core spawns these; static fallback shows the entity set)
            -- Speedbag Z lifted by +1.464m (22.401 -> 23.865) so they hang at proper punch height.
            entitySetProps = {
                gym = {
                    bench = {
                        { coords = vec4(440.817, -965.604, 22.617, 92.480), bar = vec4(440.237, -965.694, 22.914, 92.480) },
                        { coords = vec4(440.862, -962.917, 22.617, 89.574), bar = vec4(440.324, -962.959, 22.914, 89.574) },
                    },
                    gymbike = {
                        vec4(440.679, -960.946, 22.408, 87.915),
                        vec4(440.664, -959.860, 22.408, 91.658),
                    },
                    leg_press = {
                        vec4(437.870, -959.870, 22.411, 21.658),
                        vec4(436.183, -959.887, 22.411, 21.580),
                    },
                    speedbag = {
                        vec4(440.952, -970.842, 23.865, 270.204),
                        vec4(436.407, -970.841, 23.865, 272.032),
                        vec4(435.099, -965.131, 23.865, 181.553),
                        vec4(435.106, -963.791, 23.865, 179.117),
                    },
                    gympullmachine1 = {
                        vec4(435.433, -968.892, 22.407, 46.715),
                    },
                    gympullmachine2 = {
                        vec4(435.383, -967.443, 22.405, 313.654),
                    },
                    gymlatpull = {
                        vec4(437.568, -963.257, 22.409, 181.715),
                        vec4(437.577, -964.658, 22.409, 180.494),
                    },
                    gymrowpull = {
                        vec4(438.101, -966.109, 22.407, 272.298),
                        vec4(438.088, -967.499, 22.407, 271.405),
                    },
                    vin_chu = {
                        vec4(435.470, -962.099, 22.410, 358.958),
                    },
                },
            },
        },
    },
}
