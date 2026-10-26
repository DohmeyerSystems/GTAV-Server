Config = {}

-- Debug
Config.Debug = false

-- Framework: 'auto' | 'qbcore' | 'qbox' | 'esx' | 'standalone'
Config.Framework = 'auto'

-- Targeting system: 'auto' | 'ox' | 'qb'
--   auto: use ox_target if running, otherwise qb-target. (qtarget/bt-target = 'ox')
Config.Target = 'auto'

-- Language: 'en', 'es', 'fr', 'de', 'ru', 'pt', 'zh', 'ko', ...
-- Loads strings from localization/<code>.lua. Set to 'custom' to use Config.Locale
-- directly (overrides below). Inline fallback keys live at the bottom of this file.
Config.language = 'en'

-- Money type: 'cash' | 'bank'
Config.MoneyType = 'cash'

-- Currency mode: 'auto' | 'money' | 'casino_chips'
--   auto:         if ovr_casino_prompt is running, MIRROR the casino's live currency
--                 (its chips item, or its cash/bank fallback). Else framework cash/bank.
--                 Else free play. Recommended.
--   money:        always framework cash/bank — cash-only poker, even alongside the casino
--                 (poker works fully WITHOUT the casino resource in this mode)
--   casino_chips: force the inventory chip item (uses the casino's live item name when the
--                 casino is running, otherwise Config.CasinoChipsItem below)
Config.CurrencyMode = 'auto'
-- Chip item name used ONLY when the casino isn't running. When the casino IS running, its
-- live item name (GlobalState.casinoCurrency) is used automatically so the two never drift.
Config.CasinoChipsItem = 'casino_chips'

-----------------------------------------------------------
-- Creator Permissions
-- Controls who can use /pokercreator
-----------------------------------------------------------
Config.CreatorAccess = {
    -- Set to false to let EVERYONE use /pokercreator (for testing)
    enabled = false,

    -- Permission mode: 'ace' | 'job' | 'identifier'
    --   ace:        FiveM ACE permission (add_ace group.admin prompt_poker.creator allow)
    --   job:        Framework job check (QBCore/ESX)
    --   identifier: Whitelist specific player identifiers
    mode = 'ace',

    -- ACE permission name (mode = 'ace')
    acePermission = 'prompt_poker.creator',

    -- Allowed jobs (mode = 'job') — works with QBCore and ESX
    -- Format: { jobName = minGrade } or { jobName = true } for any grade
    jobs = {
        ['police'] = 0,        -- any grade
        ['realestate'] = 0,    -- any grade
    },

    -- Allowed identifiers (mode = 'identifier')
    -- Use license:xxx, discord:xxx, or citizenid for QBCore
    identifiers = {
        -- 'license:xxxxxxxxxxxxxxxxxxxx',
    },
}

-----------------------------------------------------------
-- Game Rules (defaults — can be overridden per table)
-----------------------------------------------------------
Config.Defaults = {
    minPlayers    = 2,        -- minimum to start a hand
    maxSeats      = 8,        -- max players allowed at a table (hard cap regardless of chair count)
    smallBlind    = 25,       -- small blind amount
    bigBlind      = 50,       -- big blind amount
    buyInMin      = 500,      -- minimum buy-in
    buyInMax      = 5000,     -- maximum buy-in
    buyInStep     = 500,      -- buy-in increment (500, 1000, 1500, ...)
    betStep       = 50,       -- raise increment (50, 100, 150, ...)
    actionTimer   = 60,       -- seconds per turn
    startCountdown = 5,       -- seconds before first hand
    roundEndDisplay = 5,      -- seconds to show results
    allowRebuy    = true,     -- cash game style rebuy on bust
    freePlay      = false,    -- true = no real money needed, chips are free (fun/testing mode)
    currencyMode  = 'auto',   -- 'auto' | 'free' | 'money' | 'casino_chips' (per-table override)
}

-----------------------------------------------------------
-- Model Hashes — Tables, Chairs, Props
-----------------------------------------------------------
Config.Models = {
    -- Poker table models (runtime detection scans for these)
    tables = {
        `i45pt_ch_casino_gametable_01a`,
        `i45pt_ch_casino_gametable_01b`,
        `i45pt_ch_casino_gametable_01c`,
    },

    -- Chair models (seats detected around tables — add variants here)
    chairs = {
        `i45pt_ch_casino_officechair_01a`,
    },

    -- Chip carrier prop (visual indicator at table)
    chipCarrier = `vw_prop_vw_chip_carrier_01a`,

    -- Detection radius: how far from table center to look for chairs
    chairSearchRadius = 5.0,

    -- Built-in casino tables are identified by their KNOWN centers (Config.FixedTables).
    -- A clicked chair is assigned to the nearest listed center within this distance.
    -- Chairs sit ~1-2m from their table center, so this comfortably covers them while
    -- staying below the gap between the (closely spaced) casino tables.
    fixedTableMaxDist = 6.0,
}

