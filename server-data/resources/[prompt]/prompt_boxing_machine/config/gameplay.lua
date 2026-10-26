Config.Gameplay = {
    punchCooldownMs = 1500,             -- server-enforced minimum between punches

    -- The circle minigame: selector sweeps the ring, hit E as close to the gold arc as
    -- you can. Each level is faster with a smaller arc; passing one unlocks the next.
    minigame = {
        levels = {
            { speed = 234.0, arc = 42.0 },   -- level 1: sweep speed (deg/s), arc size (deg)
            { speed = 390.0, arc = 32.0 },   -- level 2
            { speed = 460.0, arc = 12.0 },   -- level 3: nearly impossible to hit perfectly
        },
        graceMs = 250,                       -- inputs ignored right after opening (E carry-over)
        maxRevolutions = 3,                  -- AFK: auto-miss after this many full sweeps

        -- Every circle counts: the final score blends the closeness of ALL your hits,
        -- weighted per level (later circles matter more). With these weights,
        -- 30% / 30% / 90% lands at 60% of the band — a lucky last hit can't carry
        -- two sloppy ones. The bonus circle is scored on its own hit alone.
        levelWeights = { 1.0, 1.5, 2.5 },

        -- Secret bonus round: hitting ALL three arcs at >= threshold closeness opens a
        -- 4th circle. Missing it keeps the level-3 score; hitting it scores l4hit.
        bonus = { speed = 560.0, arc = 8.0, threshold = 0.98 },
    },

    -- How far you got picks the punch tier; how close you hit picks the score in the band.
    scoring = {
        l1miss = { tier = 'light',  min = 800,  max = 2000  },  -- missed the first arc
        l2miss = { tier = 'light',  min = 2000, max = 4000  },  -- passed 1, missed on 2
        l3miss = { tier = 'medium', min = 4000, max = 7000  },  -- reached 3, missed the arc
        l3hit  = { tier = 'high',   min = 7000, max = 10000 },  -- hit the tiny arc; 10000 = pixel-perfect
        l4hit  = { tier = 'high',   min = 10000, max = 12000 }, -- the secret bonus circle
    },

    idleRollChance   = 0.10,            -- chance per idle cycle to play the move-around idle
    -- Attract voice: the machine goads you while you stand there without punching.
    idleVoice        = { firstMs = 1200, repeatMs = 16000 },
    scoreCountup     = { min = 5.0, max = 10.0 },  -- seconds the screen rolls the score up (weak → strong hit)

    -- Arcade ticker while the score rolls up: one click per equal slice of the score, so
    -- it machine-guns at the start and slows with the number. Vanilla sound, no assets.
    scoreTick = {
        enabled = true,
        set     = 'dlc_vw_table_games_frontend_sounds',
        sound   = 'DLC_VW_BET_SCROLL',
        count   = 30,        -- clicks across the whole roll-up
        range   = 15.0,      -- only tick for players this close to the cabinet
    },

    -- Cinematic camera during the punch + score roll (doer only).
    -- Offsets are cabinet-local: front of the machine is -Y; flip the x signs to mirror.
    cinematic = {
        enabled = true,
        punchCam      = vec3(2.10, -4.00, 1.85),   -- over-the-shoulder, ped left / machine right
        punchLookAt   = vec3(0.0, -0.30, 1.55),    -- the bag
        punchFov      = 55.0,
        screenCamFrom = vec3(0.85, -1.90, 1.50),   -- roll-up dolly start
        screenCamTo   = vec3(0.50, -1.38, 1.35),   -- … slow push-in toward the screen
        screenLookAt  = vec3(0.0, 0.12, 1.24),     -- screen centre
        screenFov     = 40.0,
        shake = { light = 0.10, medium = 0.18, high = 0.30 },  -- impact shake per tier
    },

    sessionTimeout = 90,   -- seconds without input before the machine frees itself
}

-- ── Replace the built-in minigame ────────────────────────────────────────────
-- Define this to swap the circle game for your own. Must return:
--   outcome  'l1miss'|'l2miss'|'l3miss'|'l3hit'|'l4hit'  (a Config.Gameplay.scoring key)
--   frac     0.0..1.0 closeness inside that band
-- Return nil to cancel the punch.
-- function CustomMinigame(machineId)
--     return 'l3hit', 0.9
-- end
