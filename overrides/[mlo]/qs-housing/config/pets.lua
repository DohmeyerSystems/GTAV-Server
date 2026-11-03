--──────────────────────────────────────────────────────────────────────────────
--  Quasar Store · Companion Animal (Pets) Configuration
--  Loaded as a shared script after config/main.lua.
--──────────────────────────────────────────────────────────────────────────────

-- Pet Bed — placed by the owner when the house has the 'pet' upgrade; pets are bought from it.
Config.PetBed        = {
    model = 'sf_prop_sf_bed_dog_01b', -- pet bed prop placed by the upgrade (outside only)
    drawDistance = 60.0,              -- spawn the bed within this distance (m)
    interactDistance = 1.8,           -- how close (m) to open the pet menu
}

-- Pet Selection Camera — camera/preview positions when buying a pet, relative to bed heading (y = forward, x = right).
Config.PetSelection  = {
    camOffset = vec3(0.0, -2.0, 1.0),   -- camera offset from the bed
    pedOffset = vec3(0.0, -0.15, 0.25), -- preview animal offset from the bed
}

-- Buyable Pets — shown in the selection camera. species = 'dog' | 'cat' | 'rabbit' | 'pig'.
Config.Pets          = {
    { id = 'husky',      label = 'Husky',         model = 'a_c_husky',      species = 'dog',    price = 5000 },
    { id = 'retriever',  label = 'Retriever',     model = 'a_c_retriever',  species = 'dog',    price = 5000 },
    { id = 'shepherd',   label = 'Schäferhund',      model = 'a_c_shepherd',   species = 'dog',    price = 5000 },
    { id = 'poodle',     label = 'Pudel',        model = 'a_c_poodle',     species = 'dog',    price = 4000 },
    { id = 'pug',        label = 'Mops',           model = 'a_c_pug',        species = 'dog',    price = 4000 },
    { id = 'westy',      label = 'West Highland Terrier', model = 'a_c_westy',      species = 'dog',    price = 4000 },
    { id = 'rottweiler', label = 'Rottweiler',    model = 'a_c_rottweiler', species = 'dog',    price = 5000 },
    { id = 'cat',        label = 'Katze',           model = 'a_c_cat_01',     species = 'cat',    price = 3000 },
    { id = 'rabbit',     label = 'Kaninchen',        model = 'a_c_rabbit_01',  species = 'rabbit', price = 2500 },
    { id = 'pig',        label = 'Schwein',           model = 'a_c_pig',        species = 'pig',    price = 6000 },
}

-- Pet Behaviour — after buying, the pet roams the property PolyZone, steering around walls.
-- Set enabled = false to keep it lying on its bed.
Config.PetWander     = {
    enabled = true,
    walkSpeed = 1.0,                -- normal walk speed
    runSpeed = 3.0,                 -- speed used when it dashes over to you
    lookAhead = 2.4,                -- how far ahead (m) it senses walls (raise to turn earlier)
    wanderRadius = 15.0,            -- fallback leash from the bed when PolyZone is unavailable
    usePolyZone = true,             -- keep pets inside the property PolyZone
    zonePadding = 1.5,              -- minimum distance kept from the zone edge
    roamTime = { 6000, 11000 },     -- ms range of each free-roam stint before re-deciding
    restChance = 6,                 -- % chance each cycle to go to its bed and lie down
    catRestChance = 2,              -- cats lie down less often than other pets
    catRestTime = { 12000, 20000 }, -- but when a cat lies down it stays longer (ms)
    sitChance = 4,                  -- % chance each cycle to sit, scratch its head and stand back up
    barkChance = 5,                 -- % chance each cycle to stop and bark a couple of times (dogs only)
    runToMeChance = 6,              -- % chance each cycle to dash over to you
    restTime = { 5000, 9000 },      -- ms range it stays lying on the bed
    sitTime = { 3000, 6000 },       -- ms range it stays sitting (base pose, before/after the scratch)
    barkTime = { 2000, 4000 },      -- ms range spent barking in place
    idleTime = { 300, 1200 },       -- ms range it pauses between roams

    presenceRadius = 6.0,           -- (m) player counted as "nearby" for headtracking + bark bonus
    wakeRadius = 3.0,               -- (m) player entering this close to the bed wakes a sleeping pet early
    barkChanceNearPlayer = 4,       -- extra % chance to bark (added to barkChance) while player is within presenceRadius
}