-----------------------------------------------------------
-- Table Styles (for Creator — visual catalogue)
-- Each style defines a table + chair model combo
-- image: NUI image path (relative to nui/images/)
-----------------------------------------------------------
Config.TableStyles = {
    {
        id       = 'classic',
        name     = 'Classic Casino',
        desc     = 'Traditional green felt casino table with leather chairs',
        image    = 'images/table_classic.png',    -- placeholder: add your image
        table    = `i45pt_ch_casino_gametable_01a`,
        chair    = `i45pt_ch_casino_officechair_01a`,
    },
    {
        id       = 'vip',
        name     = 'VIP Lounge',
        desc     = 'Premium dark table with gold trim and executive seating',
        image    = 'images/table_vip.png',         -- placeholder: add your image
        table    = `i45pt_ch_casino_gametable_01b`,
        chair    = `i45pt_ch_casino_officechair_01a`,
    },
    {
        id       = 'highroller',
        name     = 'High Roller',
        desc     = 'Exclusive platinum table for the biggest stakes',
        image    = 'images/table_highroller.png',  -- placeholder: add your image
        table    = `i45pt_ch_casino_gametable_01c`,
        chair    = `i45pt_ch_casino_officechair_01a`,
    },
}

-----------------------------------------------------------
-- Card Prop Models — all 52 cards
-- Generated from GTA5 Casino DLC naming convention:
--   vw_prop_cas_card_{suitName}_{valueName}
-----------------------------------------------------------
Config.Suits  = { 'S', 'H', 'D', 'C' }
Config.Values = { '2','3','4','5','6','7','8','9','10','J','Q','K','A' }

-- Suit → GTA model name fragment
local _suitToModel = { S = 'spd', H = 'hrt', D = 'dia', C = 'club' }

-- Card value → GTA model name fragment
local _valueToModel = {
    ['2'] = '02', ['3'] = '03', ['4'] = '04', ['5'] = '05',
    ['6'] = '06', ['7'] = '07', ['8'] = '08', ['9'] = '09',
    ['10'] = '10', J = 'jack', Q = 'queen', K = 'king', A = 'ace',
}

--- Build full card model lookup: CardModels["S"]["A"] = hash
--- Usage: Config.CardModels[suit][value] → model hash
Config.CardModels = {}
Config.CardModelNames = {} -- string names for debugging

for _, suit in ipairs(Config.Suits) do
    Config.CardModels[suit] = {}
    Config.CardModelNames[suit] = {}
    for _, value in ipairs(Config.Values) do
        local modelName = 'vw_prop_cas_card_' .. _suitToModel[suit] .. '_' .. _valueToModel[value]
        Config.CardModels[suit][value] = GetHashKey(modelName)
        Config.CardModelNames[suit][value] = modelName
    end
end

-----------------------------------------------------------
-- Chip Prop Models
-----------------------------------------------------------
Config.ChipModels = {
    -- Single chips (for individual bets)
    single = {
        [100]   = `vw_prop_chip_100dollar_x1`,
        [1000]  = `vw_prop_chip_1kdollar_x1`,
        [10000] = `vw_prop_chip_10kdollar_x1`,
    },
    -- Chip stacks (for larger visual amounts)
    stack = {
        [50]    = `vw_prop_chip_50dollar_st`,
        [100]   = `vw_prop_chip_100dollar_st`,
        [500]   = `vw_prop_chip_500dollar_st`,
        [1000]  = `vw_prop_chip_1kdollar_st`,
        [10000] = `vw_prop_chip_10kdollar_st`,
    },
}

-----------------------------------------------------------
-- Animations
-----------------------------------------------------------
Config.Anims = {
    sitDict  = 'timetable@ron@ig_3_couch',
    sitName  = 'base',
}

