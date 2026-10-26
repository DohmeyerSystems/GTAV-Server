return {
    renderDistance = 100.0, -- Distance to render gym locations

    -- Language for UI text and notifications
    -- 'auto' = uses server's ox:locale convar value
    -- Available presets: 'en', 'es', 'fr', 'de', 'pt', 'ru', 'it', 'pl', 'zh', 'ko', 'sv', 'ar'
    language = 'auto',

    -- Interaction system to use for gym equipment
    -- Options: 'auto', 'ox_target', 'qb_target', 'textUI' (ox_lib text prompts), 'custom' (implement your own)
    interaction = 'auto',

    -- Target option appearance (ox_target / qb-target)
    target = {
        icon = 'fa-solid fa-dumbbell', -- FontAwesome icon on the target option
        distance = 2.0, -- Interact reach in meters
    },

    -- DEFAULT keys for the machine keybinds (players can still rebind per-player
    -- in GTA Settings -> Key Bindings -> FiveM). https://docs.fivem.net/docs/game-references/input-mapper-parameter-ids/keyboard/
    keybinds = {
        rep = 'E',  -- perform a rep
        exit = 'X', -- get off the machine
    },

    -- Custom interaction handler - implement your own interaction system
    -- Only used when interaction is set to 'custom'
    ---@param entities number[] -- List of created entities for the object
    ---@param object string -- Object name
    ---@param onUse function(entity: number) -- Called when player interact with object
    customInteraction = function(entities, object, onUse)
        -- only works when interaction is set to 'custom'
        return
    end,

    -- Remove custom interaction - cleanup when equipment is removed
    -- Only used when interaction is set to 'custom'
    removeCustomInteraction = function(entities, object)
        -- only works when interaction is set to 'custom'
        return
    end,

    -- Progress bar system to show exercise duration
    -- Options: 'built-in' (default system), 'custom' (implement your own)
    progressBar = 'built-in', -- built-in | custom

    -- Custom progress bar handler - implement your own progress display
    -- Only used when progressBar is set to 'custom'
    ---@param machine string -- machine name
    ---@param duration number -- duration in milliseconds
    ---@return boolean Returns true when completed
    customProgressBar = function(machine, duration)
        return true
    end,

    -- On-screen interaction hints ("press E to train, X to leave").
    --
    -- Called every time the player MOUNTS a machine (show = true) and again
    -- when they leave it (show = false) — in BOTH progressBar modes, so it is
    -- safe to add hints on top of the built-in UI. It is left empty by default.
    --
    -- Note that `progressBar = 'custom'` hides the built-in hint panel along
    -- with the built-in bar; this is the seam that replaces it. `customProgressBar`
    -- alone is not enough, because that one only fires once the player has
    -- already pressed the key to start a rep.
    ---@param machine string -- machine name, the config.props key (e.g. 'benchpress')
    ---@param show boolean -- true = player got on the machine, false = player left
    customTooltip = function(machine, show)
        -- Example (ox_lib):
        -- if show then
        --     lib.showTextUI('[E] Train  \n[X] Stop')
        -- else
        --     lib.hideTextUI()
        -- end
    end,

    -- Blip configuration for gym locations on the map
    -- https://docs.fivem.net/docs/game-references/blips
    blip = {
        enable = true, -- Master on/off for ALL gym blips
        sprite = 311, -- Blip sprite ID
        color = 21, -- Blip color
        scale = 0.9, -- Blip size on map
        label = 'Gym', -- Fallback label for a location that has no `name` of its own

        -- ONE blip per gym location (config locations, groups, script-created).
        -- Each blip sits at its location's coords and is labelled by that location's
        -- own `name`, or by `label` above when it has none. Blips add/remove and
        -- toggle live via GlobalState['gym:map'] — no restart, no separate list.
    },

    -- Boxing ring configuration for PvP matches
    boxingRing = {
        enable = true, -- Enable/disable boxing ring feature
        model = "vision_gymboxingring",
        roundDuration = 60, -- Duration of round in seconds
        cancelDistance = 6.0, -- Max distance from ring center; player loses if exceeded
        showBoundary = true, -- Show red sphere boundary during fight

        coords = {
            vec4(-467.962, 286.688, 83.400, 353), -- vinewood gym
            vec4(-175.039, -1719.904, 32.767, 49), -- grove street gym
            vec4(1767.101, 3691.660, 34.265, 300), -- sandy shores gym
            vec4(-75.121, 6434.685, 31.716, 44), -- paleto bay gym
            vec4(-3142.272, 1168.819, 20.809, 265) -- chumash gym
        },

        -- Conditional coords: only added if one of the listed resources is started
        -- Useful for boxing rings placed inside MLOs from other resources
        conditionalCoords = {
            {
                resources = {'prompt_prison_study', 'prompt_prison_tower_23', 'prompt_church_prison'},
                coords = vec4(1710.738, 2523.927, 42.965, 230.654), -- prison fighting area
                cancelDistance = 6.1,
            },
            {
                resources = {'prompt_chinese_casino'},
                coords = vec4(267.422, 311.347, 86.111, 53.105), -- chinese casino fighting area
                cancelDistance = 5.7,
            },
        },
    },

    -- Models to clear from gym locations (works only when clearLocation is defined for location)
    clearLocationModels = {
        "prop_muscle_bench_01",
        "prop_muscle_bench_02",
        "prop_muscle_bench_03",
        "prop_muscle_bench_04",
        "prop_muscle_bench_05",
        "prop_muscle_bench_06",

        "prop_exer_bike_01",
        "prop_exer_bike_mg",

        "prop_weight_bench_02",
        "prop_weight_rack_01",
        "prop_weight_rack_02",
        "prop_weight_squat",

        "prop_barbell_01",
        "prop_barbell_02",
        "prop_barbell_10kg",
        "prop_barbell_20kg",
        "prop_barbell_30kg",
        "prop_barbell_40kg",
        "prop_barbell_50kg",
        "prop_barbell_60kg",
        "prop_barbell_80kg",
        "prop_barbell_100kg",

        "prop_weight_1_5k",
        "prop_weight_2_5k",
        "prop_weight_5k",
        "prop_weight_10k",
        "prop_weight_15k",
        "prop_weight_20k",

        "prop_curl_bar_01",

        "prop_yoga_mat_01",
        "prop_yoga_mat_02",
        "prop_yoga_mat_03",

        "p_ing_skiprope_01",
        "p_ing_skiprope_01_s",
        "p_skiprope_r_s",

        "prop_beach_bars",
        "prop_beach_bars_01",
        "prop_beach_dip_bars_01",
        "prop_beach_dip_bars_02",

        "prop_pris_bars_01",
        "prop_pris_bench_01",
    },

    -- Gym locations with equipment placements
    -- Each location contains coords (center point), optional name (for blips), and props (equipment positions)
    -- Blips are automatically created for each location if blip.enable = true
    -- Example location is commented out - uncomment and modify to add gyms
    locations = {
        -- ['example_gym'] = {
        --     coords = vec3(12.3, 45.6, 78.9), -- Center coordinates of the location
        --     renderDistance = 100.0, -- Optional custom render distance for this location (overrides renderDistance above)
        --     requireMembership = false, -- Optional: set to false to EXEMPT this location from membership when membership is enabled


        --     clearLocation = { -- Optional: Clear objects from location before spawning equipment
        --          -- radius to clear objects around location coords
        --          radius = 10.0,

        --          -- objects to clear from locations, that doesn't exist in clearLocationModels
        --          additionalObjects = {
        --          }
        -- },

        --     props = {
        --         speedbag = {
        --             vec4(12.3, 45.6, 78.9, 99.9),
        --         },
        --         gymspeedbag = {
        --             vec4(12.3, 45.6, 78.9, 99.9),
        --         },
        --         gympullmachine2 = {
        --             vec4(12.3, 45.6, 78.9, 99.9),
        --         },
        --         gympullmachine1 = {
        --             vec4(12.3, 45.6, 78.9, 99.9),
        --         },
        --         leg_press = {
        --             vec4(12.3, 45.6, 78.9, 99.9),
        --         },
        --         gymlatpull = {
        --             vec4(12.3, 45.6, 78.9, 99.9),
        --         },
        --         gymrowpull = {
        --             vec4(12.3, 45.6, 78.9, 99.9),
        --     props = {
        --         gymbike = {
        --             vec4(12.3, 45.6, 78.9, 99.9),
        --         },
        --         vin_chu = {
        --             vec4(12.3, 45.6, 78.9, 99.9),
        --         },
        --         -- Bench example - simple format (bar attaches to player)
        --         bench = {
        --             vec4(12.3, 45.6, 78.9, 99.9),
        --         }
        --         -- Bench example - extended format (bar spawns at fixed position)
        --         -- bench = {
        --         --     {coords = vec4(12.3, 45.6, 78.9, 99.9), bar = vec4(12.4, 45.6, 79.2, 99.9)},
        --         -- }
        --     }
        -- },
    },

    -- Equipment props configuration
    -- Each equipment type defines the model and animations
    -- Note: Bench supports two coordinate formats in locations:
    --   1. Simple: vector4(x, y, z, heading) - barbell attaches to player during exercise
    --   2. Extended: {coords = vector4(x, y, z, h), bar = vector4(x, y, z, h)} - bar spawns at fixed world position
    --
    -- Optional per-machine 3D sound cues (every field optional; sounds attach
    -- to the PROP and play locally on each client, synced to the animation
    -- THAT client renders — see docs/anim_durations.md for clip lengths):
    --   sounds = {
    --       set   = 'promptgym',      -- default soundset for the cues below
    --       range = 40.0,              -- audible/trigger range (m)
    --       start = { name = '...' },  -- machine taken (entrance)
    --       rep   = { name = '...' },  -- each rep, fires with the prop motion
    --       stop  = { name = '...' },  -- machine released (exit)
    --       loop  = { name = '...' },  -- continuous while occupied (seamless wav)
    --   }
    --
    -- Optional restAnimation = { dict, name, flag? }: a LOOP tasked while
    -- seated between reps (replicates natively to viewers). Without it the
    -- rest pose is the rep clip held at its end frame (fine for machines
    -- whose prop cycles; use restAnimation when the ped clip alone is a big
    -- visible motion — the bench).
    --
    -- Optional animProp = { model, offsets = { vec3 pos, vec3 rot } }: a
    -- companion world prop spawned at a machine-local offset that the
    -- `animations` clips play on INSTEAD of the machine itself (the m25 bench
    -- press barbell — R* ships paired player/barbell clips in one dict).
    --
    -- Optional sequence = { poses = { {idle, trans?}, ... }, exits = {...} }:
    -- pose-ladder machines (yoga). Each E press advances to the next pose —
    -- the authored trans clip plays, then the new idle loops; from the last
    -- pose it wraps back to pose 1 with a soft crossfade. X blends out
    -- through the current pose's exit clip.
    -- `muscles` is a cosmetic display list for the post-session training summary
    -- (locale keys, rendered as `muscle_<key>`). It is deliberately SEPARATE from
    -- exhaustion.muscleGroups in config_s.lua: that one pools fatigue into coarse
    -- buckets (the bench press is correctly `arms` for fatigue, wrong as a label),
    -- returns a single group not a list, and cannot tell pushups from situps.
    -- Omit `muscles` on a machine to hide the muscle line; everything else still shows.
    -- Active supplement buffs as icons with a draining ring. Corner: 'top-right' |
    -- 'top-left' | 'bottom-right' | 'bottom-left'.
    buffHud = {
        enable = true,
        position = 'top-right',
    },

    -- Played when a shop purchase is consumed on the spot (no inventory, bag full),
    -- keyed by the item's `use` in config_s.lua supplements.items. Items used from
    -- an inventory are animated by the inventory itself.
    -- bone: 60309 / 28422 are the left / right PROP HELPER hands (props sit right
    -- there with no offset); 18905 / 57005 are the wrists, which need one.
    useAnims = {
        -- duration omitted = the clip's own length
        eat    = { dict = 'mp_player_inteat@burger', clip = 'mp_player_int_eat_burger',
                   prop = { model = 'prop_choc_ego', bone = 18905, pos = vec3(0.13, 0.05, 0.02), rot = vec3(-50.0, 16.0, 60.0) } },
        -- loop_bottle drinks with the LEFT hand
        drink  = { dict = 'mp_player_intdrink', clip = 'loop_bottle',
                   prop = { model = 'prop_ld_flow_bottle', bone = 60309, pos = vec3(0.0, 0.0, 0.0), rot = vec3(0.0, 0.0, 0.0) } },
        coffee = { dict = 'amb@world_human_drinking@coffee@male@idle_a', clip = 'idle_c',
                   -- prop_fib_coffee seats correctly at 0,0,0 on the right prop-helper bone;
                   -- p_amb_coffeecup_01 has a different origin and hangs off the forearm
                   prop = { model = 'prop_fib_coffee', bone = 28422, pos = vec3(0.0, 0.0, 0.0), rot = vec3(0.0, 0.0, 0.0) } },
    },

    props = {
        -- The supplement shop. Not a machine: no animation, no seat, no
        -- membership gate. Any prop model works; avoid one a vending script
        -- already claims (utility_vending matches prop_vend_snak_01, both
        -- sodas, coffee, fags, watercooler). The menu is a hologram plane our
        -- resource streams, spawned beside the machine while you browse.
        supplement_shop = {
            model = "prop_vend_snak_01_tu",
            shop = {
                menuOffset = vec3(0.03, -0.59, 0.35), -- panel position in the machine's local axes (x right, y forward, z up).
                                                    -- The vending prop's glass faces -Y, so negative y = in front of it
                faceCamera = false,                 -- false: fixed panel facing the front of the machine; true: turns to follow the camera
                menuHeading = 0,                    -- degrees added to the fixed panel's facing
                menuDistance = 2.25,                -- walk further than this and the menu closes
                hidePed = true,                     -- hide the browsing player's own body, which
                                                    -- otherwise stands between the view and the
                                                    -- panel; only they stop seeing it, and only
                                                    -- until they choose
                -- The view while the menu is open. offset = where the camera sits, look =
                -- what it aims at, both in the machine's axes with z from the FLOOR (the
                -- front is -Y). enable = false for no camera at all; /gymshoptune tunes it.
                camera = {
                    enable = true,
                    -- 'auto' flips the camera to whichever side of the machine sees the
                    -- panel past the player (and skips a side a wall blocks); 'left' /
                    -- 'right' pin it.
                    side   = 'auto',
                    offset = vec3(-0.85, -2.00, 1.65),
                    look   = vec3(0.10, -0.50, 1.25),
                    fov    = 45.0,
                    blend  = 800,   -- ms to move in and out
                    -- After the choice the view swings to this angle to watch the purchase,
                    -- then blends back to the player when the animation ends. Same axes;
                    -- enable = false to stay on the browse shot.
                    action = {
                        enable = true,
                        side   = 'right',
                        -- three-quarter and raised, aimed at the player rather than the
                        -- machine: mostly in front of them, a bit to the side, looking down
                        -- about 27 degrees
                        offset = vec3(1.55, -2.90, 2.35),
                        look   = vec3(0.05, -0.80, 1.05),
                        fov    = 38.0,
                        blend  = 900,
                        hold   = 400,   -- ms to linger after the animation
                    },
                },
                -- After a purchase the player walks to `offset` (machine-local; the front is -Y)
                -- and plays the clip facing the machine. x/y place them, the floor sets the
                -- height whatever the model's origin, and z only tweaks it. false = none
                -- heading = degrees added to facing the machine. /gymshoptune next to a machine
                -- tunes offset/heading and the panel live and prints the byModel line.
                -- sounds: the game's own vending/shop bank (HUD_LIQUOR_STORE_SOUNDSET has
                -- SELECT, PURCHASE, ERROR, CANCEL, back). `at` = seconds into the clip,
                -- negative = that long before it ends.
                -- plyr_buy_drink_pt1 runs 6.9 s; no duration = play it out. propAt = seconds
                -- into the clip where the ped takes the drink out of the machine (negative =
                -- that many seconds BEFORE it ends), propBone =
                -- the hand that does it (28422 = right prop helper); the eat/drink then moves
                -- it into its own hand. /gymshoptune tunes both live
                buyAnim = { dict = 'mini@sprunk', clip = 'plyr_buy_drink_pt1', offset = vec3(0.0, -0.95, 0.0), heading = 0,
                            propAt = 3.4, propBone = 28422,
                            -- the snack machines' own clip (audiodirectory/promptgym); the can
                            -- machines override it below. A game soundset works too, e.g.
                            --   { name = 'PURCHASE', set = 'HUD_LIQUOR_STORE_SOUNDSET', at = 2.9 }
                            sounds = { { name = 'snack', set = 'promptgym', at = 0.0 } } },
                -- Vending machines already in the map with one of these models open the
                -- same shop, nothing to place. {} = off. Skipped while any resource in
                -- worldSkipIf is running, since those own the same props.
                worldModels = { 'prop_vend_snak_01', 'prop_vend_snak_01_tu', 'prop_vend_soda_01', 'prop_vend_soda_02', 'prop_vend_water_01', 'prop_vend_coffe_01', 'sf_prop_sf_vend_drink_01a' },
                -- MXC's vending pack claims prop_vend_snak_01, both sodas, the coffee
                -- machine, the water cooler and the cigarette machine.
                worldSkipIf = { 'cfx-mxc-vendingmachines', 'utility_vending' },
                -- Per prop model, laid over the settings above: menuOffset, menuHeading,
                -- faceCamera, menuDistance, and buyAnim fields such as offset / heading.
                -- Applies to map machines of that model and to a placed shop that uses it.
                -- /gymshoptune (Gym Builder permission) prints ready-made lines for this table.
                byModel = {
                    -- From the game's own bounding boxes: the snack machines (the defaults above)
                    -- have their origin at the centre, 0.92 m up; the soda machines are 4 cm thinner;
                    -- water, coffee and the Tuners drinks machine have the origin at the base, so their
                    -- z runs 0.92 higher. All keep the panel 8 cm off the glass and 1.27 m above the
                    -- floor, and the player 44 cm off the glass for the purchase.
                    -- the can machines: our own vending clip (audiodirectory/promptgym)
                    prop_vend_soda_01         = { menuOffset = vec3(0.03, -0.55, 0.31), buyAnim = { offset = vec3(0.0, -0.91, 0.0),
                                                  sounds = { { name = 'sprunk', set = 'promptgym', at = 0.0 } } } },
                    prop_vend_soda_02         = { menuOffset = vec3(0.03, -0.55, 0.31), buyAnim = { offset = vec3(0.0, -0.91, 0.0),
                                                  sounds = { { name = 'sprunk', set = 'promptgym', at = 0.0 } } } },
                    prop_vend_water_01        = { menuOffset = vec3(0.03, -0.41, 1.27), buyAnim = { offset = vec3(0.0, -0.77, 0.0) } },
                    -- The coffee machine has its own authored scene: our animated copy of the
                    -- machine (prompt_gym_vend_coffee) plus the matching ped clip, both from the
                    -- same scene, so the player is pinned at scene.offset rather than walking in.
                    -- hideOriginal = false leaves the real machine visible behind the copy.
                    prop_vend_coffe_01        = { menuOffset = vec3(0.03, -0.40, 1.27),
                        buyAnim = {
                            dict = 'prompt@gym_ped', clip = 'vend_coffee_ped',
                            -- the clip already shows a cup coming out of the machine, so the real one
                            -- only appears once the scene is over, as the drinking starts: propAt =
                            -- false. (A number = seconds in; negative = that long before the end.)
                            offset = vec3(0.0, -0.84, 0.0), heading = 0, propAt = false, propBone = 28422,
                            sounds = { { name = 'coffee', set = 'promptgym', at = 0.0 } },
                            scene = { model = 'prompt_gym_vend_coffee', propDict = 'prompt@gym@prop',
                                      propClip = 'vend_coffee', offset = vec3(0.0, -0.84, 1.0),
                                      heading = 0.0, hideOriginal = false,
                                      -- the copy's pivot sits a little forward of the real machine's
                                      modelOffset = vec3(0.0, 0.047637, 0.0), modelHeading = 0.0 },
                        } },
                    sf_prop_sf_vend_drink_01a = { menuOffset = vec3(0.03, -0.55, 1.27), buyAnim = { offset = vec3(0.0, -0.91, 0.0),
                                                  sounds = { { name = 'sprunk', set = 'promptgym', at = 0.0 } } } },
                },
            },
        },

        bench = {
            model = "vision_gymbench1_pepe",
            muscles = { 'chest', 'triceps' },

            -- Rest LOOP while seated (replicates natively — viewers see the
            -- exact same lying pose; fixes the bench viewer desync). Reps
            -- still play playerAnimation below, then return to this loop.
            restAnimation = {
                dict = 'amb@prop_human_seat_muscle_bench_press@base',
                name = 'base',
            },

            playerAnimation = {
                dict = 'amb@prop_human_seat_muscle_bench_press@idle_a',
                name = 'idle_a',
                offsets = {
                    vec3(0.0, 0.3, 0.3),
                    vec3(0.0, 0.0, 0.0)
                },
                prop = {
                    model = "vision_gymbarbell_withweight",
                    offsets = {
                        vector3(0.159, 0.392, 0.048),
                        vector3(-15.544, -46.527, 76.150)
                    },
                    bone = 57005
                }
            }
        },
        vin_chu = {
            model = "vin_chu",
            muscles = { 'forearms', 'conditioning' },

            animations = {
                dict = "prompt@gym@prop",
                name = "vin_chu@skel_clip_0",
            },

            sounds = {
                set = 'promptgym',
                range = 40.0,
                rep = { name = 'vinchu_punch' }, -- 9.2s combo, authored to the 9.125s rep clip
            },

            playerAnimation = {
                dict = "prompt@gym_ped",
                name = "vin_chu_ped",
                offsets = {
                    vec3(0.7, 0.0, 1.0),
                    vec3(0.0, 0.0, 90.0)
                },
            },
        },

        leg_press = {
            model = "vision_gymlegpress",
            muscles = { 'legs' },

            animations = {
                dict = "prompt@gym@prop",
                name = "vision_gymlegpress@skel_clip_0",
                delay = 250
            },

            playerAnimation = {
                dict = "prompt@gym_ped",
                name = "press_ped",
                offsets = {
                    vec3(0.3, 0.0, 1.0),
                    vec3(0.0, 0.0, 180.0)
                },
            },


        },

        speedbag = {
            model = "vision_gymspeedbagwall",
            muscles = { 'shoulders', 'cardio' },

            -- Wall-mounted bag: in the Gym Builder it is placed this many metres
            -- above the ground (it hangs at mount height, not flat on the floor).
            placeZOffset = 1.482,

            animations = {
                dict = "prompt@gym@prop",
                name = "vision_gymspeedbagwall@skel_clip_0",
            },

            playerAnimation = {
                dict = "prompt@gym_ped",
                name = "punch",
                offsets = {
                    vec3(-1.0, 0.0, -0.5),
                    vec3(0.0, 0.0, -90.0)
                },
            },

            sounds = {
                set = 'promptgym',
                range = 40.0,
                rep = { name = 'speedbag_punch' }, -- 12.47s punch flurry, authored to the 12.458s rep clip
            },
        },

        gymbike = {
            model = "vision_gymbike",
            muscles = { 'legs', 'cardio' },

            animations = {
                dict = "prompt@gym@prop",
                name = "vision_gymbike@skel_clip_0",
            },

            sounds = {
                set = 'promptgym',
                range = 40.0,
                rep = { name = 'bicycle' }, -- 1.9s pedal cycle, authored to the 1.833s rep clip
            },

            playerAnimation = {
                dict = "prompt@gym_ped",
                name = "gym_bike",
                offsets = {
                    vec3(0.0, 0.15, 1.0),
                    vec3(0.0, 0.0, 180.0)
                },
            }
        },

        gymlatpull = {
            model = "vision_gymlatpull",
            muscles = { 'back' },

            animations = {
                dict = "prompt@gym@prop",
                name = "vision_gymlatpull@skel_clip_0",
            },

            sounds = {
                set = 'promptgym',
                range = 40.0,
                rep = { name = 'latpulldown' }, -- 3.8s pull, authored to the 3.75s rep clip
            },

            playerAnimation = {
                dict = "prompt@gym_ped",
                name = "gym_latpull",
                offsets = {
                    vec3(-0.68, 0.0, 0.97),
                    vec3(0.0, 0.0, 90.0)
                },
            }
        },

        gympullmachine1 = {
            model = "vision_gympullmachine1",
            muscles = { 'back', 'biceps' },

            animations = {
                dict = "prompt@gym@prop",
                name = "vision_gympullmachine1@skel_clip_0",
            },

            playerAnimation = {
                dict = "prompt@gym_ped",
                name = "gympullmachine1",
                offsets = {
                    vec3(-0.3, -1.1, 0.98),
                    vec3(0.0, 0.0, -90.0)
                },
            }
        },

        gympullmachine2 = {
            model = "vision_gympullmachine2",
            muscles = { 'back', 'shoulders' },

            animations = {
                dict = "prompt@gym@prop",
                name = "vision_gympullmachine2@skel_clip_0",
            },

            playerAnimation = {
                dict = "prompt@gym_ped",
                name = "gympullmachine2",
                offsets = {
                    vec3(0.0, 1.02, 1.0),
                    vec3(0.0, 0.0, 180.0)
                },
            }
        },

        gymrowpull = {
            model = "vision_gymrowpull",
            muscles = { 'back', 'biceps' },

            animations = {
                dict = "prompt@gym@prop",
                name = "vision_gymrowpull@skel_clip_0",
            },

            playerAnimation = {
                dict = "prompt@gym_ped",
                name = "gymrowpull_ped",
                offsets = {
                    vec3(0.0, 0.4, 0.95),
                    vec3(0.0, 0.0, 180.0)
                },
            }
        },

        gymspeedbag = {
            model = "vision_gymspeedbag",
            muscles = { 'shoulders', 'cardio' },

            animations = {
                dict = "prompt@gym@prop",
                name = "vision_gymspeedbag@skel_clip_0",
            },

            sounds = {
                set = 'promptgym',
                range = 40.0,
                rep = { name = 'tallstand_punch' }, -- 4.27s flurry, authored to the 4.292s rep clip
            },

            playerAnimation = {
                dict = "prompt@gym_ped",
                name = "gymspeedbag_ped",
                offsets = {
                    vec3(0.0, 0.7, 1.0),
                    vec3(0.0, 0.0, 180.0)
                },
            }
        },

        -- ── m25 (Mansions DLC) machines — R* clips streamed by this resource,
        -- offsets derived from the decompiled am_mp_mansion activity tables
        -- (docs/m25_gym_anims_research.md). ────────────────────────────────────

        benchpress = {
            -- our own re-named copy of the m25 bench (prompt_m25gym.ytyp):
            -- the R* archetype name would DUPLICATE on build 3717+ servers or
            -- next to any DLC-backport pack that streams the m25 props
            model = "prompt_m25_gymbench",
            muscles = { 'chest', 'triceps' },

            -- no lift: the placement ground-snap (PlaceObjectOnGroundProperly)
            -- already accounts for the model bbox, so a bbox-derived offset
            -- double-lifts and floats the bench (same as the pull-up bar)
            placeZOffset = 0.0,

            -- Runs the SAME proven setup as the `bench` machine below (amb@ clips
            -- + bar attached to the hand with ITS tuned offsets) — just on the
            -- m25 bench model. The m25 ig13 clips are a better animation but
            -- their barbell is a separate authored prop clip we can't drive
            -- (PlayEntityAnim won't move it), so a hand attach is the only thing
            -- that animates, and a hand attach only works with offsets tuned to
            -- its own clip. Reusing the known-good pair beats re-tuning six
            -- numbers blind.

            -- The barbell resting on the rack; hidden for the session while the
            -- attached copy is in his hands. Measured in-game, bench-local.
            animProp = {
                model = "prop_barbell_60kg",
                offsets = {
                    vec3(-0.0384, 0.5136, 0.168),
                    vec3(0.0, 0.0, 0.0)
                }
            },

            restAnimation = {
                dict = 'amb@prop_human_seat_muscle_bench_press@base',
                name = 'base',
            },

            playerAnimation = {
                dict = 'amb@prop_human_seat_muscle_bench_press@idle_a',
                name = 'idle_a',
                -- Seated like the working bench but on this model: 180 because its
                -- body axis runs the other way, z = 0.3 - 0.512 (origin sits that
                -- much higher above the base), and x/y measured in-game — bench
                -- dragged onto the ped by world (0.459, -0.352) at heading
                -- 231.601 = bench-local (-0.0092, 0.5784), ped takes the inverse.
                offsets = {
                    vec3(0.0092, -0.2784, -0.276), -- z lowered 0.064 in-game
                    vec3(0.0, 0.0, 180.0)
                },
                -- verbatim from the working bench — do not "improve" these
                prop = {
                    model = "prop_barbell_60kg",
                    offsets = {
                        vector3(0.159, 0.392, 0.048),
                        vector3(-15.544, -46.527, 76.150)
                    },
                    bone = 57005
                }
            }
        },

        pullupbar = {
            model = "prompt_m25_gympullup", -- re-named m25 prop, see benchpress note
            muscles = { 'back', 'biceps' },

            placeZOffset = 0.0, -- confirmed in-game: no lift needed; do NOT re-derive from bbox (floats the bar)

            restAnimation = {
                dict = "anim@scripted@freemode@ig7_chin_ups@male@",
                name = "base_idle_player", -- hang loop
            },

            -- Pin measured in-game (2nd pass): rack dragged onto the hanging ped
            -- from (-1047.638, -1411.720, 4.973) @73.136 to (-1047.545,
            -- -1411.677, 4.973) @81.342 -> ped takes the inverse, so the +8.206
            -- of yaw comes off the rotation as well as moving the offset.
            playerAnimation = {
                dict = "anim@scripted@freemode@ig7_chin_ups@male@",
                name = "normal_rep_player",
                offsets = {
                    vec3(-0.0173, 0.6139, 0.012),
                    vec3(0.0, 0.0, 171.794)
                },
            },
        },

        -- Mat floor spots. No companion prop and no hand attach, so nothing here
        -- depends on the barbell problem — the mat is static and the ped clip is
        -- the whole machine. Scene offsets from the decompiled mansion tables
        -- (docs/m25_gym_anims_research.md); z is the 1.0 capsule convention the
        -- other floor-origin machines use, plus that table's z.
        pushups = {
            model = "prop_yoga_mat_02", -- base-game prop
            muscles = { 'chest', 'core' },

            restAnimation = {
                dict = "anim@scripted@freemode@ig5_push_ups@male@",
                name = "push_up_loop_player",
            },

            playerAnimation = {
                dict = "anim@scripted@freemode@ig5_push_ups@male@",
                name = "push_up_3_player", -- 3-rep burst
                offsets = {
                    vec3(0.1695, 0.025, 0.9983),
                    vec3(0.0, 0.0, 268.38) -- +90 in-game
                },
            }
        },

        situps = {
            model = "prop_yoga_mat_02",
            muscles = { 'core' },

            restAnimation = {
                dict = "anim@scripted@freemode@ig6_sit_ups@male@",
                name = "sit_up_loop_player",
            },

            playerAnimation = {
                dict = "anim@scripted@freemode@ig6_sit_ups@male@",
                name = "sit_up_player",
                offsets = {
                    vec3(0.3538, 0.025, 1.0017),
                    vec3(0.0, 0.0, 85.0) -- +90 in-game
                },
            }
        },

        yogamat = {
            model = "prop_yoga_mat_02", -- base-game prop
            muscles = { 'core', 'flexibility' },

            restAnimation = {
                dict = "anim@scripted@freemode@ig9_yoga@male@",
                name = "idle_01_player",
            },

            playerAnimation = {
                dict = "anim@scripted@freemode@ig9_yoga@male@",
                name = "idle_01_player",
                offsets = {
                    vec3(0.0, 0.08, 1.0),
                    vec3(0.0, 0.0, 180.0)
                },
            },

            -- 10-pose flow: E advances (trans_XX into idle_XX), X exits through
            -- the current pose's exit clip
            sequence = {
                poses = {
                    { idle = 'idle_01_player' },
                    { idle = 'idle_02_player', trans = 'trans_02_player' },
                    { idle = 'idle_03_player', trans = 'trans_03_player' },
                    { idle = 'idle_04_player', trans = 'trans_04_player' },
                    { idle = 'idle_05_player', trans = 'trans_05_player' },
                    { idle = 'idle_06_player', trans = 'trans_06_player' },
                    { idle = 'idle_07_player', trans = 'trans_07_player' },
                    { idle = 'idle_08_player', trans = 'trans_08_player' },
                    { idle = 'idle_09_player', trans = 'trans_09_player' },
                    { idle = 'idle_10_player', trans = 'trans_10_player' },
                },
                exits = {
                    'exit_01_player', 'exit_02_player', 'exit_03_player',
                    'exit_04_player', 'exit_05_player', 'exit_06_player',
                    'exit_07_player', 'exit_08_player', 'exit_09_player',
                    'exit_10_player',
                },
            },
        },

        -- TREADMILL — the only continuous machine. Declaring `modes` is what
        -- makes it one: E steps UP the speed ladder (wrapping sprint -> walk)
        -- instead of performing a rep, and stats tick once per completed loop
        -- cycle rather than once per E press.
        --
        -- It also sets noPin. Every other machine freeze-pins the ped at the
        -- seat, but the treadmill's enter/exit clips carry the step ON and OFF
        -- the belt (0.155m of authored root motion) and a pin suppresses
        -- exactly that. The loops are walk-in-place (<=1.1cm net per cycle) so
        -- nothing needs holding them still, and a ped-only TaskPlayAnim
        -- replicates natively — which is why viewers need nothing relayed here
        -- (the same property that lets the yoga mat skip the rep relay).
        treadmill = {
            model = "apa_p_apdlc_treadmill_s", -- base-game prop, not streamed by us
            muscles = { 'legs', 'cardio' },

            -- Skip the freeze-pin on the doer AND on every viewer (sync.lua).
            noPin = true,

            -- Root-motion clips, played unfrozen so they actually translate.
            enterAnim = { dict = 'prompt@gym_ped', name = 'treadmill_enter' },
            exitAnim  = { dict = 'prompt@gym_ped', name = 'treadmill_exit' },


            playerAnimation = {
                dict = 'prompt@gym_ped',
                name = 'treadmill_walk', -- entry mode; also the sync fallback clip
                -- Where the ped is PLACED before treadmill_enter plays. That
                -- clip's own root motion carries him up onto the belt from here.
                -- rot.z is a heading DELTA on the prop's own heading: 180 turns
                -- him to face along the belt instead of off the back of it.
                offsets = {
                    vec3(0.0, 1.3, 0.979), -- 0.799 + 0.18, measured in-world
                    vec3(0.0, 0.0, 180.0)
                },
            },

            -- The speed ladder, in order. `start` is the authored upshift
            -- transition (held at its last frame, then blended into `loop`).
            -- `mult` scales stats.rates.treadmill, which is the per-loop gain
            -- AT WALK. Note walk and sprint share a clip length, so the tick
            -- rate alone does NOT separate them — mult is what does.
            modes = {
                { key = 'walk',   loop = 'treadmill_walk',   start = 'treadmill_walk_start',   mult = 1.0 },
                { key = 'run',    loop = 'treadmill_run',    start = 'treadmill_run_start',    mult = 1.6 },
                { key = 'sprint', loop = 'treadmill_sprint', start = 'treadmill_sprint_start', mult = 2.5 },
            },

        },
    }
}