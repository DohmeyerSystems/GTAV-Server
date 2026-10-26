-- TRAINING - range / killhouse / team modes. (OPEN config) debug + showcase are GLOBAL.
Config.Training = {}

-- State bag key prefix for all training state
Config.Training.StateBagKey = 'mrpd_training'

-- Entity sets on the MLO
Config.Training.EntitySets = {
    team = 'team_train',
    solo = 'solo_train',
}

-- Instructor access (range/killhouse instructor panel + commands).
-- Access = jobs + minGrade (PRIMARY) OR the ace (bypass) OR global showcase.
-- Jobs default to Config.access.jobs (the police departments) — set here only to override:
--   jobs = { 'police', 'lspd' }   (list)   or   job = 'police'   (single).
-- minGrade defaults to 0 (ANY officer instructs — works on every grade ladder). Raise it to
-- restrict to supervisors; the right number depends on the server's own police grade ladder.
Config.Training.InstructorAccess = {
    minGrade = 0,                             -- 0 = any officer; raise per your grade ladder
    ace      = 'mrpd.training.instructor',    -- optional bypass (admins / standalone, no-framework)
}

-- DUI Scoreboard config (texture replacement on arena screen props)
Config.Training.Scoreboard = {
    url       = 'modules/training/html/scoreboard.html',
    width     = 512,
    height    = 256,
    txdName   = 'prompt_mrpd_train_sb_txd',
    texName   = 'prompt_mrpd_train_sb_tex',
    origTxd   = 'd1n_mrpd_garage_txd_03',
    origTex   = 'script_rt_scorescreen',
}

-- DUI Command Center config (interactive instructor panel on desk screen)
Config.Training.CommandScreen = {
    url       = 'modules/training/html/instructor.html',
    width     = 1920,
    height    = 1080,
    fov       = 30.0,
    txdName   = 'prompt_mrpd_train_cc_txd',
    texName   = 'prompt_mrpd_train_cc_tex',
    origTxd   = 'd1n_mrpd_garage_txd_02',
    origTex   = 'script_rt_tvscreen',
}

-- 3D screen corners for cursor→DUI ray mapping (measure with /traincam)
Config.Training.ScreenCorners = {
    tl = vector3(430.1042, -998.6943, 23.8520),
    tr = vector3(430.1047, -999.0334, 23.8522),
    bl = vector3(430.1098, -998.6945, 23.6497),
}

-- Instructor control panel (ox_target on the desk control center prop)
Config.Training.InstructorPanel = {
    model  = `prompt_mrpd_training_desk_coltrol_center`,
}

-- Entity set interior coords (for enabling/disabling team_train / solo_train)
Config.Training.InteriorCoords = vector3(449.8008, -988.727051, 26.10148)

-- Team zones (polygon) — walk in = join team, also used for random spawn
-- points: vec3 list (walk perimeter corners), thickness: vertical height
-- heading: direction players face when spawning
Config.Training.TeamZones = {
    red = {
        heading = 165.0,
        thickness = 4.0,
        points = {
            vec3(412.0476, -1006.3374, 17.1029),
            vec3(427.4935, -1006.3798, 17.1029),
            vec3(427.4962, -1005.0819, 17.1091),
            vec3(430.6892, -1005.0819, 17.1056),
            vec3(430.6885, -997.8718, 17.1029),
            vec3(412.0064, -997.8679, 17.1036),
        },
    },
    blue = {
        heading = 345.0,
        thickness = 4.0,
        points = {
            vec3(412.0218, -1006.3802, 17.1029),
            vec3(427.4953, -1006.3757, 17.1029),
            vec3(427.4955, -1005.2308, 17.1029),
            vec3(430.6916, -1005.2316, 17.1040),
            vec3(430.6908, -1017.0990, 17.1029),
            vec3(412.0047, -1017.1016, 17.1044),
        },
    },
}

-- Scoreboard DUI visibility zone (derived from room corners)
Config.Training.ScoreboardZone = {
    coords   = vector3(419.506, -1007.955, 22.0),
    size     = vector3(24.302, 26.373, 16.0),
    rotation = 0.0,
}