-----------------------------------------------------------
-- Synchronized Chair Animations (custom enter/idle/exit)
-- Prop and ped anims play together via PlayEntityAnim + TaskPlayAnim.
-- The animated chair model replaces the static one while occupied.
-----------------------------------------------------------
Config.ChairAnim = {
    enabled     = true,
    animModel   = 'prompt_casino_officechair',
    pedDict     = 'prompt_casino@ped',
    propDict    = 'prompt_casino@prop',
    syncRadius  = 80.0,
    spawnOffset = vec3(0.0, 0.0, -0.545),

    enter = {
        pedClip    = 'prompt_casino_officechair_enter_ped',
        propClip   = 'prompt_casino_officechair_enter',
        offset     = vec3(0.550, 0.500, 0.960),
        rotation   = vec3(0.0, 0.0, -204.0), -- yaw-only (-180 - 24): the old -24 "roll" was really a yaw nudge, recovered as a pure yaw offset.
        flag       = 0,
    },
    idle = {
        pedClip    = 'prompt_casino_officechair_idle_ped',
        propClip   = 'prompt_casino_officechair_idle',
        offset     = vec3(0.0, 0.0, 0.960),
        rotation   = vec3(0.0, 0.0, -180.0),
        flag       = 1,
    },
    exit = {
        pedClip    = 'prompt_casino_officechair_exit_ped',
        propClip   = 'prompt_casino_officechair_exit',
        offset     = vec3(0.0, 0.0, 0.960),
        rotation   = vec3(0.0, 0.0, -180.0),
        flag       = 0,
    },
    attachOffset   = vec3(0.0, 0.0, 0.960),
    attachRotation = vec3(0.0, 0.0, -180.0),
    standOffset = { side = 0.716, forward = 0.290, up = 0.393 },
}

-----------------------------------------------------------
-- Tables — Runtime-detected (auto-populated, no manual coords needed)
-- Tables are discovered by client when player approaches a matching
-- table model. The server creates sessions on-demand.
-- You CAN still add pre-configured tables here for custom overrides:
-----------------------------------------------------------
Config.Tables = {
    -- Pre-configured tables (optional). Runtime tables get IDs starting at 1000.
    -- [1] = {
    --     label = 'VIP Table',
    --     coords = vector3(x, y, z),
    --     heading = 0.0,
    --     smallBlind = 100,
    --     bigBlind = 200,
    --     buyInMin = 2000,
    --     buyInMax = 20000,
    --     seats = {},
    -- },
}

-----------------------------------------------------------
-- Built-in casino poker tables
-- The casino's poker tables sit only a few metres apart, so a chair can't be
-- matched to its table by proximity to table PROPS reliably. Instead we list
-- each table's known center here and assign a clicked chair to the NEAREST
-- center (within Config.Models.fixedTableMaxDist). Deterministic on every
-- client, one independent game per entry.
-- Custom tables made with /pokercreator are handled separately — no entry needed.
--   key    : any unique string id for this table
--   center : the table's world position
-----------------------------------------------------------
Config.FixedTables = {
    { key = 'casino_poker_1', center = vector3(369.04, 248.81, 92.16) },
    { key = 'casino_poker_2', center = vector3(371.94, 254.69, 92.33) },
    { key = 'casino_poker_3', center = vector3(375.84, 263.50, 92.19) },
}

-----------------------------------------------------------
-- Player Profiles & Stats
-- Set enabled = false to disable all profile features
-----------------------------------------------------------
Config.Profile = {
    enabled = true,           -- master toggle: false disables all profile/stats/ranking

    -- Stats tracking
    trackStats = true,        -- record hands played, wins, biggest pot, etc.

    -- Ranking system (Glicko-2 based)
    ranking = {
        enabled      = true,  -- calculate and display player ratings
        minSessions  = 30,    -- sessions before rank becomes visible
        minOpponents = 2,     -- unique opponents per session for it to count
        decayDays    = 14,    -- days inactive before rating confidence drops
    },

    -- Seasonal resets
    seasons = {
        enabled    = true,    -- periodic rating soft-resets
        lengthDays = 30,      -- season duration
        resetPct   = 0.30,    -- compress rating toward 1000 by this %
    },

    -- Cosmetic unlocks (card backs, chip sets, titles)
    cosmetics = {
        enabled = true,
    },

    -- Anti-abuse detection
    antiAbuse = {
        enabled           = true,  -- collusion/chip-dump detection
        minHandsToFlag    = 10,    -- hands between same pair before analysis
        suspiciousWinRate = 0.70,  -- win rate vs specific opponent to flag
    },

    -- Rank tier thresholds
    tiers = {
        { name = 'Fresh Deck',     minRating = 0,    color = '#888888' },
        { name = 'Penny Ante',     minRating = 800,  color = '#cd7f32' },
        { name = 'Table Regular',  minRating = 1000, color = '#c0c0c0' },
        { name = 'Card Sharp',     minRating = 1200, color = '#d4af37' },
        { name = 'High Roller',    minRating = 1400, color = '#e5e4e2' },
        { name = 'Shark',          minRating = 1600, color = '#b9f2ff' },
    },
}