Config.PetDogAnims   = {
    kennel = {
        sleep = {
            { dict = 'creatures@%s@amb@sleep_in_kennel@',         clip = 'sleep_in_kennel' },
            { dict = 'creatures@rottweiler@amb@sleep_in_kennel@', clip = 'sleep_in_kennel' },
        },
        exit = {
            { dict = 'creatures@%s@amb@sleep_in_kennel@',         clip = 'exit_kennel' },
            { dict = 'creatures@rottweiler@amb@sleep_in_kennel@', clip = 'exit_kennel' },
        },
    },
    -- Standing bark idle, played in place while roaming.
    bark   = {
        { dict = 'creatures@%s@amb@world_dog_barking@idle_a',         clip = 'idle_a' },
        { dict = 'creatures@rottweiler@amb@world_dog_barking@idle_a', clip = 'idle_a' },
    },
    -- Sit → scratch its head → stand back up sequence.
    sit    = {
        enter = {
            { dict = 'creatures@%s@amb@world_dog_sitting@enter',         clip = 'enter' },
            { dict = 'creatures@rottweiler@amb@world_dog_sitting@enter', clip = 'enter' },
        },
        base = {
            { dict = 'creatures@%s@amb@world_dog_sitting@base',         clip = 'base' },
            { dict = 'creatures@rottweiler@amb@world_dog_sitting@base', clip = 'base' },
        },
        scratch = {
            { dict = 'creatures@%s@amb@world_dog_sitting@idle_a',         clip = 'idle_a' },
            { dict = 'creatures@rottweiler@amb@world_dog_sitting@idle_a', clip = 'idle_a' },
        },
        exit = {
            { dict = 'creatures@%s@amb@world_dog_sitting@exit',         clip = 'exit' },
            { dict = 'creatures@rottweiler@amb@world_dog_sitting@exit', clip = 'exit' },
        },
    },
}

-- Cat ambient animations. Cats have no exit clip for the ground-sleep pose, so waking up simply
-- clears the task (matches the base game: there is no "get up" animation to chain into).
Config.PetCatAnims   = {
    sleep = {
        { dict = 'amb@lo_res_idles@', clip = 'creatures_world_cat_ground_sleep_lo_res_base' },
    },
}

-- Petting — walk up to your pet and press E to caress it (raises happiness).
Config.PetPet        = {
    distance = 1.8,
    duration = 4500,
    xpReward = 10,
    facingAngle = 100.0, -- (deg) the pet must be turned towards the player within this angle for the prompt to show

    useChopStylePetting = true,
    chopStyleAnim = {
        dict = 'anim@scripted@player@fix_chop_petting@male@',
        dictHeeled = 'anim@scripted@player@fix_chop_petting@heeled@',
        playerClip = 'petting',
        playerFacial = 'petting_facial',
        petClip = 'petting_chop',
        petFacial = 'petting_chop_facial',
        petOffset = 1.0,
    },

    -- Species-specific petting animations. Falls back to `default` when missing.
    anims = {
        default = {
            player = { dict = 'amb@world_human_gardener@female@idle_a', clip = 'idle_a' },
        },
        dog = {
            player = { dict = 'missheistdockssetup1@on_stretcher@look_around', clip = 'look_around' },
            pet = { dict = 'creatures@retriever@amb@world_dog_sitting@base', clip = 'base' },
        },
        cat = {
            player = { dict = 'amb@medic@standing@kneel@idle_a', clip = 'idle_a' },
            pet = { dict = 'creatures@cat@amb@world_cat_sleeping_ground@base', clip = 'base' },
        },
        rabbit = {
            player = { dict = 'amb@medic@standing@kneel@idle_a', clip = 'idle_a' },
        },
        pig = {
            player = { dict = 'amb@world_human_gardener@female@idle_a', clip = 'idle_a' },
        },
    },
    highLevelAnim = {
        minLevel = 5,
        player = { dict = 'mini@strip_club@idles@bouncer@base', clip = 'base' },
    },
}

-- Food & Water Bowls — using pet_food / pet_water outside drops a bowl; the pet eats/drinks and it then disappears.
Config.PetFood       = {
    runSpeed       = 3.0,            -- speed the pet runs to the bowl
    sitOffset      = 0.7,            -- how far IN FRONT of the bowl the pet stops (not on top)
    eatDistance    = 0.6,            -- arrival tolerance to the spot
    eatTime        = { 5000, 8000 }, -- ms range it spends eating/drinking
    -- A bowl can only be given when that need is at/below `threshold`; eating/drinking refills it to 100.
    food           = { item = 'pet_food', model = 'prop_cs_bowl_01b', stat = 'hunger', threshold = 95 },
    water          = { item = 'pet_water', model = 'v_res_mbowl', stat = 'thirst', threshold = 95 },
    menuBowlOffset = vec3(0.55, 0.0, 0.0), -- bowl offset from pet bed when feeding via pet menu
}