-- Weapon presets: hash, ammo count
Config.Training.WeaponPresets = {
    pistols  = { hash = `WEAPON_COMBATPISTOL`,  ammo = 36  },
    smgs     = { hash = `WEAPON_SMG`,            ammo = 60  },
    rifles   = { hash = `WEAPON_CARBINERIFLE`,   ammo = 120 },
    shotguns = { hash = `WEAPON_PUMPSHOTGUN`,    ammo = 32  },
}

-- Weapon selector props (physical models in the killhouse area)
Config.Training.WeaponSelectorModels = {
    { model = `prompt_w_pi_combatpistol`,  preset = 'pistols',  label = 'Combat Pistol' },
    { model = `prompt_w_sb_smg`,           preset = 'smgs',     label = 'SMG' },
    { model = `prompt_w_ar_carbinerifle`,  preset = 'rifles',   label = 'Carbine Rifle' },
    { model = `prompt_w_sg_pumpshotgun`,   preset = 'shotguns', label = 'Pump Shotgun' },
}

-- Weapon item map — weapon hash → inventory item name. Used by the built-in
-- ox_inventory adapter AND the custom example below (ox_inventory's stock weapon
-- items already use these names). Add an entry for every weapon your presets give.
local TRAINING_WEAPON_ITEMS = {
    [`WEAPON_COMBATPISTOL`] = 'WEAPON_COMBATPISTOL',
    [`WEAPON_SMG`]          = 'WEAPON_SMG',
    [`WEAPON_CARBINERIFLE`] = 'WEAPON_CARBINERIFLE',
    [`WEAPON_PUMPSHOTGUN`]  = 'WEAPON_PUMPSHOTGUN',
    [`WEAPON_SNIPERRIFLE`]  = 'WEAPON_SNIPERRIFLE',
}

-- ── Weapon provider (Config.Weapons) ─────────────────────────────────────────
-- HOW your stack hands out training weapons — used by BOTH the range stalls and the
-- CQB/killhouse team match. This is a PROVIDER (like Notify / Framework), NOT a gate:
-- it decides *how* a weapon is delivered, not *who* may train (that's Config.access +
-- the Hooks service). context is one of: 'range', 'killhouse', 'team'.
-- (Armor is always applied natively and is not routed through the provider.)
--
-- provider = 'auto' (default) picks, in order:
--   1. your custom give/remove callbacks below, if custom = true
--   2. the built-in ox_inventory adapter (bridge/weapons.lua), if ox_inventory is running
--   3. native loadout (client GiveWeaponToPed) otherwise
-- Or force one: 'ox_inventory' | 'custom' | 'loadout'.
--
-- ox_inventory servers need NO custom code: the built-in adapter gives items
-- flagged mrpd_training = true, removes exactly those on stall/killhouse/match
-- exit, blocks moving them into stashes/trunks/drops/other players, and sweeps
-- leftovers on disconnect and before every give.
Config.Weapons = {
    provider = 'auto',
    items    = TRAINING_WEAPON_ITEMS,   -- used by the ox_inventory adapter

    custom = false,  -- true = deliver via the give/remove callbacks below (other inventories)

    -- Example bodies for provider = 'custom' (adapt the exports for your inventory).
    give = function(src, weaponHash, ammo, context)
        local item = TRAINING_WEAPON_ITEMS[weaponHash]
        if not item then return end
        -- Flag the copy so remove() only ever strips the training weapon, never an
        -- officer's real duty weapon of the same type.
        exports.ox_inventory:AddItem(src, item, 1, { ammo = ammo, mrpd_training = true })
    end,

    remove = function(src, context)
        -- NOTE: ox_inventory's RemoveItem matches metadata EXACTLY (and ox adds
        -- serial/durability to every weapon), so passing { mrpd_training = true }
        -- as the metadata arg matches nothing. Check the flag per slot instead
        -- and remove by slot number. (Pattern contributed by a customer — thanks!)
        for _, item in pairs(TRAINING_WEAPON_ITEMS) do
            local slots = exports.ox_inventory:Search(src, 'slots', item)
            if slots then
                for _, slotData in pairs(slots) do
                    local meta = slotData.metadata
                    if meta and meta.mrpd_training == true then
                        exports.ox_inventory:RemoveItem(src, item, 1, nil, slotData.slot)
                    end
                end
            end
        end
    end,
}