-----------------------------------------------------------
-- Prop Placement Offsets
-- All offsets are LOCAL-SPACE relative to the table entity origin.
-- At heading 0, local +Y = world +Y, local +X = world +X, local +Z = world +Z.
-- The client rotates these into world space using the live table heading.
-----------------------------------------------------------
Config.PropOffsets = {
    -- Community cards row (5 cards max: flop + turn + river)
    -- Cards lie flat; final yaw = tableHeading + cardYawOffset
    communityCards = {
        x             = -0.166,   -- sideways from table center
        yStart        = 0.572,    -- first (leftmost) card
        yStep         = -0.112,   -- step between cards along heading axis
        z             = 0.420,    -- table surface height above entity origin
        cardYawOffset = 90.0,     -- cards lay across the heading direction
    },

    -- Dealer's deck pile (static visual prop)
    deck = {
        model     = `vw_prop_vw_casino_cards_01`,
        x         = -0.039,
        y         = 0.557,
        z         = 0.420,
        pitch     = 180.0,        -- upside-down so cards stack visually
        roll      = 0.0,
        yawOffset = -0.351,       -- slight twist relative to table heading
    },

    -- Player chip bet position (legacy)
    chipBetDistance = 0.35,
    chipHeight      = 0.41,
}

-----------------------------------------------------------
-- Seated Camera Offsets
-- All values are LOCAL to the chair entity:
--   +Y = chair's forward (toward the table)
--   +X = chair's right
--   +Z = up
-- The same offsets are applied to every chair regardless of its world heading.
-- Focus view only changes distance + pitch — no horizontal rotation.
-----------------------------------------------------------
Config.Camera = {
    overview = {
        side        = -1.344, -- left/right (+X = right)
        back        = -2.232, -- meters behind the chair (−Y local)
        up          =  1.763, -- height above chair origin
        lookSide    = -0.564, -- look-at point side offset (+X = right)
        lookForward = -0.595, -- look-at point forward of the chair (+Y local)
        lookUp      =  1.129, -- look-at point height above chair origin
        fov         = 55.0,
    },
    focus = {
        -- Chair-local offsets are only used as a fallback if overheadCam=false.
        back        = 0.55,
        side        = 0.00,
        up          = 1.40,
        -- aimAtCommunityCards: point at the exact middle community card
        -- (from Config.PropOffsets.communityCards). Ignores lookForward/lookUp/lookSide.
        aimAtCommunityCards = true,
        -- overheadCam: place the camera directly above the middle card at
        -- overheadHeight meters, looking straight down onto the board.
        overheadCam    = true,
        overheadHeight = 0.55,  -- ~2× closer than the original framing
        fov         = 38.0,
    },
    interpMs = 450,

    -- Collision handling for the scripted cam. Without this, the cam can
    -- clip through walls or table geometry when the preset places it outside
    -- the room. When enabled, we raycast from the look target toward the
    -- desired cam position; if a wall/object is hit, the cam is pulled to the
    -- hit point minus a small buffer.
    collide        = true,
    collideBuffer  = 0.18,  -- meters to pull back from the hit point
    -- Trace flags (bitmask): 1=WORLD, 2=VEHICLE, 4=PED, 16=OBJECT.
    -- WORLD+OBJECT covers walls/roofs and large props without snagging on
    -- tiny chair/table details. Set to 1 for walls only.
    collideFlags   = 1 + 16,
}