-- Pet Needs — needs decay over time; petting raises happiness, food/water raise the rest.
Config.PetStats      = {
    enabled = true,
    interval = 5,
    decay = { hunger = { 2, 6 }, thirst = { 3, 7 }, happiness = { 1, 5 } },
    petHappiness = 15,
    startStats = { 50, 100 },
    survivalXp = 2, -- XP gained each decay tick while the pet is alive and fed
    xpRewards = { caress = 10, food = 15, water = 10, play = 25 },
}

-- Pet Levels & XP
Config.PetLevels     = {
    xpPerLevel = { 0, 50, 150, 300, 500, 750, 1100, 1500, 2000, 2800 },
    speedBonus = 0.05,     -- +5% walk/run speed per level above 1
    decayReduction = 0.03, -- -3% need decay per level above 1
}

-- Play Fetch — press G near your dog to throw a ball; the pet fetches it and returns.
Config.PetPlay       = {
    enabled = true,
    distance = 2.0,
    throwTimeout = 15000, -- ms to throw before auto-cancel
    keepBallSeconds = 30, -- dropped ball auto-delete (0 = keep until next play/despawn)
    cooldown = 15,
    xpReward = 25,
    happinessReward = 20,
    species = { dog = true },
    mouthBone = 'SKEL_Head', -- bone the ball attaches to while carried
    mouthOffset = vec3(0.220, 0.000, -0.050),
    mouthRot = vec3(0.0, 0.0, 0.0),
    pickupAnim = { dict = 'creatures@retriever@amb@world_dog_sitting@base', clip = 'base' },
    dropAnim = { dict = 'creatures@retriever@amb@world_dog_sitting@idle_a', clip = 'idle_a' },
}

-- Pet Mood — derived from hunger/thirst/happiness; affects wander behaviour on the client.
Config.PetMood       = {
    ecstatic = { happiness = 90, hunger = 70, thirst = 70 },
    happy = { happiness = 60, hunger = 40, thirst = 40 },
    neutral = { happiness = 30 },
    sad = { happiness = 20, hunger = 20, thirst = 20 },
    criticalHunger = 0,
    criticalThirst = 0,
    walkSpeedMult = { ecstatic = 1.3, sad = 0.75, critical = 0.0 },
    runToMeMult = { ecstatic = 2.0, sad = 0.0, critical = 0.0 },
    restMult = { sad = 3.0, critical = 999.0 },
}

-- Pet Death — if hunger OR thirst hits 0 a grace timer starts; the pet dies if not fed in time.
-- The pet is not deleted on death: it collapses in place playing a death animation and stays there
-- (as a body to bury) until an owner/manager buries it, which frees up the bed for a new pet.
Config.PetDeath      = {
    enabled = true,
    gracePeriod = 60,   -- minutes after hunger/thirst reaches 0
    notification = true,
    buryDistance = 1.6, -- how close (m) to the body to show the "bury" prompt
}

-- Death animations per species, tried in order until one loads AND actually contains the clip
-- (verified via GetAnimDuration). Dogs randomly pick dead_left/dead_right; cats/pigs likewise.
-- Rabbits have no dedicated death clip in the base game, so they ragdoll instead.
Config.PetDeathAnims = {
    dog = {
        clips = { 'dead_left', 'dead_right' },
        dicts = { 'creatures@%s@move', 'creatures@rottweiler@move' },
    },
    cat = {
        clips = { 'dead_left' },
        dicts = { 'creatures@cat@move' },
    },
    pig = {
        clips = { 'dead_left', 'dead_right' },
        dicts = { 'creatures@pig@move' },
    },
    rabbit = {
        ragdoll = true,
    },
}