-- Default game configuration (instructor can change via NUI)
Config.Training.Defaults = {
    training     = 'team',
    gameType     = 'elim',
    autoStart    = false,
    minPlayers   = 2,
    scoreLimit   = 25,
    timeLimit    = 600,
    respawnDelay = 3,
    roundsToWin  = 6,
    roundTimer   = 120,
    freezeTime   = 5,
    friendlyFire = false,
    weaponMode   = 'standard',
    preset       = 'rifles',
    armor        = true,
    allowMidGameJoin = true,  -- players may join a match already in progress (toggle in instructor DUI)
}

-- Health threshold: when ped health drops to this, player is "downed"
Config.Training.DownedHealthThreshold = 120

-- Headshots (critical hits) and CQB. MRPD turns them OFF for the duration of a match so
-- a fight isn't decided by one lucky shot, then restores THIS value when the player
-- leaves. true = GTA default (headshots on).
-- Set false if your server disables headshots globally (e.g. qbx_smallresources'
-- SetPedSuffersCriticalHits(ped, false)): the game has no getter for that flag, so MRPD
-- cannot read your setting — it can only hand back what you put here.
Config.Training.CriticalHitsOnExit = true

-- CQB (team) death/down callback (Config.Training.Callbacks — a PROVIDER callback, NOT the
-- Hooks gate service). onDowned overrides what happens to a downed player's BODY.
-- It receives (ped, ctx, default): call default() to run the built-in behaviour
-- (resurrect-if-dead + invincible + prone). ctx = { wasDead, killerSrc, team, gameType }.
-- Match scoring and server-driven respawn/elimination are unaffected. Runs CLIENT-side.
-- Leave onDowned = nil to keep the built-in behaviour.
--
-- Example — keep the built-in down, but stop your ambulance/EMS from racing it (it sees the
-- pinned/low-HP player and dispatches). Uncomment and adapt the state key / export to yours:
--
-- Config.Training.Callbacks = {
--     onDowned = function(ped, ctx, default)
--         default()  -- keep the built-in resurrect/invincible/prone
--         -- then tell your medical resource this is not a real death:
--         -- LocalPlayer.state:set('isDead', false, true)
--         -- LocalPlayer.state:set('inLaststand', false, true)
--         -- exports.wasabi_ambulance:setDeathStatus(false)
--         -- TriggerServerEvent('hospital:server:SetDeathStatus', false)
--     end,
-- }
--
-- onExit fires ONCE when a player leaves CQB — match ended, match stopped, removed from
-- the roster, or the resource stopped — right after MRPD has handed the ped back
-- (relationship group + CriticalHitsOnExit above). ctx = { reason, team }, where reason
-- is 'matchEnd' | 'matchStop' | 'left' | 'stop'. Runs CLIENT-side, pcall'd: an error in
-- here is logged and ignored, never breaks the exit.
-- Use it to resync a medical resource: if a player takes enough damage to really die in
-- the arena, MRPD cancels that death so the match can continue, and your ambulance
-- script — which already saw it — needs telling.
--
-- Config.Training.Callbacks = {
--     onExit = function(ped, ctx)
--         -- exports.wasabi_ambulance:setDeathStatus(false)
--         -- TriggerServerEvent('hospital:server:SetDeathStatus', false)
--     end,
-- }
Config.Training.Callbacks = {
    onDowned = nil, -- function(ped, ctx, default) ... end
    onExit   = nil, -- function(ped, ctx) ... end
}

-- Max players per team
Config.Training.MaxPlayersPerTeam = 10

-- Team auto-removal: if a player leaves the arena (outside BOTH team zones) for
-- LeaveGrace seconds, they're removed from their team so they aren't teleported back
-- each round. Pushing into the enemy half still counts as being in the arena.
-- Set LeaveRemoval = false to disable.
Config.Training.LeaveRemoval = true
Config.Training.LeaveGrace   = 10

-- Killhouse target dummy model hash (discovered via /trainhit raycast)
Config.Training.KillhouseTargetModel = 0x96A03DB7

-- Total target dummies in the solo_train entity set (set via /traincount)
Config.Training.KillhouseTargetCount = 17

-- ══════════════════════════════════════════════════════════════════════
-- SHOOTING RANGE
-- ══════════════════════════════════════════════════════════════════════