-----------------------------------------------------------
-- HUD Keybinds (all reassignable via FiveM key-mapping UI)
-- Keys here are defaults registered via RegisterKeyMapping.
-----------------------------------------------------------
Config.Keys = {
    ready      = 'RETURN',      -- toggle ready in lobby (ENTER)
    cursor     = 'GRAVE',       -- ~ / backtick — toggle cursor mode
    peek       = 'V',           -- hold to peek hole cards
    focusCam   = 'SPACE',       -- hold to zoom overhead onto the board + reveal hole cards
    legend     = 'H',           -- toggle legend HUD
    toggleTable = 'TAB',        -- show/hide the legacy table panel while seated
    fold       = 'F',           -- fold
    call       = 'C',           -- call / check
    raise      = 'R',           -- raise (opens scroll bar)
    emote1     = '1',           -- fist pump
    emote2     = '2',           -- face palm
    emote3     = '3',           -- slow clap
    emote4     = '4',           -- no way
    emote5     = '5',           -- mock (you_loco)
    animSmoke  = 'Y',           -- smoke
    animDrink  = 'U',           -- drink
    animPhone  = 'I',           -- phone
    animStop   = 'O',           -- stop current idle anim
}

-----------------------------------------------------------
-- Ready chip tell — physical chip stack that spawns in front
-- of a player once they mark themselves ready in the lobby.
-- Offset is CHAIR-LOCAL (same convention as Config.Camera).
-----------------------------------------------------------
Config.ReadyChip = {
    enabled = false,  -- "ready" tell stack (spawns opposite ChipStacks → behind player) — off
    model   = `vw_prop_chip_100dollar_st`,
    side    = 0.00,    -- chair-local X
    forward = 0.40,    -- chair-local +Y (toward the table)
    up      = 0.72,    -- chair-local +Z
    pitch   = 0.0,
    roll    = 0.0,
    yawOffset = 0.0,
}

-----------------------------------------------------------
-- Balance chip stacks — visual chip props per player that
-- reflect their current chip count. More stacks + higher
-- denomination colors = wealthier player. Chair-local offsets.
-----------------------------------------------------------
Config.ChipStacks = {
    enabled = true,
    tiers = {
        { threshold = 500,  model = `vw_prop_chip_100dollar_st` },
        { threshold = 1500, model = `vw_prop_chip_500dollar_st` },
        { threshold = 2500, model = `vw_prop_chip_1kdollar_st`  },
        { threshold = 3500, model = `vw_prop_chip_5kdollar_st`  },
        { threshold = 4500, model = `vw_prop_chip_10kdollar_st` },
    },
    positions = {
        { side =  0.011780, forward = -0.540586, up = 0.272717 },
        { side =  0.081092, forward = -0.551054, up = 0.272717 },
        { side =  0.051034, forward = -0.498125, up = 0.272717 },
        { side = -0.022719, forward = -0.509897, up = 0.272717 },
        { side = -0.033004, forward = -0.574391, up = 0.272717 },
    },
    pitch     = 0.0,
    roll      = 0.0,
    yawOffset = 0.0,
}

-----------------------------------------------------------
-- Dealer button prop — small disc placed on the felt in front
-- of the current dealer seat each hand. Offset is CHAIR-LOCAL.
-----------------------------------------------------------
Config.DealerButton = {
    enabled = true,
    model   = `vw_prop_chip_500dollar_x1`,  -- placeholder — swap when custom disc prop added
    side    = 0.00,
    forward = 0.35,
    up      = 0.42,
}

