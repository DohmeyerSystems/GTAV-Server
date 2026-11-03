--──────────────────────────────────────────────────────────────────────────────
--  Quasar Store · Configuration
--  Everything is safe to edit unless a line is tagged [ADV] advanced /
--  [CORE] developer-only / [AUTO] auto-detected.
--  Always make a backup before editing.
--──────────────────────────────────────────────────────────────────────────────

Config                                 = {} -- [CORE]

-- Locale Selection
-- Files live in locales/* — add your own if missing.
-- Available: ar, bg, bn, ca, cs, da, de, el, en, es, et, fa, fi, fr, he, hi, hr, hu, id,
-- it, ja, ko, lt, lv, ms, nl, no, pl, pt, ro, ru, sk, sl, sv, sw, th, tr, uk, ur, vi, zh
-- `setr qs:locale "es"` in server.cfg overrides this for every Quasar resource.
Config.Locale                          = GetConvar('qs:locale', 'en')
Config.Path                            = 'nui://qs-housing/web/'  -- [ADV] base NUI path (keep if you didn't move /web)
Config.ImagePath                       = Config.Path .. 'images/' -- [ADV]

-- Money Type
-- Large systems (like housing rent) may still use 'bank' internally.
Config.MoneyType                       = 'money' -- 'money' | 'bank'
Config.EnableQuests                    = true

-- For a custom currency, add it here and update RemoveAccountMoney / AddAccountMoney / GetAccountMoney to match.
Config.MoneyTypes                      = {
    {
        name = 'money',
        label = 'Bargeld',
    },
    {
        name = 'bank',
        label = 'Überweisung',
    },
}

-- Framework Detection [AUTO]
-- Detects ESX/QB. If renamed, add adapters in client|server/custom/framework/*.
local frameworks                       = { -- [CORE] resource name -> internal alias
    ['es_extended'] = 'esx',
    ['qb-core']     = 'qb',
    ['qbx_core']    = 'qb'
}
Config.Framework                       = DependencyCheck(frameworks) or 'standalone' -- [AUTO]

-- FiveGuard / InteractSound
-- Set Config.FiveGuard to your FiveGuard resource name to grant temporary bypasses while
-- housing uses a free camera (creator, decorate, photos, door cam) or teleports the player.
-- See client/custom/anticheat.lua and server/custom/anticheat.lua.
-- Disable interaction sounds if your anticheat blocks them.
Config.FiveGuard                       = false -- false | 'your-resource-name'
Config.DisableInteractSound            = false -- true to disable ring doorbell

-- Ambient Sounds (shell / IPL interiors)
-- Mutes GTA world ambience (traffic, birds, city noise) while inside a house.
-- Logic lives in client/custom/ambient.lua so you can tweak scenes/emitters freely.
Config.DisableAmbientSounds            = false

-- FurniCreator (thumbnail capture)
Config.FurniCreator                    = { interval = 300 } -- ms between captures (raise on low-end PCs)
Config.FurniCreatorCommand             = 'housingfurniture'

-- Inventory Detection [AUTO]
-- To add support, create adapters in client/custom/inventory/*.lua.
local inventories                      = { -- [CORE]
    ['qs-inventory']     = 'qs-inventory',
    ['qb-inventory']     = 'qb-inventory',
    ['ps-inventory']     = 'ps-inventory',
    ['ox_inventory']     = 'ox_inventory',
    ['core_inventory']   = 'core_inventory',
    ['codem-inventory']  = 'codem-inventory',
    ['inventory']        = 'inventory',
    ['origen_inventory'] = 'origen_inventory',
    ['jaksam_inventory'] = 'jaksam_inventory',
    ['tgiann-inventory'] = 'tgiann-inventory',
    ['ak47_inventory']   = 'ak47_inventory',
}
Config.Inventory                       = DependencyCheck(inventories) or 'default' -- [AUTO]

-- Dispatch Detection [AUTO]
-- To integrate another, create adapters in client/custom/dispatch/*.lua.
local dispatch                         = { -- [CORE]
    ['qs-dispatch'] = 'qs-dispatch'
}
Config.Dispatch                        = DependencyCheck(dispatch) or 'default' -- [AUTO]
Config.DefaultRequestModelTimeout      = 15000

-- Phone Detection [AUTO]
-- To integrate another phone, add adapters in server/custom/phone/*.lua.
local phones                           = { -- [CORE]
    ['qs-smartphone-pro'] = 'qs-smartphone-pro',
    ['qs-smartphone']     = 'qs-smartphone',
    ['lb-phone']          = 'lb-phone',
    ['gksphone']          = 'gksphone',
    ['okokPhone']         = 'okokPhone',
    ['roadphone']         = 'roadphone',
    ['codem-phone']       = 'codem-phone'
}
Config.Phone                           = DependencyCheck(phones) or 'default' -- [AUTO]

-- Wardrobe / Appearance Detection [AUTO]
-- To add support, create adapters in client/custom/wardrobe/*.lua.
local wardrobes                        = { -- [CORE]
    ['qs-appearance']         = 'qs-appearance',
    ['qb-clothing']           = 'qb-clothing',
    ['codem-appearance']      = 'codem-appearance',
    ['ak47_clothing']         = 'ak47_clothing',
    ['fivem-appearance']      = 'fivem-appearance',
    ['illenium-appearance']   = 'illenium-appearance',
    ['raid_clothes']          = 'raid_clothes',
    ['rcore_clothes']         = 'rcore_clothes',
    ['origen_clothing']       = 'origen_clothing',
    ['rcore_clothing']        = 'rcore_clothing',
    ['sleek-clothestore']     = 'sleek-clothestore',
    ['tgiann-clothing']       = 'tgiann-clothing',
    ['p_appearance']          = 'p_appearance',
    ['0r-clothingv2']         = '0r-clothingv2',
    ['17mov_CharacterSystem'] = '17mov_CharacterSystem'
}
Config.Wardrobe                        = DependencyCheck(wardrobes) or 'default' -- [AUTO]

-- Garage Detection [AUTO]
-- Falls back to 'standalone' (garages disabled) if none is running.
-- To integrate a custom one, add adapters in server/custom/garage/*.lua.
local garages                          = { -- [CORE] resource name -> internal alias
    ['qb-garages']         = 'qb-garages',
    ['qs-advancedgarages'] = 'qs-advancedgarages',
    ['jg-advancedgarages'] = 'jg-advancedgarages',
    ['cd_garage']          = 'cd_garage',
    ['okokGarage']         = 'okokGarage',
    ['loaf_garage']        = 'loaf_garage',
    ['rcore_garage']       = 'rcore_garage',
    ['zerio-garage']       = 'zerio-garage',
    ['codem-garage']       = 'codem-garage',
    ['ak47_garage']        = 'ak47_garage',
    ['ak47_qb_garage']     = 'ak47_qb_garage',
    ['vms_garagesv2']      = 'vms_garagesv2',
    ['cs-garages']         = 'cs-garages',
    ['msk_garage']         = 'msk_garage',
    ['RxGarages']          = 'RxGarages',
    ['ws_garage-v2']       = 'ws_garage-v2',
    ['op-garages']         = 'op-garages',
    ['op_garages_v2']      = 'op_garages_v2',
    ['bazufix-garages']    = 'bazufix-garages'
}
Config.Garage                          = DependencyCheck(garages) or 'standalone' -- [AUTO]

-- General Settings

-- Require the player to stand inside each poly to interact.
Config.NeedToBeInsidePoints            = {
    ['entry']       = true,
    ['board']       = true,
    ['customHouse'] = false,
    ['shell']       = false
}

-- Targeting (qb-target / ox_target). If false, falls back to draw/markers.
Config.UseTarget                       = false -- true | false
Config.TargetLength                    = 5.0
Config.TargetWidth                     = 5.0

-- Upgrade catalog (UI list only; logic handled internally).
Config.Upgrades                        = {
    {
        name = 'alarm',
        title = 'Alarmanlage',
        description = 'Fortschrittliches Sicherheitssystem, das die Behörden alarmiert, wenn in deine Immobilie eingebrochen wird. Bietet Überwachung rund um die Uhr und sofortige Benachrichtigungen.',
        price = 10000
    },
    {
        name = 'camera',
        title = 'Überwachungskameras',
        description = 'HD-Überwachungssystem mit Nachtsicht und Bewegungserkennung. Überwache deine Immobilie per Fernzugriff von überall.',
        price = 35000
    },
    {
        name = 'sensor',
        title = 'Bewegungsmelder',
        description = 'Intelligente Bewegungserkennung, die zwischen Menschen und Tieren unterscheidet. Lässt sich in dein Sicherheitsnetz integrieren.',
        price = 45000
    },
    {
        name = 'vault',
        title = 'Tresorschloss',
        description = 'Tresor in Militärqualität mit biometrischem Zugang und Zeitverzögerung. Maximaler Schutz für deine Wertsachen.',
        price = 50000
    },
    {
        name = 'furniture',
        title = 'Möbel-Upgrade',
        description = 'Erweitere die Möbelkapazität deiner Immobilie von 100 auf 150 Gegenstände. Perfekt für größere Häuser und umfangreiche Dekoration.',
        price = 60000
    },
    {
        name = 'doorbell',
        title = 'Eigene Türklingel',
        description = 'Schalte die Anpassung deines Türklingeltons frei. Wähle aus verschiedenen einzigartigen Klingeltönen und gib deinem Zuhause eine persönliche Note.',
        price = 15000
    },
    {
        name = 'assistant',
        title = 'Aura-Assistent',
        description = 'Schalte die Sprachsteuerung des Aura-Assistenten für diese Immobilie frei, inklusive Sprachbefehlen für Licht, Lieferungen und Schnellaktionen.',
        price = 30000
    },
    {
        name = 'wallart',
        title = 'Wandkunst-Upgrade',
        description = 'Schalte das Platzieren eigener Wandkunst und Live-Texturen per URL für deine Immobilie frei.',
        price = 25000
    },
    {
        name = 'rug',
        title = 'Teppich-Upgrade',
        description = 'Schalte das Platzieren eigener Teppiche und Live-Texturen per URL für deine Immobilie frei.',
        price = 20000
    },
    {
        name = 'bedhealing',
        title = 'Erholsame Betten',
        description = 'Macht deine Betten zum Ort der Erholung: Leg dich hin, um deine Gesundheit langsam wiederherzustellen.',
        price = 25000
    },
    {
        name = 'pet',
        title = 'Begleittier',
        description = 'Ermöglicht dir ein eigenes Begleittier zu Hause (platziere sein Körbchen, wo du möchtest).',
        price = 30000
    },
}

Config.FurnitureLimits                 = {
    normal = 50,
    upgrade = 150
}

-- Climate / Thermometer
-- Indoor temperature HUD. 'climate' furniture shifts the target: 'cool' (AC)
-- lowers it, 'heat' (fireplace) raises it.
Config.Climate                         = {
    enabled = true,
    baseTemp = 21.0,        -- ambient indoor temp with no devices (°C)
    minTemp = 0.0,          -- lowest the thermometer can read
    maxTemp = 40.0,         -- highest the thermometer can read
    coldThreshold = 14.0,   -- at/below this -> "it's cold" warning + styling
    hotThreshold = 28.0,    -- at/above this -> "it's hot" warning + styling
    lerpSpeed = 0.10,       -- how fast temp moves toward target each tick (0-1)
    fluctuation = 1.2,      -- natural drift (°C) so the room never sits still. 0 = disable
    updateInterval = 1500,  -- ms
    notifyCooldown = 45000, -- min time between cold/hot warnings (ms)
    -- Toggle-prompt range (m) per device type. Fireplace is short range; AC reaches farther.
    drawDistance = { heat = 1.5, cool = 4.0 },

    effects = {      -- temp shift per placed device, by mode (°C)
        cool = -7.0, -- each air conditioner
        heat = 7.0,  -- each fireplace
    },

    -- Disorientation / "drug-like" effect when the room stays too cold or too hot.
    -- Optional, client-side only: psychedelic screen, drunken walk, camera shake.
    -- Clears once the room is comfortable again (or the player leaves).
    disorientation = {
        enabled = true, -- master switch
        onCold = true,
        onHot = true,
        delay = 8000,        -- ms the room must stay extreme before it starts
        -- Only triggers at genuinely EXTREME temps (below), not merely at coldThreshold/hotThreshold.
        coldAt = 8.0,        -- at/below this (°C) the cold effect can start
        hotAt = 34.0,        -- at/above this (°C) the hot effect can start
        screenEffect = true, -- play the screen post-fx
        coldScreenFx = 'DrugsMichaelAliensFightIn',
        hotScreenFx = 'DrugsMichaelAliensFightIn',
        drunkWalk = true,                       -- stumbling movement clipset on foot
        clipset = 'move_m@drunk@moderatedrunk', -- e.g. move_m@drunk@verydrunk = stronger
        camShake = true,
        shakeIntensity = 0.20,                  -- 0 = none, ~1 = strong
    },

    -- Fireplace "firewood" prop: spawned (fading in) when a fireplace is lit, removed when off.
    -- Follows climateOn, visible to everyone in the house. Client-side only.
    fireplaceProp = {
        enabled = true,
        model = 'prop_beach_fire',     -- prop spawned inside a lit fireplace
        offset = vec3(0.0, 0.0, 0.25), -- offset from the fireplace (Z = height)
        -- Each fireplace can raise the fire further via `climate.fireHeight` (metres)
        -- in its item definition (config/furniture.lua), added on top of this Z.
        fadeStep = 25, -- alpha added/removed per frame while fading (higher = faster)
    },

    -- Fireplace fuel: fireplaces start OFF. Lighting consumes 1 fuel item and burns for that
    -- item's time (in MINUTES; 60 = an hour). enabled = false lets players light them freely.
    fireplaceFuel = {
        enabled = false, -- true = a fuel item is required to light a fireplace
        items = {        -- item name = minutes lit
            pine_wood           = 15,
            pine_resin          = 25,
            wood_shavings       = 8,
            oak_wood            = 20,
            oak_bark            = 12,
            arcorn              = 10,
            maple_wood          = 22,
            strong_fiber        = 40,
            maple_syrup_extract = 120,
        },
    },

    -- Crouch animation played when toggling a climate device on/off.
    toggleAnim = {
        enabled = true,
        dict = 'mini@repair',
        clip = 'fixing_a_player',
        duration = 2000, -- ms
    },
}

-- Beds
-- Lie down on placed beds ([E] to lie / get up). Cosmetic.
Config.Bed                             = {
    enabled = true,
    interactDistance = 2.5, -- m, lie-down prompt range
    anim = { dict = 'amb@world_human_sunbathe@male@back@base', clip = 'base' },
    -- Sleep position/rotation is set PER BED via `lieOffset` / `lieHeading` in config/furniture.lua.
    getUpControl = 22, -- control to stand up (22 = SPACE/jump)
    -- Progressive healing while sleeping (stops at max health). Requires the upgrade below.
    heal = {
        enabled = true,         -- master switch
        upgrade = 'bedhealing', -- house upgrade required (false = none needed)
        amount = 3,             -- health restored each tick
        interval = 1500,        -- tick interval (ms)
    },
}

-- Telescope
-- Look through a placed telescope (scope zoom). [E] use, mouse aim, scroll zoom, Backspace/E exit.
Config.Telescope                       = {
    enabled = true,
    model = 'prop_t_telescope_01b',
    interactDistance = 1.6,           -- m, prompt range
    camOffset = vec3(0.0, 0.4, 1.05), -- Y = forward, pushes cam out of the prop
    startPitch = 25.0,                -- initial look-up angle (degrees, + = up)
    minPitch = -20.0,
    maxPitch = 89.0,
    startFov = 45.0,
    minFov = 8.0,    -- most zoomed-in (smaller = more zoom)
    maxFov = 70.0,   -- most zoomed-out
    zoomStep = 5.0,  -- FOV change per scroll
    lookSpeed = 6.0, -- mouse look sensitivity
}

-- Stash access: if true, only owners (or vault-code holders) can open the stash.
-- Helps prevent exploit-based entries into MLO interiors.
Config.StashNeedsKey                   = false -- true | false

-- Society / Company Integration
-- Banking backend for commissions and payouts. Options:
--   'none','esx_society','ap-government','qb-management','qb-banking',
--   'Renewed-Banking','okokBanking','zpx-banking','tgg-banking','crm-banking', 'tgiann-bank'
Config.Society                         = 'esx_society'
Config.SocietyCommision                = 0.3 -- 0.30 = 30% of house price to company

-- Fees / Taxes. Set Config.UseMathCeilOnFees to round up final fees.
Config.BankFee                         = function(price) return price / 100 * 10 end -- 10%
Config.BrokerFee                       = function(price) return price / 100 * 5 end  -- 5%
Config.Taxes                           = function(price) return price / 100 * 5 end  -- 5%

Config.UseMathCeilOnFees               = true                                        -- true = ceil final computed fees

-- Fallback outfit applied if the outfit fails to load or the player is "naked".
Config.NakedPlayerClothes              = {
    Male = {
        ['hat']     = { item = 0, texture = 0 },
        ['glass']   = { item = 0, texture = 0 },
        ['mask']    = { item = 0, texture = 0 },
        ['t-shirt'] = { item = 15, texture = 0 },
        ['torso2']  = { item = 15, texture = 0 },
        ['arms']    = { item = 15, texture = 0 },
        ['pants']   = { item = 14, texture = 0 },
        ['shoes']   = { item = 34, texture = 0 },
        ['vest']    = { item = 0, texture = 0 }
    },
    Female = {
        ['hat']     = { item = 0, texture = 0 },
        ['glass']   = { item = 0, texture = 0 },
        ['mask']    = { item = 0, texture = 0 },
        ['t-shirt'] = { item = 2, texture = 0 },
        ['torso2']  = { item = 18, texture = 0 },
        ['arms']    = { item = 15, texture = 0 },
        ['pants']   = { item = 19, texture = 0 },
        ['shoes']   = { item = 35, texture = 0 },
        ['vest']    = { item = 0, texture = 0 }
    }
}

-- House Creation Permissions & Limits

Config.CreatorJobs                     = {    -- jobs allowed into creation mode
    { job = 'realestate',    grade = { 0, 1, 2, 3 } },
    { job = 'realestatejob', grade = false }, -- all grades
}

Config.AllowAdminsToCreateHouses       = true
Config.Showcase                        = GetConvarBool('qs:showcase', false) -- `setr qs:showcase true`: every player passes the creator/admin checks (demo servers only)
Config.TestRemTime                     = 1     -- house visit time (minutes)
Config.MinZOffset                      = 30    -- creator: height above the player where a new shell spawns (keeps it out of the ground)
Config.CreatorAlpha                    = 200   -- creator ghost alpha (visual aid)
Config.SignTextScale                   = 0.6
Config.TimeInterior                    = 23    -- interior time, avoids shadow flicker
Config.GroupBlips                      = false -- true = shorter/hidden address on blips
Config.CategoryBlips                   = true
Config.MaxOwnedHouses                  = 15    -- per-player ownership limit
Config.SellObjectCommision             = 0.3   -- furniture sale commission (0.30 = 30%)
Config.EnableBoard                     = false
Config.BoardObject                     = 'qs_salesign_01'
Config.BoardSpawnDistance              = 35.0
Config.UseDrawTextOnBoard              = false
Config.MaxApartmentCount               = 50 -- max apartments per house (performance-sensitive)
Config.DefaultLightIntensity           = 20.0
Config.MaxVaultCodes                   = 3
Config.MinPointLength                  = 50.0 -- minimum polygon length for areas
Config.ShowClosestBlips                = true -- true = show closest blips; otherwise blip names hide past the 70-blip limit

-- Currency Formatting (Intl options for price rendering in the UI)
Config.Intl                            = {
    locales = 'en-US',            -- e.g. 'en-US','pt-BR','es-ES','fr-FR','de-DE','ru-RU','zh-CN'
    options = {
        style = 'currency',       -- 'decimal' | 'currency' | 'percent' | 'unit'
        currency = 'USD',         -- 'USD','EUR','BRL','RUB','CNY', etc.
        minimumFractionDigits = 0 -- 0..5
    }
}

-- Map Blips
Config.Blip                            = {
    forSale = { enabled = true },
    owned = { enabled = true, color = 3 },
    ownedOther = { enabled = true, color = 3 },
    officialOwned = { enabled = true, color = 2 }, -- houses rented by the official owner
    rentable = { enabled = true, color = 5 },
    purchasable = { enabled = true, color = 4 }
}

Config.DisableAllHouseBlips            = false -- true = disables all blips

-- Keybinds (menu open keys)
Config.OpenHouseMenu                   = 'F3'
Config.OpenJobMenu                     = 'F7'
Config.EnableF3Shop                    = true  -- decoration purchase from F3
Config.DisableHouseMenuKeybind         = false -- disable keyboard access to management menu
-- true hides only enter/exit DrawText3D (door + interior exit); use housing:radial:enterHouse /
-- housing:radial:exitHouse for radial/target. E and exit quick menu unchanged.
Config.DisableHouseEnterExitDrawText   = false
Config.TabletModel                     = 'custom_smart_home_panel' -- management tablet model
Config.TabletInteractDistance          = 1.8                       -- non-target tablet use distance
Config.TabletTargetLength              = 0.7
Config.TabletTargetWidth               = 0.7

Config.Cleaning                        = true
Config.JunkObjects                     = {
    'qs_dust_prop_01',
    'qs_dust_prop_01',
    'qs_garbage_prop_01',
    'qs_garbage_prop_02',
    'qs_garbage_prop_03'
}
Config.JunkObjectTime                  = 10 * 60 * 1000 -- 10 minutes
Config.MaxJunkPerHouse                 = 10

-- Garbage carry / bag
-- Picking up junk fills a personal bag (progress bar in F3); at max you can't clean more.
-- The button next to the bar toggles a trash bag prop in your hand.
Config.MaxGarbageCarry                 = 10 -- junk pieces the bag holds before full
Config.GarbageBag                      = {
    model = 'prop_cs_rub_binbag_01',
    bone = 28422,                     -- 28422 = right-hand prop bone (held in ONE hand)
    offset = vec3(0.1, 0.0, -0.1),
    rotation = vec3(0.0, -90.0, 0.0), -- hangs the bag straight down
}

-- Garbage dumps
-- Optional per-house dump spot (placed in the creator). Spawns a bin with a green marker;
-- press E while carrying a garbage bag to empty it.
Config.GarbageBin                      = {
    model = 'prop_bin_07d',
    drawDistance = 35.0,                      -- spawn bin / draw marker within this distance (m)
    interactDistance = 2.0,                   -- m, press-E range
    marker = {
        type = 1,                             -- 1 = cylinder
        size = vec3(1.2, 1.2, 1.0),           -- x, y, height
        zOffset = 0.0,
        color = { r = 46, g = 204, b = 113 }, -- green
        alpha = 100,                          -- 0-255
        bob = false,
    },
    dumpAnim = {
        dict = 'mp_common',
        clip = 'givetake1_a',
        duration = 1500, -- ms
    },
}

-- Cleaner Robot (autonomous cleaning furniture)
Config.CleanerRobot                    = {
    moveSpeed = 0.012, -- base movement speed (very slow)
    maxSpeed = 0.024,
    acceleration = 0.0003,
    deceleration = 0.0008,
    raycastDistance = 0.8,           -- obstacle detection range
    junkDetectRadius = 1.0,          -- radius to detect junk to clean
    maxDistanceFromDock = 12.0,      -- max travel from dock (keeps it in the house)
    cleaningTimeout = 5 * 60 * 1000, -- ms before auto-return to dock (5 min)
    randomDirectionTime = 15000,     -- ms before a random direction change
    maxStuckTime = 5000,             -- ms before it tries to unstick itself
    wobbleEnabled = true,            -- slight wobble for realism
    wobbleAmount = 0.15,             -- degrees
    wobbleSpeed = 0.08,
}

-- Illegal System (robberies / raids)
Config.RequiredCop                     = 0                       -- min police online for lockpicking
Config.PoliceJobs                      = { 'police', 'sheriff' } -- jobs counted as police

Config.EnableRobbery                   = true
Config.EnableRaid                      = true
Config.RobberyItem                     = 'lockpick'        -- item to start a robbery
Config.StomRamItem                     = 'police_stormram' -- item to start a police search
Config.RequireOwnerOnline              = true              -- owner must be online for a robbery

-- House security alarm (when upgrade 'alarm' is owned)
Config.HouseAlarmDurationMs            = 35000                              -- alarm duration (ms), then auto-stops
Config.HouseAlarmHearRange             = 80.0                               -- m from entry that players hear it
Config.HouseAlarmSoundName             = 'VEHICLES_HORNS_AMBULANCE_WARNING' -- GTA audio for PlaySoundFromCoord

-- Meta Key System
-- Physical key items whose metadata holds the house ID they unlock; entry checks the inventory.
Config.EnableMetaKey                   = true
Config.MetaKeyItem                     = 'housekey'
Config.MetaKeyCheckOnEntry             = true
Config.MetaKeyCanOpenDoor              = true -- key holders can lock/unlock doors
Config.MetaKeyCreatePrice              = 500  -- in Config.MoneyType currency

-- Default permissions for key holders (used when a house has no saved permissions).
-- Owners can still override these per-house in Management → Key Permissions.
Config.DefaultKeyPermissions           = {
    furnitureAccess = true,
    garageAccess = true,
    canBuyUpgrades = true,
    canPayBills = true, -- allow key holders to pay electricity/water/internet bills
}

-- Rental & Mortgage
Config.CreditEnable                    = true         -- enable mortgage in house contracts
Config.CreditEq                        = 0.3          -- loan collection percentage
Config.CreditTime                      = 5            -- loan collection interval (minutes)
Config.HireRenterCommand               = 'hireRenter' -- admin command to expel tenants

Config.RentTime                        = 5            -- rent interval (minutes), when RentScheduler.Mode = 'interval'
Config.EnableRentable                  = true
-- false = /realestate listings use owner 'realestate' (survive staff wipe). true = staff owns the listing.
Config.CreatedRentableHousesManageable = false

Config.RentScheduler                   = {
    Enabled = true,
    Mode = 'monthly_utc_anniversary', -- 'interval' | 'monthly_utc_anniversary'
    PollMinutes = 5,                  -- how often due rents are checked (monthly mode only)
}

-- Banking / MyHome / VIP apps (server/custom/integrations/apps.lua)
-- Empty AllowedResources = any server resource may call the exports.
-- Fill it with resource names if you want to lock the payment/VIP APIs.
Config.HousingApps                     = {
    AllowedResources = {
        -- 'renewed-banking',
        -- 'myhome',
        -- 'vip',
    },
    NotifyPlayerOnExternalPayment = true,
    SkipAutoChargeOnExternalPay = true,
}

Config.Bills                           = {
    Enabled = true,
    IntervalHours = 1,
    Electricity = {
        kilowattPerHour = 1.5,   -- kW/h consumed when lights are on
        pricePerKilowatt = 50,   -- $ per kW
        airConditionerCost = 35, -- extra $ per running AC each bill. 0 = disable
    },
    RandomRanges = {             -- random bill amounts
        water = { min = 30, max = 150 },
        internet = { min = 80, max = 300 }
    },
    -- Auto eviction: removes the owner after X unpaid bills (resets ownership of inactive homes).
    -- Careful: unpaid rented homes lose ownership too.
    AutoEviction = {
        Enabled = true,
        MaxUnpaidBills = 400,                            -- default 400 = 20 days (1 hour = 1 bill)
        NotifyOwnerAtBills = { 30, 100, 200, 300, 400 }, -- notify owner at these unpaid counts
        NotifyOnEviction = true,
    }
}

-- Paid bills/rents are auto-deleted after a while so they don't clutter the database.
Config.Cleanup                         = {
    Enabled = true,
    IntervalHours = 1, -- how often to run cleanup (hours)
    Bills = {
        KeepDays = 30, -- keep paid bills for X days
    },
    Rent = {
        KeepDays = 30, -- keep paid rent records for X days
    }
}

-- Show/hide each management button.
Config.ManagementButtons               = {
    wardrobe        = true,
    storage         = true,
    charge          = true, -- qs-smartphone battery housing chargers
    delivery        = true, -- IKEA delivery point
    music           = true,
    decorate        = true,
    rent            = true,
    cancelRent      = true,
    sellBank        = true,
    sellPlayer      = true,
    cancelSellHouse = true,
    transferHouse   = true,
    leave           = true,
    toggleDoor      = true,
    fixDoor         = true,
    changeTheme     = true,
    createMetaKey   = true, -- requires Config.EnableMetaKey = true
}

-- Music played by the house menu Music button. Files live in music/ inside this resource;
-- add your own .mp3/.ogg there and list them here. Internet links are not supported.
Config.HouseMusicTracks                = {
    { label = 'Sunshine on my Sleeve', file = 'sunshine_on_my_sleeve.mp3' },
    { label = 'Long Way Home',         file = 'long_way_home.mp3' },
    { label = 'Neon Horizon',          file = 'neon_horizon.mp3' },
}

Config.DoorBellSounds                  = {
    { label = 'Türklingel',   value = 'doorbell' },
    { label = 'Türklingel 2', value = 'doorbell2' },
    { label = 'Türklingel 3', value = 'doorbell3' },
    { label = 'Türklingel 4', value = 'doorbell4' },
    { label = 'Türklingel 5', value = 'doorbell5' },
    { label = 'Türklingel 6', value = 'doorbell6' },
    { label = 'Türklingel 7', value = 'doorbell7' }
}

-- Decoration & Stash
Config.SpawnDistance                   = 100.0 -- object spawn radius (m)
Config.MaximumDistanceForDecorate      = 350.0 -- max decorate distance, or false to disable
Config.DecorateOnlyAccessForOwner      = true

Config.DefaultStashData                = { -- default house stash size
    maxweight = 1000000,
    slots = 30,
}

Config.Music                           = 'decorate' -- false to disable music
Config.MusicVolume                     = 0.05       -- 0.0–1.0

-- Shells & Interior Models
-- Available interior shells (MLO replacements or instanced); each may set a custom stash.
Config.Shells                          = {
    -- SubhamPRO Colab Shells
    {
        model = 'mv_sh_01_subhampro_tebex_io',
        stash = { maxweight = 1000000, slots = 5 },
        shower = {
            ptfxOffset = vec3(-6.0, 15.639, 2.300),
            animationOffset = vec4(-6.0, 15.639, 1.112, 260.764)
        },
        sink = {
            ptfxOffset = vec3(-6.2, 12.620, 1.08),
            animationOffset = vec4(-5.688, 12.683, 1.040, 176.396),
        },
        cooking = {
            animationOffset = vec4(2.283, 2.628, 1.040, 20.58),
            recipes = Config.CookingRecipes
        },
        toilet = {
            -- default (-5.720, 13.954, 1.040, 136.999
            ptfxOffset = vec3(-5.720, 13.954, 1.040),
            animationOffset = vec4(-5.8, 13.918, 0.872, 180.427),
        }
    },
    {
        model = 'mv_sh_02_subhampro_tebex_io',
        stash = { maxweight = 1000000, slots = 5 },
        shower = {
            ptfxOffset = vec3(-0.740, -5.059, 4.939),
            animationOffset = vec4(-0.740, -5.059, 3.739, -95.915)
        },
        sink = {
            ptfxOffset = vec3(0.955, -2.797, 3.698),
            animationOffset = vec4(0.955, -2.797, 3.698, -3.518),
        },
        cooking = {
            animationOffset = vec4(-2.344, -3.053, 3.698, -1.552),
            recipes = Config.CookingRecipes
        },
        toilet = {
            ptfxOffset = vec3(-0.352, -3.046, 3.698),
            animationOffset = vec4(-0.352, -3.046, 3.698, -183.579),
        }
    },
    { model = 'm_sh_01_subhampro_tebex_io', stash = { maxweight = 1000000, slots = 5 } },
    { model = 'm_sh_02_subhampro_tebex_io', stash = { maxweight = 1000000, slots = 5 } },
    { model = 'm_sh_03_subhampro_tebex_io', stash = { maxweight = 1000000, slots = 5 } },
    {
        model = 'm_sh_04_subhampro_tebex_io',
        stash = { maxweight = 1000000, slots = 5 },
        shower = {
            ptfxOffset = vec3(-1.540, 12.319, 2.500),
            animationOffset = vec4(-1.540, 12.319, 1.335, -273.424)
        },
        sink = {
            ptfxOffset = vec3(2.616, 11.784, 1.293),
            animationOffset = vec4(2.616, 11.784, 1.293, -268.504),
        },
        toilet = {
            ptfxOffset = vec3(0.327, 10.127, 2.015),
            animationOffset = vec4(0.437, 10.760, 1.293, -86.416),
        }
    },
    {
        model = 'm_sh_05_subhampro_tebex_io',
        stash = { maxweight = 1000000, slots = 5 },
        shower = {
            ptfxOffset = vec3(11.600, 0.673, 2.242),
            animationOffset = vec4(11.600, 0.673, 1.042, -2.045)
        },
        sink = {
            ptfxOffset = vec3(8.135, 5.857, 1.055),
            animationOffset = vec4(8.135, 5.857, 1.055, -267.979),
        },
        toilet = {
            ptfxOffset = vec3(11.048, 6.612, 1.378),
            animationOffset = vec4(11.026, 5.858, 1.042, 89.050),
        }
    },
    { model = 'm_sh_06_subhampro_tebex_io', stash = { maxweight = 1000000, slots = 5 } },
    {
        model = 'm_sh_07_subhampro_tebex_io',
        stash = { maxweight = 1000000, slots = 5 },
        shower = {
            ptfxOffset = vec3(0.418, 10.911, 2.443),
            animationOffset = vec4(0.418, 10.911, 1.243, -357.594)
        },
        cooking = {
            animationOffset = vec4(7.377, -12.090, 1.182, -90.973),
            recipes = Config.CookingRecipes
        }
    },
    {
        model = 'm_sh_08_subhampro_tebex_io',
        stash = { maxweight = 1000000, slots = 5 },
        shower = {
            ptfxOffset = vec3(8.148, 6.933, 10.028),
            animationOffset = vec4(8.148, 6.933, 11.828, -357.893)
        },
        sink = {
            ptfxOffset = vec3(2.568, 10.106, 11.828),
            animationOffset = vec4(2.568, 10.106, 11.828, -270.582),
        },
        cooking = {
            animationOffset = vec4(-3.333, 2.839, 7.396, -84.002),
            recipes = Config.CookingRecipes
        },
        toilet = {
            ptfxOffset = vec3(-0.677, 9.846, 12.319),
            animationOffset = vec4(-0.173, 9.804, 11.828, 175.883),
        }
    },
    {
        model = 'm_sh_09_subhampro_tebex_io',
        stash = { maxweight = 1000000, slots = 5 },
        shower = {
            ptfxOffset = vec3(-10.636, 1.814, 3.0),
            animationOffset = vec4(-10.636, 1.814, 1.837, -264.619)
        },
        sink = {
            ptfxOffset = vec3(-7.883, 5.023, 1.795),
            animationOffset = vec4(-7.883, 5.023, 1.795, -270.620),
        },
        cooking = {
            animationOffset = vec4(-1.818, 16.028, 1.795, -0.140),
            recipes = Config.CookingRecipes
        },
        toilet = {
            ptfxOffset = vec3(-8.010, 1.430, 1.795),
            animationOffset = vec4(-8.010, 1.430, 1.795, -90.884),
        }
    },

    -- NavyPanda Colab Shells
    { model = 'd3_shell_shellv1',           stash = { maxweight = 1000000, slots = 5 } },
    { model = 'd3_shell_shellv2',           stash = { maxweight = 1000000, slots = 5 } },
    { model = 'd3_shell_shellv3',           stash = { maxweight = 1000000, slots = 5 } },

    -- Maruii Colab Shells
    { model = 'mv13_shell_demo1',           stash = { maxweight = 1000000, slots = 5 } },
    { model = 'mv13_shell_demo2',           stash = { maxweight = 1000000, slots = 5 } },
    { model = 'mv13_shell_demo3',           stash = { maxweight = 1000000, slots = 5 } },
}

Config.DeliveriesEnabled               = true                  -- food delivery system
Config.DancersEnabled                  = true                  -- private dancer system
Config.IkeaDeliveryEnabled             = true                  -- delayed IKEA furniture delivery
Config.IkeaDeliveryDelayMinutes        = 0.1                   -- minutes before IKEA orders are collectible
Config.IkeaDeliveryStatusCheckMs       = 15000                 -- server poll interval for pending IKEA orders
Config.IkeaDeliveryBoxModel            = 'hei_prop_heist_box'  -- delivery crate model
Config.IkeaDeliveryPedModel            = 's_m_m_dockwork_01'   -- delivery ped model
Config.IkeaDeliveryPedAnim             = {                     -- delivery ped box-carry animation
    dict = 'anim@heists@box_carry@',
    name = 'idle'
}
Config.IkeaDeliveryPedAttach           = { -- delivery box attach offsets for ped hand
    bone = 60309,
    pos = vec3(0.025, 0.08, 0.255),
    rot = vec3(-145.0, 290.0, 0.0)
}
Config.PedStreaming                    = {
    -- Global fallback for any streamed ped
    default = {
        spawnDistance = 70.0,
        despawnDistance = 85.0
    },
    -- Realtor NPC in housebrowser
    realEstate = {
        spawnDistance = 70.0,
        despawnDistance = 85.0
    },
    -- Robbery sell NPC
    robbery = {
        spawnDistance = 70.0,
        despawnDistance = 85.0
    },
    -- Dancers placed in houses
    dancers = {
        spawnDistance = 35.0,
        despawnDistance = 45.0
    },
    -- IKEA delivery worker ped
    ikeaDelivery = {
        spawnDistance = 55.0,
        despawnDistance = 65.0
    },
}

Config.Deliveries                      = {
    {
        title = 'Urban Sandwich',
        description = 'Frisch zubereitete Sandwiches, einfach, schnell und immer lecker',
        price = 80,
        items = {
            'sandwich'
        },
        -- deliveryTime (minutes): a number = fixed, or { min, max } = random.
        deliveryTime = 0.05
        -- deliveryTime = 7 -- fixed 7 minutes
    },

    {
        title = 'Burger Shot',
        description = 'Klassische Burger, Pommes und Fast Food',
        price = 120,
        items = {
            'burger',
            'fries'
        },
        deliveryTime = { min = 2, max = 4 }
    },

    {
        title = 'Tierhandlung',
        description = 'Futter, Wasser und das Wichtigste für deine Haustiere',
        price = 120,
        items = {
            'pet_food',
            'pet_water'
        },
        deliveryTime = { min = 2, max = 4 }
    },

    {
        title = 'Pizza This',
        description = 'Heiße Pizza direkt an deine Tür geliefert',
        price = 150,
        items = {
            'pizza_slice'
        },
        deliveryTime = { min = 3, max = 5 }
    },

    {
        title = 'Bean Machine',
        description = 'Frischer Kaffee und süßes Gebäck',
        price = 90,
        items = {
            'coffee',
            'donut'
        },
        deliveryTime = { min = 1, max = 3 }
    },

    {
        title = 'Cluckin Bell',
        description = 'Schnelle Hähnchengerichte für hungrige Bürger',
        price = 110,
        items = {
            'chickenwrap'
        },
        deliveryTime = { min = 2, max = 4 }
    },

    {
        title = 'Up-n-Atom',
        description = 'Atomare Burger mit explosivem Geschmack',
        price = 140,
        items = {
            'burger',
            'cola'
        },
        deliveryTime = { min = 3, max = 6 }
    },

    {
        title = 'Taco Bomb',
        description = 'Mexikanisches Essen mit extra Schärfe',
        price = 130,
        items = {
            'taco'
        },
        deliveryTime = { min = 2, max = 5 }
    },

    {
        title = 'Healthy Life',
        description = 'Gesunde Gerichte und frische Salate',
        price = 160,
        items = {
            'salad',
            'water'
        },
        deliveryTime = { min = 3, max = 6 }
    }
}

Config.Dancers                         = {
    {
        title = 'Valentina Rouge',
        description = 'Eine Luxus-Escort, bekannt für Eleganz, Charme und eine exklusive private Show der Extraklasse.',
        price = 1350,
        pedModel = 'csb_stripper_01',
        anim = {
            dict = 'mp_safehouse',
            name = 'lap_dance_girl'
        },
        image = Config.ImagePath .. 'dancers/csb_stripper_01.png',
        time = 40 * 60 * 1000, -- 40 minutes
        deliveryTime = { min = 3, max = 8 }
    },
    {
        title = 'Velvet Rose',
        description = 'Eine erfahrene Privattänzerin, die genau weiß, wie man Stimmung macht.',
        price = 700,
        pedModel = 's_f_y_stripper_01',
        anim = {
            dict = 'mp_safehouse',
            name = 'lap_dance_girl'
        },
        image = Config.ImagePath .. 'dancers/s_f_y_stripper_01.png',
        time = 10 * 60 * 1000, -- 10 minutes
        --deliveryTime = 0.05
        deliveryTime = { min = 3, max = 10 }
    },
    {
        title = 'Raul',
        description = 'Ein geheimnisvoller Tänzer mit überraschenden Moves und einer langen, unvergesslichen Show.',
        price = 850,
        pedModel = 'a_m_m_tranvest_01',
        anim = {
            dict = 'mp_safehouse',
            name = 'lap_dance_girl'
        },
        image = Config.ImagePath .. 'dancers/a_m_m_tranvest_01.png',
        time = 70 * 60 * 1000, -- 70 minutes
        deliveryTime = { min = 2, max = 6 }
    },
    {
        title = 'Scarlet Desire',
        description = 'Eine Premium-Tänzerin mit einer exklusiven und unvergesslichen Privatshow.',
        price = 1500,
        pedModel = 's_f_y_stripper_02',
        anim = {
            dict = 'mp_safehouse',
            name = 'lap_dance_girl'
        },
        image = Config.ImagePath .. 'dancers/s_f_y_stripper_02.png',
        time = 15 * 60 * 1000, -- 15 minutes
        deliveryTime = { min = 2, max = 8 }
    },
    {
        title = 'Candy Blaze',
        description = 'Eine kühne, verführerische Performerin, bekannt für ihre feurige Art und unvergessliche Privatshows.',
        price = 900,
        pedModel = 'csb_stripper_02',
        anim = {
            dict = 'mp_safehouse',
            name = 'lap_dance_girl'
        },
        image = Config.ImagePath .. 'dancers/csb_stripper_02.png',
        time = 30 * 60 * 1000, -- 30 minutes
        deliveryTime = { min = 2, max = 6 }
    },
    {
        title = 'Turbo Tammy',
        description = 'Schnell, günstig und überraschend energiegeladen. Turbo Tammy bringt chaotische Tanzmoves mit.',
        price = 350,
        pedModel = 'a_f_m_fatcult_01',
        anim = {
            dict = 'mp_safehouse',
            name = 'lap_dance_girl'
        },
        image = Config.ImagePath .. 'dancers/a_f_m_fatcult_01.png',
        time = 20 * 60 * 1000, -- 20 minutes
        deliveryTime = { min = 1, max = 3 }
    },
    {
        title = 'Señorita Ricardo',
        description = 'Eine selbstbewusste Tanzlegende mit gewagten Moves und unvergesslicher Ausstrahlung.',
        price = 920,
        pedModel = 'a_f_m_bodybuild_01',
        anim = {
            dict = 'mp_safehouse',
            name = 'lap_dance_girl'
        },
        image = Config.ImagePath .. 'dancers/a_f_m_bodybuild_01.png',
        time = 20 * 60 * 1000, -- 20 minutes
        deliveryTime = { min = 1, max = 3 }
    },
    {
        title = 'Dr. Lola Sin',
        description = 'Eine verführerische Doktor-Tänzerin mit einer Vorliebe für exotische Fantasien.',
        price = 950,
        pedModel = 'mp_f_cocaine_01',
        anim = {
            dict = 'mp_safehouse',
            name = 'lap_dance_girl'
        },
        image = Config.ImagePath .. 'dancers/mp_f_cocaine_01.png',
        time = 35 * 60 * 1000, -- 35 minutes
        deliveryTime = { min = 2, max = 6 }
    }
}

Config.CookingRecipes                  = {
    {
        title = 'Toast',
        description = 'Einfaches geröstetes Brot. Schnell und leicht zubereitet.',
        ingredients = {
            ['bread'] = 1,
        },
        rewards = {
            ['toast'] = 1,
        },
        time = 35000
    },
    {
        title = 'Sandwich',
        description = 'Ein klassisches hausgemachtes Sandwich, in Sekunden zubereitet.',
        ingredients = {
            ['bread'] = 2,
            ['cheese'] = 1,
        },
        rewards = {
            ['sandwich'] = 1,
        },
        time = 26000
    },
    {
        title = 'Hotdog',
        description = 'Schnell gegrillte Wurst in einem weichen Brötchen.',
        ingredients = {
            ['bread'] = 1,
            ['sausage'] = 1,
        },
        rewards = {
            ['hotdog'] = 1,
        },
        time = 26000
    },
    {
        title = 'Cheeseburger',
        description = 'Saftiger Burger mit geschmolzenem Käse, schnell zu Hause zubereitet.',
        ingredients = {
            ['bread'] = 1,
            ['meat'] = 1,
            ['cheese'] = 1,
        },
        rewards = {
            ['burger'] = 1,
        },
        time = 27000
    },
    {
        title = 'Pasta',
        description = 'Einfaches Nudelgericht mit schlichter Tomatensoße.',
        ingredients = {
            ['pasta'] = 1,
            ['tomato'] = 2,
        },
        rewards = {
            ['pasta_plate'] = 1,
        },
        time = 18000
    },
    {
        title = 'Pizza',
        description = 'Frische hausgemachte Pizza, direkt aus dem Ofen.',
        ingredients = {
            ['dough'] = 1,
            ['cheese'] = 2,
            ['tomato'] = 2,
        },
        rewards = {
            ['pizza'] = 1,
        },
        time = 29000
    },
    {
        title = 'Gegrilltes Steak',
        description = 'Perfekt gegrilltes Steak, in wenigen Minuten fertig.',
        ingredients = {
            ['meat'] = 2,
        },
        rewards = {
            ['steak'] = 1,
        },
        time = 28000
    },

    {
        title = 'Hähnchengericht',
        description = 'Schnelles Brathähnchen-Gericht, sättigend und lecker.',
        ingredients = {
            ['chicken'] = 1,
            ['spices'] = 1,
        },
        rewards = {
            ['chicken_meal'] = 1,
        },
        time = 29000
    },

    {
        title = 'Luxus-Dinner',
        description = 'Hochwertiges hausgemachtes Abendessen, überraschend schnell zubereitet.',
        ingredients = {
            ['meat'] = 2,
            ['wine'] = 1,
            ['spices'] = 2,
        },
        rewards = {
            ['luxury_dinner'] = 1,
        },
        time = 10000
    },
    {
        title = 'Salat',
        description = 'Frischer und gesunder hausgemachter Salat. Leicht und erfrischend.',
        ingredients = {
            ['lettuce'] = 1,
            ['tomato'] = 1,
        },
        rewards = {
            ['salad'] = 1,
        },
        time = 5000
    },

    {
        title = 'Omelett',
        description = 'Einfaches Omelett, in wenigen Minuten gebraten. Perfekt zum Frühstück.',
        ingredients = {
            ['egg'] = 2,
            ['cheese'] = 1,
        },
        rewards = {
            ['omelette'] = 1,
        },
        time = 36000
    },

    {
        title = 'Fish & Chips',
        description = 'Knuspriger frittierter Fisch mit goldenen Pommes. Ein klassisches Wohlfühlessen.',
        ingredients = {
            ['fish'] = 1,
            ['potato'] = 2,
        },
        rewards = {
            ['fish_chips'] = 1,
        },
        time = 29000
    }
}

Config.Robbery                         = {
    enabled = true,
    sell = {
        enabled = true,
        location = vec4(40.167038, -1022.545044, 29.515747, 68.031494),
        pedModel = 'g_m_m_chigoon_02',
        anim = {
            dict = 'anim@amb@business@bgen@bgen_no_work@',
            name = 'stand_phone_phoneputdown_idle_nowork'
        },
        blip = {
            enabled = true,
            sprite = 176,
            color = 4,
            scale = 0.7,
            display = 4,
            highDetail = true,
            text = 'Robbery Sell'
        },
        price = 0.1 -- 10% of the price
    }
}

Config.RealeStateNPC                   = {
    enabled = true,

    location = vec4(-253.978027, -970.457153, 31.217529, 161.574799), -- NPC coords

    pedModel = 'a_m_m_business_01',

    anim = {
        dict = 'amb@world_human_stand_guard@male@idle_a',
        name = 'idle_a'
    },

    blip = {
        enabled = true,
        sprite  = 374, -- Real Estate icon
        color   = 3,
        scale   = 0.8,
        text    = 'Real Estate'
    }
}

Config.HouseBrowserCommand             = true

-- Insurance Integration [AUTO] (detects if 'm-insurance' is running)
Config.MInsurance                      = GetResourceState('m-insurance') == 'started' -- [AUTO]

-- Shared Export: provides shell data to other scripts. [CORE]
exports('getShells', function()
    return Config.Shells
end)

-- World Objects: Houses (static exterior props; extend as needed)
Config.HouseObjects                = {
    [1]  = { model = 'lf_house_04_' },
    [2]  = { model = 'lf_house_05_' },
    [3]  = { model = 'lf_house_07_' },
    [4]  = { model = 'lf_house_08_' },
    [5]  = { model = 'lf_house_09_' },
    [6]  = { model = 'lf_house_10_' },
    [7]  = { model = 'lf_house_11_' },
    [8]  = { model = 'lf_house_13_' },
    [9]  = { model = 'lf_house_15_' },
    [10] = { model = 'lf_house_16_' },
    [11] = { model = 'lf_house_17_' },
    [12] = { model = 'lf_house_18_' },
    [13] = { model = 'lf_house_19_' },
    [14] = { model = 'lf_house_20_' },
}

-- World Objects: Islands (floating/island props for special placements)
Config.Islands                     = {
    [1] = { model = 'qs_pineisland_01' },
    [2] = { model = 'qs_pineisland_02' },
    [3] = { model = 'qs_pineisland_03' },
    [4] = { model = 'qs_treeisland_01' },
    [5] = { model = 'qs_treeisland_02' },
    [6] = { model = 'qs_treeisland_03' },
    [7] = { model = 'qs_tropiisland_01' },
    [8] = { model = 'qs_tropiisland_02' },
    [9] = { model = 'qs_tropiisland_03' },
    -- Subham Collections
    [10] = { model = 'qs_island_01' },
    [11] = { model = 'qs_island_02' },
    [12] = { model = 'qs_island_03' },
    [13] = { model = 'qs_island_04' },
    [14] = { model = 'qs_island_05' },
    [15] = { model = 'qs_island_06' },
    [16] = { model = 'qs_island_07' },
}

-- IPL Interiors & Themes
-- Preconfigured IPL entries (coords, themes, stash). For bob74_ipl entries, `export` returns the IPL object.
Config.IplData                     = {
    {
        -- Apartment
        export       = function()
            return exports['bob74_ipl']:GetExecApartment1Object()
        end,
        defaultTheme = 'seductive',
        themes       = {
            { label = 'Modern',     value = 'modern',     price = 500, image = Config.ImagePath .. 'management/themes/apartment/modern.png' },
            { label = 'Düster',      value = 'moody',      price = 500, image = Config.ImagePath .. 'management/themes/apartment/moody.png' },
            { label = 'Lebendig',    value = 'vibrant',    price = 500, image = Config.ImagePath .. 'management/themes/apartment/vibrant.png' },
            { label = 'Monochrom', value = 'monochrome', price = 500, image = Config.ImagePath .. 'management/themes/apartment/monochrome.png' },
            { label = 'Verführerisch',  value = 'seductive',  price = 500, image = Config.ImagePath .. 'management/themes/apartment/seductive.png' },
            { label = 'Königlich',      value = 'regal',      price = 500, image = Config.ImagePath .. 'management/themes/apartment/regal.png' },
            { label = 'Aqua',       value = 'aqua',       price = 500, image = Config.ImagePath .. 'management/themes/apartment/aqua.png' },
            -- { label = 'Scharf',   value = 'sharp',      price = 500, image = './assets/img/management/themes/apartment/sharp.png' }
        },
        exitCoords   = vec3(-787.44, 315.81, 217.64),
        iplCoords    = vec3(-787.78050000, 334.92320000, 215.83840000),
        stash        = { maxweight = 1000000, slots = 10 },
        shower       = {
            ptfxOffset = vec3(0.760, 15.928, 5.837),
            animationOffset = vec4(0.760, 15.928, 4.637, 175.785)
        },
        sink         = {
            ptfxOffset = vec3(-3.025, 17.0, 4.579),
            animationOffset = vec4(-2.561, 17.011, 4.600, 175.747),
        },
        cooking      = {
            animationOffset = vec4(-5.337, -5.332, 1.200, 91.176),
            recipes = Config.CookingRecipes
        },
        toilet       = {
            ptfxOffset = vec3(-2.954, 19.387, 5.113),
            animationOffset = vec4(-2.249, 19.414, 4.600, 177.101),
        },
        -- Map telescope you can look through (scope) in this interior.
        telescope    = vec4(-789.081, 343.073, 216.436, 253.0),
    },
    {
        -- Office
        export       = function()
            return exports['bob74_ipl']:GetFinanceOffice1Object()
        end,
        defaultTheme = 'warm',
        themes       = {
            { label = 'Warm',         value = 'warm',         price = 500, image = Config.ImagePath .. 'management/themes/office/warm.png' },
            { label = 'Klassisch',    value = 'classical',    price = 500, image = Config.ImagePath .. 'management/themes/office/classical.png' },
            { label = 'Vintage',      value = 'vintage',      price = 500, image = Config.ImagePath .. 'management/themes/office/vintage.png' },
            { label = 'Kontrast',     value = 'contrast',     price = 500, image = Config.ImagePath .. 'management/themes/office/contrast.png' },
            { label = 'Satt',         value = 'rich',         price = 500, image = Config.ImagePath .. 'management/themes/office/rich.png' },
            { label = 'Kühl',         value = 'cool',         price = 500, image = Config.ImagePath .. 'management/themes/office/cool.png' },
            { label = 'Eis',          value = 'ice',          price = 500, image = Config.ImagePath .. 'management/themes/office/ice.png' },
            { label = 'Konservativ', value = 'conservative', price = 500, image = Config.ImagePath .. 'management/themes/office/conservative.png' },
            { label = 'Elegant',     value = 'polished',     price = 500, image = Config.ImagePath .. 'management/themes/office/polished.png' }
        },
        exitCoords   = vec3(-141.1987, -620.913, 168.8205),
        iplCoords    = vec3(-141.1987, -620.913, 168.8205),
        stash        = { maxweight = 1000000, slots = 10 },
    },
    {
        -- Clubhouse 1
        exitCoords = vec3(1121.037354, -3152.782471, -37.074707),
        iplCoords  = vec3(1107.04, -3157.399, -37.51859),
        stash      = { maxweight = 1000000, slots = 10 },
    },
    {
        -- Clubhouse 2
        exitCoords = vec3(997.028564, -3158.136230, -38.911377),
        iplCoords  = vec3(998.4809, -3164.711, -38.90733),
        stash      = { maxweight = 1000000, slots = 10 },
    },
    {
        -- Penthouse Casino
        exitCoords = vec3(980.83, 56.51, 116.16),
        iplCoords  = vec3(976.636, 70.295, 115.164),
        stash      = { maxweight = 1000000, slots = 10 },
    },
    {
        -- NightClub Warehouse
        exitCoords = vec3(-1520.88, -2978.54, -80.45),
        iplCoords  = vec3(-1505.783, -3012.587, -80.000),
        stash      = { maxweight = 1000000, slots = 10 },
    },
    {
        -- Vehicle Warehouse
        exitCoords = vec3(956.12, -2987.24, -39.65),
        iplCoords  = vec3(994.5925, -3002.594, -39.64699),
        stash      = { maxweight = 1000000, slots = 10 },
    },
    {
        -- 2133 Mad Wayne Thunder
        exitCoords = vec3(-1289.89, 449.83, 97.9),
        iplCoords  = vec3(-1288, 440.748, 97.69459),
        stash      = { maxweight = 1000000, slots = 10 },
    },
    {
        -- 2868 Hillcrest Avenue
        exitCoords = vec3(-758.3676, 619.0331, 144.1516),
        iplCoords  = vec3(-763.107, 615.906, 144.1401),
        stash      = { maxweight = 1000000, slots = 10 },
    },
    {
        -- Del Perro Heights, Apt 7
        exitCoords = vec3(-1453.86, -517.64, 56.93),
        iplCoords  = vec3(-1477.14, -538.7499, 55.5264),
        stash      = { maxweight = 1000000, slots = 10 },
    },
    {
        -- 4 Integrity Way, Apt 28
        exitCoords = vec3(-30.5111, -595.2331, 80.0309),
        iplCoords  = vec3(-9.9887, -582.3750, 79.4308),
        stash      = { maxweight = 1000000, slots = 10 },
    },
    {
        -- 4 Integrity Way, Apt 30
        exitCoords = vec3(-18.4784, -591.8953, 90.1148),
        iplCoords  = vec3(-29.0499, -574.6309, 88.7123),
        stash      = { maxweight = 1000000, slots = 10 },
    },
    {
        -- Eclipse Towers, Apt 3
        exitCoords = vec3(-785.2117, 323.7787, 211.9972),
        iplCoords  = vec3(-773.407, 341.766, 211.397),
        stash      = { maxweight = 1000000, slots = 10 },
    },
    --Uncomment if you're going to use the experimental version
    --[[     {
        -- 3717 Mansion 1
        exitCoords = vec3(537.4049072265625, 749.0591430664062, 202.4766540527344),
        iplCoords  = vec3(533.525269, 725.169250, 202.293823),
        stash      = { maxweight = 1000000, slots = 10 },
        zone       = {
            points = {
                vec3(546.3588256835938, 809.3697509765625, 200.2849273681641),
                vec3(605.490478515625, 768.5374755859375, 203.1336212158203),
                vec3(540.7081909179688, 663.1214599609375, 162.0594940185547),
                vec3(466.2291259765625, 740.6036376953125, 198.61166381835935)

            }
        }
    },
    {
        -- 3717 Mansion 2
        exitCoords = vec3(-1666.8931884765625, 477.24078369140625, 129.33653259277344),
        iplCoords  = vec3(-1630.219727, 469.938477, 129.131836),
        stash      = { maxweight = 1000000, slots = 10 },
        zone       = {
            points = {
                vec3(-1709.6185302734375, 489.9075927734375, 129.32821655273438),
                vec3(-1643.3818359375, 528.0819091796875, 129.74615478515625),
                vec3(-1586.5408935546875, 427.3875122070313, 107.04544830322266),
                vec3(-1669.523193359375, 391.99224853515625, 89.07738494873047)
            }
        }
    },
    {
        -- 3717 Mansion 3
        exitCoords = vec3(-2587.67724609375, 1911.02001953125, 167.4906005859375),
        iplCoords  = vec3(-2602.984619, 1874.663696, 167.296753),
        stash      = { maxweight = 1000000, slots = 10 },
        zone       = {
            points = {
                vec3(-2610.777099609375, 1940.5137939453127, 171.35894775390625),
                vec3(-2531.7802734375, 1935.3734130859375, 171.43614196777344),
                vec3(-2548.482177734375, 1858.4361572265625, 171.41339111328125),
                vec3(-2665.338623046875, 1859.841552734375, 171.62115478515625)
            }
        }
    }, ]]
}

-- Construction System
-- Timed/animated construction zones with worker NPCs.
-- Durations are script-interpreted; don't change the units unless you know how they're read.
Config.Construction                = false -- enable construction timer/animations?

---@type table<string, Construction>
Config.Constructions               = { -- per-model presets
    ['lf_house_04_'] = {
        duration = 10 * 60,
        model = 'prop_pighouse2', -- temporary construction model
        peds = {                  -- worker NPCs (add as needed)
            { model = 's_m_m_dockwork_01', offsets = vec3(0.0, 0.3, 0.0), heading = 65.54,  anim = 'base',   dict = 'anim@amb@office@boardroom@boss@male@' },
            { model = 's_m_m_gardener_01', offsets = vec3(1.0, 2.0, 0.0), heading = 179.27, anim = 'idle_a', dict = 'amb@world_human_picnic@female@idle_a' },
        }
    },
    ['lf_house_05_'] = {
        duration = 10 * 60,
        model = 'prop_pighouse2',
        peds = {
            { model = 's_m_m_dockwork_01', offsets = vec3(0.0, 0.3, 0.0), heading = 65.54,  anim = 'base',   dict = 'anim@amb@office@boardroom@boss@male@' },
            { model = 's_m_m_gardener_01', offsets = vec3(1.0, 2.0, 0.0), heading = 179.27, anim = 'idle_a', dict = 'amb@world_human_picnic@female@idle_a' },
        }
    },
    ['lf_house_07_'] = {
        duration = 10 * 60,
        model = 'prop_pighouse2',
        peds = {
            { model = 's_m_m_dockwork_01', offsets = vec3(0.0, 0.3, 0.0), heading = 65.54,  anim = 'base',   dict = 'anim@amb@office@boardroom@boss@male@' },
            { model = 's_m_m_gardener_01', offsets = vec3(1.0, 2.0, 0.0), heading = 179.27, anim = 'idle_a', dict = 'amb@world_human_picnic@female@idle_a' },
        }
    },
    ['lf_house_08_'] = {
        duration = 10 * 60,
        model = 'prop_pighouse2',
        peds = {
            { model = 's_m_m_dockwork_01', offsets = vec3(0.0, 0.3, 0.0), heading = 65.54,  anim = 'base',   dict = 'anim@amb@office@boardroom@boss@male@' },
            { model = 's_m_m_gardener_01', offsets = vec3(1.0, 2.0, 0.0), heading = 179.27, anim = 'idle_a', dict = 'amb@world_human_picnic@female@idle_a' },
        }
    },
    ['lf_house_09_'] = {
        duration = 10 * 60,
        model = 'prop_pighouse2',
        peds = {
            { model = 's_m_m_dockwork_01', offsets = vec3(0.0, 0.3, 0.0), heading = 65.54,  anim = 'base',   dict = 'anim@amb@office@boardroom@boss@male@' },
            { model = 's_m_m_gardener_01', offsets = vec3(1.0, 2.0, 0.0), heading = 179.27, anim = 'idle_a', dict = 'amb@world_human_picnic@female@idle_a' },
        }
    },
    ['lf_house_10_'] = {
        duration = 10 * 60,
        model = 'prop_pighouse2',
        peds = {
            { model = 's_m_m_dockwork_01', offsets = vec3(0.0, 0.3, 0.0), heading = 65.54,  anim = 'base',   dict = 'anim@amb@office@boardroom@boss@male@' },
            { model = 's_m_m_gardener_01', offsets = vec3(1.0, 2.0, 0.0), heading = 179.27, anim = 'idle_a', dict = 'amb@world_human_picnic@female@idle_a' },
        }
    },
    ['lf_house_11_'] = {
        duration = 10 * 60,
        model = 'prop_pighouse2',
        peds = {
            { model = 's_m_m_dockwork_01', offsets = vec3(0.0, 0.3, 0.0), heading = 65.54,  anim = 'base',   dict = 'anim@amb@office@boardroom@boss@male@' },
            { model = 's_m_m_gardener_01', offsets = vec3(1.0, 2.0, 0.0), heading = 179.27, anim = 'idle_a', dict = 'amb@world_human_picnic@female@idle_a' },
        }
    },
    ['lf_house_13_'] = {
        duration = 10 * 60,
        model = 'prop_pighouse2',
        peds = {
            { model = 's_m_m_dockwork_01', offsets = vec3(0.0, 0.3, 0.0), heading = 65.54,  anim = 'base',   dict = 'anim@amb@office@boardroom@boss@male@' },
            { model = 's_m_m_gardener_01', offsets = vec3(1.0, 2.0, 0.0), heading = 179.27, anim = 'idle_a', dict = 'amb@world_human_picnic@female@idle_a' },
        }
    },
    ['lf_house_15_'] = {
        duration = 10 * 60,
        model = 'prop_pighouse2',
        peds = {
            { model = 's_m_m_dockwork_01', offsets = vec3(0.0, 0.3, 0.0), heading = 65.54,  anim = 'base',   dict = 'anim@amb@office@boardroom@boss@male@' },
            { model = 's_m_m_gardener_01', offsets = vec3(1.0, 2.0, 0.0), heading = 179.27, anim = 'idle_a', dict = 'amb@world_human_picnic@female@idle_a' },
        }
    },
    ['lf_house_16_'] = {
        duration = 10 * 60,
        model = 'prop_pighouse2',
        peds = {
            { model = 's_m_m_dockwork_01', offsets = vec3(0.0, 0.3, 0.0), heading = 65.54,  anim = 'base',   dict = 'anim@amb@office@boardroom@boss@male@' },
            { model = 's_m_m_gardener_01', offsets = vec3(1.0, 2.0, 0.0), heading = 179.27, anim = 'idle_a', dict = 'amb@world_human_picnic@female@idle_a' },
        }
    },
    ['lf_house_17_'] = {
        duration = 10 * 60,
        model = 'prop_pighouse2',
        peds = {
            { model = 's_m_m_dockwork_01', offsets = vec3(0.0, 0.3, 0.0), heading = 65.54,  anim = 'base',   dict = 'anim@amb@office@boardroom@boss@male@' },
            { model = 's_m_m_gardener_01', offsets = vec3(1.0, 2.0, 0.0), heading = 179.27, anim = 'idle_a', dict = 'amb@world_human_picnic@female@idle_a' },
        }
    },
    ['lf_house_18_'] = {
        duration = 10 * 60,
        model = 'prop_pighouse2',
        peds = {
            { model = 's_m_m_dockwork_01', offsets = vec3(0.0, 0.3, 0.0), heading = 65.54,  anim = 'base',   dict = 'anim@amb@office@boardroom@boss@male@' },
            { model = 's_m_m_gardener_01', offsets = vec3(1.0, 2.0, 0.0), heading = 179.27, anim = 'idle_a', dict = 'amb@world_human_picnic@female@idle_a' },
        }
    },
    ['lf_house_19_'] = {
        duration = 10 * 60,
        model = 'prop_pighouse2',
        peds = {
            { model = 's_m_m_dockwork_01', offsets = vec3(0.0, 0.3, 0.0), heading = 65.54,  anim = 'base',   dict = 'anim@amb@office@boardroom@boss@male@' },
            { model = 's_m_m_gardener_01', offsets = vec3(1.0, 2.0, 0.0), heading = 179.27, anim = 'idle_a', dict = 'amb@world_human_picnic@female@idle_a' },
        }
    },
    ['lf_house_20_'] = {
        duration = 10 * 60,
        model = 'prop_pighouse2',
        peds = {
            { model = 's_m_m_dockwork_01', offsets = vec3(0.0, 0.3, 0.0), heading = 65.54,  anim = 'base',   dict = 'anim@amb@office@boardroom@boss@male@' },
            { model = 's_m_m_gardener_01', offsets = vec3(1.0, 2.0, 0.0), heading = 179.27, anim = 'idle_a', dict = 'amb@world_human_picnic@female@idle_a' },
        }
    },
}

-- Shell / IPL / MLO Editor Controls (keybinds for interior edit & placement)
ActionControls                     = {
    leftClick              = { label = 'Linksklick', codes = { 24 } },
    forward                = { label = 'Vor/Zurück +/-', codes = { 33, 32 } },
    right                  = { label = 'Rechts/Links +/-', codes = { 35, 34 } },
    up                     = { label = 'Hoch/Runter +/-', codes = { 52, 51 } },
    add_point              = { label = 'Punkt hinzufügen', codes = { 24 } },
    undo_point             = { label = 'Letzten rückgängig', codes = { 25 } },
    rotate_z               = { label = 'Drehen Z +/-', codes = { 20, 73 } },
    rotate_z_scroll        = { label = 'Drehen Z +/-', codes = { 17, 16 } },
    offset_z               = { label = 'Versatz Z +/-', codes = { 44, 46 } },
    boundary_height        = { label = 'Z-Grenze +/-', codes = { 20, 73 } },
    done                   = { label = 'Fertig', codes = { 191 } },
    cancel                 = { label = 'Abbrechen', codes = { 194 } },
    arrow_left             = { label = 'Vorheriges', codes = { 174 } },
    arrow_right            = { label = 'Nächstes', codes = { 175 } },
    -- Decorate (Modern Mode)
    place_object_on_ground = { label = 'Objekt auf Boden setzen', codes = { 47 } },
    toggle_free_mode       = { label = 'Freien Modus umschalten', codes = { 167 } },
    toggle_cursor          = { label = 'Cursor umschalten', codes = { 166 } },
    toggle_editor_mode     = { label = 'Verschieben/Drehen umschalten', codes = { 311 } },
    toggle_gizmo_mode      = { label = 'Gizmo-Modus umschalten', codes = { 244 } },
    toggle_free_camera     = { label = 'Freie Kamera umschalten', codes = { 170 } },
    focus_free_camera      = { label = 'Objekt fokussieren', codes = { 49 } },
    zoom                   = { label = 'Zoom +/-', codes = { 17, 16 } },

    -- Telescope / bed help text (bottom-right instructional buttons)
    telescope_aim          = { label = 'Zielen', codes = { 1 } },
    telescope_zoom         = { label = 'Zoom', codes = { 17, 16 } },
    telescope_exit         = { label = 'Verlassen', codes = { 38 } },
    bed_getup              = { label = 'Aufstehen', codes = { 22 } },
    pet_variant            = { label = 'Variante', codes = { 172, 173 } }, -- arrow up/down
    pet_rotate             = { label = 'Drehen', codes = { 44, 38 } },    -- Q / E
    pet_play_aim           = { label = 'Zielen', codes = { 25 } },           -- right click
    pet_play_throw         = { label = 'Werfen', codes = { 24 } },         -- left click
    pet_play_cancel        = { label = 'Stopp', codes = { 73 } },          -- X

    -- DEPREACTED NEED TO CHECK
    increase_z             = { label = 'Z-Grenze +/-', codes = { 180, 181 } },
    decrease_z             = { label = 'Z-Grenze +/-', codes = { 21, 180, 181 } },
    change_shell           = { label = 'Shell wechseln +/-', codes = { 189, 190 } },
    leftApt                = { label = 'Vorheriges Apartment', codes = { 174 } },
    rightApt               = { label = 'Nächstes Apartment', codes = { 175 } },
}

-- NUI Decorate Keybinds (decoration UI, browser side)
-- Must match KeyboardEvent.key values: https://developer.mozilla.org/en-US/docs/Web/API/KeyboardEvent/key/Key_Values
Config.DecorateKeybinds            = {
    toggle_cursor          = 'F5', -- show/hide cursor
    toggle_hide_decorate   = 'F6', -- show/hide decoration UI
    place_object_on_ground = 'g',
    toggle_editor_mode     = 'k',  -- translate/rotate mode
    toggle_space_mode      = 'q',  -- world/local space
    toggle_gizmo_mode      = 'm',
    toggle_free_camera     = 'F3',
    buy_object             = 'Enter', -- confirm / buy
}

-- Door Logic (interaction distances & duplicate detection)
Config.DoorDistance                = 1.5 -- interaction distance for doors
Config.DoorDuplicateDistance       = 3.0 -- merge doors closer than this

-- Dynamic Doors & Credit Toggle
-- Dynamic doors require: setr game_enableDynamicDoorCreation "true" in server.cfg
Config.DynamicDoors                = true
Config.CreditToggleActiveInDefault = false -- default credit toggle state

-- Free Camera Options (editor/preview camera tuning)
CameraOptions                      = {
    lookSpeedX  = 1000.0, -- horizontal
    lookSpeedY  = 1000.0, -- vertical
    moveSpeed   = 20.0,   -- free-move
    climbSpeed  = 10.0,   -- up/down
    rotateSpeed = 20.0,
}

-- Custom House Creation [ADV]
-- Manual house definitions; prefer the in-game creator (F7) unless you know exactly what you're doing.
CreatingHouse                      = {} -- [CORE] runtime buffer (leave as is)

---@type table<string, House>
Config.Houses                      = { -- add manual houses here (advanced)
    -- Example (keep commented as reference):
    -- ['Test House'] = {
    --     id = 1, owned = 0, price = 0, locked = true, address = 'Nikola p1', tier = 1,
    --     coords = {
    --         enter = { x=1303.0059, y=-527.4684, z=71.4657, h=311.8610 },
    --         PolyZone = {
    --             usePolyZone = true, thickness = 25.0,
    --             points = {
    --                 { x=1303.5743, y=-500.4180, z=71.0 },
    --                 { x=1293.0419, y=-537.6561, z=71.0 },
    --                 { x=1311.5504, y=-544.9465, z=71.0 },
    --                 { x=1327.7316, y=-498.8352, z=71.0 },
    --             }
    --         },
    --         cam  = { x=1303.0059, y=-527.4684, z=71.4657, h=311.8610, yaw=-10.0 },
    --         exit = { x=1264.6019, y=-545.8494, z=27.5634, h=246.8610 },
    --         interiorCoords = { x=1266.7444, y=-544.3600, z=26.5542, w=311.8610 },
    --         shellCoords    = { x=1266.7444, y=-544.3600, z=26.5542, h=311.8610 },
    --     },
    --     garage = {
    --         max = 4, access = {},
    --         slots = {
    --             [1] = { x=-125.6479, y=-1297.6467, z=29.4452, h=93.5560 },
    --         },
    --         coords = { x=-228.8, y=-990.41, z=29.34, h=267.02 },
    --     },
    -- }
}

-- Free Mode Keys (key name -> control code, for free-move/edit modes)
Keys                               = {
    ['ESC'] = 322,
    ['F1'] = 288,
    ['F2'] = 289,
    ['F3'] = 170,
    ['F5'] = 166,
    ['F6'] = 167,
    ['F7'] = 168,
    ['F8'] = 169,
    ['F9'] = 56,
    ['F10'] = 57,
    ['~'] = 243,
    ['1'] = 157,
    ['2'] = 158,
    ['3'] = 160,
    ['4'] = 164,
    ['5'] = 165,
    ['6'] = 159,
    ['7'] = 161,
    ['8'] = 162,
    ['9'] = 163,
    ['-'] = 84,
    ['='] = 83,
    ['BACKSPACE'] = 177,
    ['TAB'] = 37,
    ['Q'] = 44,
    ['W'] = 32,
    ['E'] = 38,
    ['R'] = 45,
    ['T'] = 245,
    ['Y'] = 246,
    ['U'] = 303,
    ['P'] = 199,
    ['['] = 39,
    [']'] = 40,
    ['ENTER'] = 18,
    ['CAPS'] = 137,
    ['A'] = 34,
    ['S'] = 8,
    ['D'] = 9,
    ['F'] = 23,
    ['G'] = 47,
    ['H'] = 74,
    ['K'] = 311,
    ['L'] = 182,
    ['LEFTSHIFT'] = 21,
    ['Z'] = 20,
    ['X'] = 73,
    ['C'] = 26,
    ['V'] = 0,
    ['B'] = 29,
    ['N'] = 249,
    ['M'] = 244,
    [','] = 82,
    ['.'] = 81,
    ['LEFTCTRL'] = 36,
    ['LEFTALT'] = 19,
    ['SPACE'] = 22,
    ['RIGHTCTRL'] = 70,
    ['HOME'] = 213,
    ['PAGEUP'] = 10,
    ['PAGEDOWN'] = 11,
    ['DELETE'] = 178,
    ['LEFT'] = 174,
    ['RIGHT'] = 175,
    ['TOP'] = 27,
    ['DOWN'] = 173,
    ['NENTER'] = 201,
    ['N4'] = 108,
    ['N5'] = 60,
    ['N6'] = 107,
    ['N+'] = 96,
    ['N-'] = 97,
    ['N7'] = 117,
    ['N8'] = 61,
    ['N9'] = 118
}

-- qs-smartphone · Housing app (remote actions from housing:phone* callbacks)
Config.PhoneHousing                = {
    requireProximityForPurchase = true, -- player must be near entrance to buy/rent from phone
    purchaseMaxDistance         = 48.0, -- metres from house entrance
    actionCooldownSeconds       = 2,    -- per-player throttle for phone housing actions
}

-- Debug (verbose logging; keep disabled on production)
Config.Debug                       = true
Config.ZoneDebug                   = false -- zone/poly debug