-- Range area polygon zone (entire shooting range room)
Config.Training.RangeZone = {
    thickness = 4.0,
    points = {
        vec3(431.4444, -1022.4304, 18.9469),
        vec3(435.4725, -1022.3126, 18.9469),
        vec3(435.5373, -1019.2836, 18.9469),
        vec3(444.3977, -1017.9521, 18.9545),
        vec3(443.4596, -1040.8900, 18.4508),
        vec3(426.7173, -1040.9056, 18.4584),
        vec3(426.8383, -1027.2283, 18.4508),
    },
}

-- Monitor DUI (512x512 on monitor prop — shows officer info on zone enter)
Config.Training.RangeMonitorScreen = {
    url       = 'modules/training/html/range-monitor.html',
    width     = 512,
    height    = 512,
    txdName   = 'prompt_mrpd_range_mon_txd',
    texName   = 'prompt_mrpd_range_mon_tex',
    origTxd   = 'prompt_mrpd_shootingr_prop_monitor_01a',
    origTex   = 'script_rt_shooting_range',
}

-- Monitor prop model (ox_target for lookup control mode)
Config.Training.RangeMonitorProp = `prompt_mrpd_shootingr_prop_monitor_01a`

-- 3D screen corners for cursor→DUI ray mapping on the monitor (measure with /rangebuild)
Config.Training.RangeMonitorCorners = {
    tl = vector3(432.0537, -1021.7421, 20.2436),
    tr = vector3(432.5152, -1021.8213, 20.2466),
    bl = vector3(432.0494, -1021.7702, 19.9062),
}

-- Fallback camera for monitor control mode
Config.Training.RangeMonitorCam = {
    pos     = vector3(0.0, 0.0, 0.0),
    pitch   = 0.0,
    heading = 0.0,
    fov     = 30.0,
}

-- Lookup DUI (created on-demand when entering control mode on the monitor)
Config.Training.RangeLookup = {
    url     = 'modules/training/html/range-lookup.html',
    width   = 1024,
    height  = 1024,
    txdName = 'prompt_mrpd_range_lk_txd',
    texName = 'prompt_mrpd_range_lk_tex',
}

-- Leaderboard DUI (1024x512 on arena screen props — global leaderboard + personal stats)
Config.Training.RangeLeaderboardScreen = {
    url       = 'modules/training/html/range-leaderboard.html',
    width     = 1024,
    height    = 512,
    txdName   = 'prompt_mrpd_range_lb_txd',
    texName   = 'prompt_mrpd_range_lb_tex',
    origTxd   = 'prompt_mrpd_shooting_scoretv_vw_prop_vw_cinema_tv_01',
    origTex   = 'script_rt_scorescreen',
}

-- Target prop model
Config.Training.RangeTargetModel = `prompt_mrpd_prop_range_target_01`

-- Max drill time in seconds (auto-end if exceeded)
Config.Training.RangeMaxDrillTime = 120

-- Shooting stalls (box zones)
Config.Training.RangeStalls = {
    { coords = vector3(440.6742, -1030.1165, 18.4593), size = vector3(1.25, 1.25, 2.00), rotation = 195.0 },
    { coords = vector3(438.8250, -1030.1431, 18.4593), size = vector3(1.25, 1.25, 2.00), rotation = 170.9 },
    { coords = vector3(436.9507, -1030.1254, 18.4593), size = vector3(1.25, 1.25, 2.00), rotation = 164.1 },
    { coords = vector3(435.0858, -1030.1750, 18.4593), size = vector3(1.25, 1.25, 2.00), rotation = 158.9 },
    { coords = vector3(433.2373, -1030.1449, 18.4593), size = vector3(1.25, 1.25, 2.00), rotation = 160.8 },
    { coords = vector3(431.3686, -1030.1324, 18.4593), size = vector3(1.25, 1.25, 2.00), rotation = 167.3 },
    { coords = vector3(429.5164, -1030.1013, 18.4593), size = vector3(1.25, 1.25, 2.00), rotation = 176.4 },
    { coords = vector3(427.6619, -1030.1263, 18.4593), size = vector3(1.25, 1.25, 2.00), rotation = 173.2 },
}