-- Pet Mess (poop / pee / litter tray) — the pet sometimes leaves a mess you clean like normal junk
-- (requires Config.Cleaning). Cats/rabbits use a litter tray instead if qs_custom_tray is placed.
Config.PetPoop       = {
    enabled = true,
    chance = 6,                                  -- % chance each cycle the pet relieves itself
    poopShare = 50,                              -- of that, % it's poop (the rest is pee)
    cooldown = 45,                               -- min seconds between any mess per house
    poopModel = 'qs_custom_poop',                -- poop prop
    urineModel = 'qs_custom_urine',              -- pee prop
    trayModel = 'qs_custom_tray',                -- litter tray furniture model
    traySpecies = { cat = true, rabbit = true }, -- which species use the tray
    maxMess = 6,                                 -- max uncleaned messes lying around a property
    trayMaxFill = 5,                             -- tray uses before it's full (then the pet goes on the floor)
    trayCleanDistance = 1.8,                     -- how close (m) to empty the litter tray
    trayFindDistance = 40.0,                     -- max distance (m) the pet will look for its tray
    trayOffset = vec3(0.0, 0.0, 0.04),           -- pet anchor inside the litter tray (local offset)
    cleanDistance = 1.6,                         -- how close (m) to clean a mess left on the floor
    cleanDuration = 3000,                        -- ms spent cleaning one mess
    drawDistance = 40.0,                         -- spawn mess props within this distance (m)

    trayAnims = {
        cat = {
            enter  = { { dict = 'creatures@cat@amb@world_cat_sleeping_ground@enter', clip = 'enter' } },
            loop   = { { dict = 'creatures@cat@amb@world_cat_sleeping_ground@base', clip = 'base' } },
            exit   = { { dict = 'creatures@cat@amb@world_cat_sleeping_ground@exit', clip = 'exit' } },
            loopMs = 3800,
        },
        rabbit = {
            loop = { { dict = 'creatures@rabbit@move', clip = 'idle' } },
            loopMs = 3200,
        },
        default = {
            loopMs = 3500,
        },
    },

    -- Floor mess animations (no tray / tray full). Dogs get the real pee/dump move set.
    floorAnims = {
        dog = {
            pee = {
                enter = {
                    { dict = 'creatures@%s@move',         clip = 'pee_left_enter' },
                    { dict = 'creatures@rottweiler@move', clip = 'pee_left_enter' },
                },
                loop = {
                    { dict = 'creatures@%s@move',         clip = 'pee_left_idle' },
                    { dict = 'creatures@rottweiler@move', clip = 'pee_left_idle' },
                },
                exit = {
                    { dict = 'creatures@%s@move',         clip = 'pee_left_exit' },
                    { dict = 'creatures@rottweiler@move', clip = 'pee_left_exit' },
                },
                loopMs = 3200,
            },
            peeRight = {
                enter = {
                    { dict = 'creatures@%s@move',         clip = 'pee_right_enter' },
                    { dict = 'creatures@rottweiler@move', clip = 'pee_right_enter' },
                },
                loop = {
                    { dict = 'creatures@%s@move',         clip = 'pee_right_idle' },
                    { dict = 'creatures@rottweiler@move', clip = 'pee_right_idle' },
                },
                exit = {
                    { dict = 'creatures@%s@move',         clip = 'pee_right_exit' },
                    { dict = 'creatures@rottweiler@move', clip = 'pee_right_exit' },
                },
                loopMs = 3200,
            },
            poop = {
                enter = {
                    { dict = 'creatures@%s@move',         clip = 'dump_enter' },
                    { dict = 'creatures@rottweiler@move', clip = 'dump_enter' },
                },
                loop = {
                    { dict = 'creatures@%s@move',         clip = 'dump_loop' },
                    { dict = 'creatures@rottweiler@move', clip = 'dump_loop' },
                },
                exit = {
                    { dict = 'creatures@%s@move',         clip = 'dump_exit' },
                    { dict = 'creatures@rottweiler@move', clip = 'dump_exit' },
                },
                loopMs = 4000,
            },
        },
        cat = {
            pee = {
                enter  = { { dict = 'creatures@cat@amb@world_cat_sleeping_ground@enter', clip = 'enter' } },
                loop   = { { dict = 'creatures@cat@amb@world_cat_sleeping_ground@base', clip = 'base' } },
                exit   = { { dict = 'creatures@cat@amb@world_cat_sleeping_ground@exit', clip = 'exit' } },
                loopMs = 3200,
            },
            poop = {
                enter  = { { dict = 'creatures@cat@amb@world_cat_sleeping_ground@enter', clip = 'enter' } },
                loop   = { { dict = 'creatures@cat@amb@world_cat_sleeping_ground@base', clip = 'base' } },
                exit   = { { dict = 'creatures@cat@amb@world_cat_sleeping_ground@exit', clip = 'exit' } },
                loopMs = 3800,
            },
        },
    },
}