-----------------------------------------------------------
-- Sitting animation layer — upper-body anims played on top of
-- the seated scenario via TaskPlayAnim flag 49 (upper-body secondary).
-- These keep the sit pose intact so smoking/drinking/phone work while seated.
-----------------------------------------------------------
Config.SittingAnims = {
    enabled = true,
    seatScenario = 'PROP_HUMAN_SEAT_CHAIR_MP_PLAYER',

    -- Flag 48 = secondary (32) + upper-body (16). One-shot emotes don't need
    -- the loop bit — duration bounds them. Flag 49 is reserved for idles
    -- (adds bit 1 = loop). fist_pump is hip-driven; the upper-body mask
    -- zeros out most of it, so we use thumbs_up (pure arm motion) instead.
    emotes = {
        fistPump = { dict = 'anim@mp_player_intcelebrationmale@thumbs_up', clip = 'thumbs_up', duration = 2800, flag = 48 },
        facePalm = { dict = 'anim@mp_player_intcelebrationmale@face_palm',  clip = 'face_palm',  duration = 3200, flag = 48 },
        slowClap = { dict = 'anim@mp_player_intcelebrationmale@slow_clap',  clip = 'slow_clap',  duration = 3600, flag = 48 },
        noWay    = { dict = 'anim@mp_player_intcelebrationmale@no_way',     clip = 'no_way',     duration = 2800, flag = 48 },
        mock     = { dict = 'anim@mp_player_intcelebrationmale@you_loco',   clip = 'you_loco',   duration = 2800, flag = 48 },
    },

    -- Idles: loop=true stays active until the stop key is pressed.
    --        loop=false plays the clip once, then auto-cleans prop + pose.
    idles = {
        -- Smoking — cig in mouth + hand-to-mouth puff motion + smoke trail.
        -- The dict `amb@world_human_smoking@male@male_a@idle_a` packs THREE
        -- clips (time-slices of one 26.1s underlying anim):
        --   idle_a = 1.0s slice 15.03→16.03 — near-static (arms down)
        --   idle_b = 10.0s slice 16.07→26.07
        --   idle_c = 15.0s slice 0→15     ← full hand-to-mouth cycle
        -- We loop idle_c so the puff repeats every 15s.
        -- ptfx is attached to the cig ENTITY so smoke tracks wherever the
        -- hand moves it.
        smoke = {
            dict = 'amb@world_human_smoking@male@male_a@idle_a', clip = 'idle_c',
            prop = { model = `prop_amb_ciggy_01`, bone = 47419, x = 0.0, y = 0.0, z = 0.0, rx = 0.0, ry = 0.0, rz = 0.0 },
            ptfx = {
                asset  = 'core',
                name   = 'ent_anim_cig_smoke',
                attach = 'prop',
                offset = { x = 0.0, y = 0.02, z = 0.0 },
                scale  = 1.0,
            },
            flag = 49, loop = true,
        },
        -- Drink: plays loop_bottle once (~3s) then auto-stops + removes prop.
        -- Swap `prop.model` for any bottle/glass — e.g. prop_amb_whiskey_bottle,
        -- prop_tequila, prop_beer_bottle, prop_champagne, prop_champ_flute.
        -- If the new prop sits at the wrong angle, tweak rx/ry/rz.
        drink = {
            dict = 'mp_player_intdrink', clip = 'loop_bottle',
            prop = { model = `prop_cs_whiskey_bottle`, bone = 18905, x = 0.12, y = 0.0, z = 0.03, rx = 240.0, ry = -60.0, rz = 0.0 },
            flag = 49, loop = false,
        },
        -- cellphone@ / cellphone_text_read_base is an upper-body-dominant
        -- text-reading pose. We manually attach a phone prop to the right-hand
        -- phone bone (28422) since the scenario system isn't involved here.
        phone = {
            dict = 'cellphone@', clip = 'cellphone_text_read_base',
            prop = { model = `prop_npc_phone_02`, bone = 28422, x = 0.0, y = 0.0, z = 0.0, rx = 0.0, ry = 0.0, rz = 0.0 },
            flag = 49, loop = true,
        },
    },
}

-----------------------------------------------------------
-- NUI Resource Name (auto-detected, do not change)
-----------------------------------------------------------
Config.ResourceName = GetCurrentResourceName()

-----------------------------------------------------------
-- Locale — inline fallback. Overridden by localization/<lang>.lua
-- when Config.language is set. Kept minimal here so the resource
-- still boots if the localization folder is missing.
-----------------------------------------------------------
Config.Locale = {
    poker          = 'Poker',
    pokerTable     = 'Poker Table',
    lobbyWaiting   = 'Waiting for players',
    lobbyReady     = 'Ready',
    lobbyNotReady  = 'Not ready',
    legendTitle    = 'Controls',
    legendFold     = 'Fold',
    legendCall     = 'Call / Check',
    legendRaise    = 'Raise',
    legendPeek     = 'Peek cards',
    legendCursor   = 'Cursor',
    legendReady    = 'Ready',
    legendHide     = 'Hide controls',
    legendFocusCam = 'Focus cam',
    legendToggleTable = 'Toggle table panel',
    hudPot         = 'POT',
    hudYourTurn    = 'Your turn',
    errNotSeated   = 'Sit at a table first.',
}

-----------------------------------------------------------
-- Language loader — mirrors prompt_logistics_corp pattern.
-- If Config.language is set, load localization/<code>.lua and use as Config.Locale.
-- If 'custom' or nil, the inline Config.Locale above is used as-is.
-----------------------------------------------------------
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
                    print('[poker] WARNING: localization/' .. lang .. '.lua returned invalid data — using inline Config.Locale fallback')
                end
            else
                print('[poker] WARNING: localization/' .. lang .. '.lua syntax error: ' .. tostring(err))
            end
        else
            if lang ~= 'en' then
                print('[poker] WARNING: localization/' .. lang .. '.lua not found — using inline Config.Locale fallback')
            end
        end
    end
end