-- Target spawn positions (prop_range_target_01, one per stall)
-- wallY = far position (against wall), closeY = near player position
-- Targets will move along Y axis between these two values
Config.Training.RangeTargetWallY  = -1040.733
Config.Training.RangeTargetCloseY = -1030.650
Config.Training.RangeTargetZ      = 20.631
Config.Training.RangeTargetPoints = {
    { x = 440.679, rotation = 0.0 },
    { x = 438.815, rotation = 0.0 },
    { x = 436.949, rotation = 0.0 },
    { x = 435.096, rotation = 0.0 },
    { x = 433.237, rotation = 0.0 },
    { x = 431.369, rotation = 0.0 },
    { x = 429.516, rotation = 0.0 },
    { x = 427.662, rotation = 0.0 },
}

-- Range target count per run
Config.Training.RangeTargetsPerRun = 20

-- Range weapon presets (separate from killhouse — includes sniper)
Config.Training.RangeWeaponPresets = {
    pistols  = { hash = `WEAPON_COMBATPISTOL`,  ammo = 60,  label = 'Combat Pistol' },
    rifles   = { hash = `WEAPON_CARBINERIFLE`,   ammo = 200, label = 'Carbine Rifle' },
    shotguns = { hash = `WEAPON_PUMPSHOTGUN`,    ammo = 40,  label = 'Pump Shotgun' },
    snipers  = { hash = `WEAPON_SNIPERRIFLE`,    ammo = 30,  label = 'Sniper Rifle', targets = 12, targetDelay = 2000 },
}

-- Range weapon selector props (physical gun models in range area)
-- Each entry has its own hash/ammo so different props can give different guns
-- 'preset' determines which leaderboard column the score goes to
Config.Training.RangeWeaponModels = {
    { model = `prompt_w_pi_combatpistol`,  preset = 'pistols',  label = 'Combat Pistol',  hash = `WEAPON_COMBATPISTOL`, ammo = 60  },
    { model = `prompt_w_ar_carbinerifle`,  preset = 'rifles',   label = 'Carbine Rifle',  hash = `WEAPON_CARBINERIFLE`, ammo = 200 },
    { model = `prompt_w_sb_smg`,           preset = 'rifles',   label = 'SMG',             hash = `WEAPON_SMG`,          ammo = 200 },
    { model = `prompt_w_sg_pumpshotgun`,   preset = 'shotguns', label = 'Pump Shotgun',    hash = `WEAPON_PUMPSHOTGUN`,  ammo = 40  },
    { model = `prompt_w_sr_sniperrifle`,   preset = 'snipers',  label = 'Sniper Rifle',    hash = `WEAPON_SNIPERRIFLE`,  ammo = 30  },
}

-- Audio files for range mini-game (client-side playback)
Config.Training.RangeAudio = {
    targetSpawn = 'modules/training/audio/target_spawn.mp3',
    targetHit   = 'modules/training/audio/target_hit.mp3',
}

-- ══════════════════════════════════════════════════════════════════════
-- KILLHOUSE
-- ══════════════════════════════════════════════════════════════════════

-- Killhouse zone (polygon) — entering starts killhouse mode
Config.Training.KillhouseZone = {
    thickness = 4.0,
    points = {
        vec3(414.6328, -1017.3747, 17.1052),
        vec3(414.6353, -1013.7198, 17.1029),
        vec3(420.9125, -1013.7187, 17.1033),
        vec3(420.8911, -1011.5102, 17.1029),
        vec3(416.0149, -1011.6669, 17.1029),
        vec3(416.0238, -1003.6490, 17.1048),
        vec3(419.9586, -1003.5464, 17.1029),
        vec3(419.9527, -1001.1230, 17.1088),
        vec3(414.6348, -1001.1210, 17.1029),
        vec3(414.6332, -997.4641, 17.1029),
        vec3(429.1533, -997.4644, 17.1029),
        vec3(429.2129, -1002.5486, 17.1029),
        vec3(430.2112, -1002.5586, 17.1029),
        vec3(430.2131, -1005.6567, 17.1029),
        vec3(430.4484, -1006.5433, 17.1029),
        vec3(430.4520, -1015.9767, 17.1029),
        vec3(427.6915, -1015.9900, 17.1029),
        vec3(427.6910, -1017.0800, 17.1047),
        vec3(414.6335, -1017.3795, 17.1112),
    },
}
