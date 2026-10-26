Config = {}

-- ========================================================================
-- Debug / showcase
-- ========================================================================

Config.debug = false        -- verbose logs, dev overlays
Config.showcase = false     -- bypass ALL permission checks (for video/dev)
                            -- OFF for the wasabi integration test: with showcase on,
                            -- the showcase adapter outranks wasabi_mdt in detection.

-- Showcase fleet kiosk spawn points — stolen verbatim from qb-policejob's
-- config.lua (Config.Locations.vehicle, 2026-05). Used by both the showcase
-- adapter's getFleetData and bridge.lua's client-side spawn so vehicles
-- appear in the same garage slots qb would put them in.
Config.showcase_fleet_spawns = {
    -- MRPD custom MLO — 3 entrance markers
    { index = 1, x = 440.2813, y = -1004.1363, z = 22.7253, heading = 269.2914 },
    { index = 2, x = 440.4528, y =  -978.0923, z = 22.7253, heading = 272.1260 },
    { index = 3, x = 470.2418, y = -1004.2418, z = 22.7253, heading =  87.8740 },
    -- Paleto station (default qb)
    { index = 4, x = -455.39,  y =  6002.02,   z = 31.34,   heading =  87.93   },
}

-- ========================================================================
-- Adapter detection
-- ========================================================================
-- Priority order — first detected wins. Server admin can reorder.
-- 'showcase' is on top so Config.showcase = true gives you a scripted UI
-- regardless of which real adapter is also present (qb_policejob etc.).
Config.adapterPriority = {
    'showcase',
    'wasabi_mdt',     -- wasabi present -> it IS the source of truth (MDT > police job)
    'lb_tablet',      -- lb-tablet MDT (reorder above wasabi_mdt to prefer it when both run)
    'p_mdt',          -- pscripts p_mdt (+ optional p_policejob enforcement layer)
    'redutzu_mdt',    -- Redutzu MDT
    'kartik_mdt',     -- Kartik MDT (kartik-mdt v2.1.1+ — the export API)
    'nightshifts',    -- Night Shifts MDT (night_shifts_mdt v1.4.7+)
    'lonexcad',       -- LonexCAD (web CAD over HTTP — only ever activates when
                      -- Config.lonex.enabled + baseUrl + apiKey are all set)
    'cdecad',         -- CDE CAD (web CAD over HTTP). Auto-detects from the
                      -- CDE_CAD_* convars their own resources already use, so a
                      -- CDE server needs no terminal config at all.
    'sonoran',        -- Sonoran CAD (via the sonorancad resource's exports).
                      -- Below the others on purpose: Sonoran ships its own
                      -- in-world CAD Display, so a server running both already
                      -- has a screen and is more likely to want the other MDT.
    'qb_policejob',
    -- Phase 5: 'esx_policejob', 'qbx_police',
    'null',
}

-- Framework layer (identity axis — framework/_registry.lua).
-- 'auto' picks qbx > qb > esx by detection; force an id to override.
Config.framework = 'auto'

-- pscripts adapter settings (used when the 'p_mdt' adapter is active)
Config.pMdt = {
    job            = 'police',  -- department job passed to p_mdt roster/duty/license/fleet exports
    alertMaxAgeSec = 3600,      -- dispatch feed window for GetActiveAlerts
}

-- lb-tablet adapter settings (used when the 'lb_tablet' adapter is active)
Config.lbTablet = {
    mdt         = 'Police',  -- top-level key in lb-tablet/config/mdts.json (CASE-SENSITIVE)
    requireDuty = false,     -- true = additionally require framework job.onduty to open the
                             -- terminal (lb-tablet's own RequireDuty defaults to false)
}

-- Redutzu MDT adapter settings (used when the 'redutzu_mdt' adapter is active)
Config.redutzu = {
    -- true = additionally require Redutzu duty (IsDuty) to open the terminal.
    -- Their own MDT does not require duty, so this defaults off.
    requireDuty = false,

    -- Expiry written onto BOLOs we create (plate flags + the BOLO form).
    boloExpiryDays = 30,

    -- Payload defaults for the 911 broadcast we push into their dispatch.
    broadcastCode       = '10-13',
    broadcastDurationMs = 60000,

    -- Redutzu's docs publish the timestamp unit as "javascript timestamp" but
    -- both examples pass SECONDS. If BOLOs/warrants you create from the
    -- terminal show a wrong date in Redutzu's UI, flip this to 'ms'.
    timestampUnit = 'seconds',   -- 'seconds' | 'ms'

    -- Redutzu's docs say each rank inherits the ranks below it, but v2.2.7's
    -- hasPermission() only checks the officer's own grade — so on a stock
    -- install a Chief (grade 4) holds ONLY announcements + administration and
    -- loses the dashboard, citizens, BOLOs, etc. We read their
    -- config/permissions.json and apply the inheritance their docs describe,
    -- only ever ADDING to what their export already grants.
    -- Set false to trust their export verbatim instead.
    cumulativePermissions = true,

    -- Override the terminal-feature -> Redutzu-permission mapping. Redutzu's
    -- docs truncate their permission list, so if a button is denied for an
    -- officer who should have it, copy the real key out of your own
    -- redutzu-mdt/config/permissions.json and map it here, e.g.
    --   permissions = { flag_plate = 'bolos.add' },
    permissions = {},
}

-- Kartik MDT adapter settings (used when the 'kartik_mdt' adapter is active).
-- Needs kartik-mdt v2.1.1+ (the version that ships the export API) and at
-- least one department registered in Kartik's admin UI — on a fresh Kartik
-- install no job is a department yet, so the terminal denies everyone.
Config.kartik = {
    -- true = additionally require Kartik's onDuty to open the terminal.
    requireDuty = false,

    -- Charges page filter, e.g. 'police' to show only that department's penal
    -- codes. nil = every department's codes.
    penalCodeDepartment = nil,

    -- How long a 911 call stays on the Dispatch page. Kartik has no export to
    -- read its call list, so the page accumulates their live dispatch event —
    -- calls created before this resource started are not visible.
    dispatchTtlSec = 3600,
}

-- Night Shifts MDT settings (used when the 'nightshifts' adapter is active).
-- REQUIRES night_shifts_mdt v1.4.7+ — in v1.4.6 their async exports never
-- returned data to another resource, so citizens/warrants/charges/BOLOs would
-- all render empty. The adapter detects that at boot and tells you loudly.
Config.nightshifts = {
    -- Night Shifts owns duty ("on shift"). Their own MDT requires it, so this
    -- defaults on; set false to let any MDT user open the terminal.
    requireOnShift = true,

    -- Department ids allowed to use the terminal (from their Admin ->
    -- Departments). Empty/nil = any department with an MDT session.
    departments = nil,

    -- Override our feature -> Night Shifts permission mapping. Their keys are
    -- the Admin -> Ranks permission strings, e.g.
    --   permissions = { flag_plate = 'pnc.anpr' },
    permissions = nil,

    timeoutMs   = 6000,     -- hard timeout on their async exports
    refTtlMs    = 300000,   -- penal code / flag type / department cache window
    searchLimit = 25,       -- citizen search page size (their cap is 50)

    -- Terminal 911 broadcasts create a real MDT call.
    broadcastCallType = 'Officer Broadcast',
    broadcastCaller   = 'MRPD Terminal',
    broadcastPriority = 2,        -- their scale is 1 (highest) .. 5

    -- Defaults for records the terminal creates.
    -- Stamped on a fine when the officer's shift data has no street yet (their
    -- client pushes location a moment after clock-in). Their API requires it.
    fineLocation   = 'Mission Row Police Station',

    anprReasonType = 'bolo',      -- 'stolen' | 'bolo' | 'custom'
    flagSeverity   = 'medium',    -- 'low' | 'medium' | 'high' | 'critical'
    anprHitLimit   = 100,         -- ANPR detection log page size (their cap is 200)
}

-- LonexCAD adapter settings (used when the 'lonexcad' adapter is active).
-- Unlike every other adapter, this one talks to a WEB CAD over HTTPS — there
-- may be no FiveM resource to detect — so it activates ONLY when you fill this
-- in. Leave enabled = false and the adapter never runs.
Config.lonex = {
    enabled = false,
    baseUrl = '',            -- e.g. 'https://cad.yourserver.com' (no trailing slash)
    apiKey  = '',            -- a 'cad_...' key from CAD admin -> API Keys

    -- LEO department short_names officers must belong to. Empty = accept any
    -- non-offline officer regardless of department.
    departments = { 'LSPD', 'BCSO', 'SAHP' },

    -- Department used when an officer clocks IN from the terminal. Accepts an
    -- id, a short_name, or a full department name.
    dutyDepartment = 'LSPD',

    timeoutMs  = 5000,       -- per-request hard timeout; a dead CAD degrades to empty
    cacheTtlMs = 10000,      -- list-read cache window (dashboard/roster/BOLOs)

    dispatchPollMs    = 15000,  -- live 911 feed poll interval
    dispatchWindowSec = 3600,   -- how far back the Dispatch page looks

    boloExpiryHours    = 168,   -- expiry on BOLOs we create (7 days)
    warrantExpiryHours = 0,     -- 0 = warrants never expire
    broadcastPriority  = 1,     -- 1 (highest) .. 5 — priority for terminal 911 broadcasts
}

-- CDE CAD settings (used when the 'cdecad' adapter is active).
--
-- You normally do not need to touch ANY of this. CDE documents a convar block
-- that its own resources already read, and we read the same three, so if CDE is
-- installed the terminal picks it up automatically:
--     set CDE_CAD_API_URL      "https://cdecad.com/"
--     set CDE_CAD_API_KEY      "fvm_..."
--     set CDE_CAD_COMMUNITY_ID "<your discord guild id>"
-- Anything set below OVERRIDES the convar of the same name.
--
-- ⚠ CDE's API key has a 3-IP allowlist (Admin Panel -> Connected platforms) and
-- IPv4/IPv6 count as separate entries. If reads suddenly return nothing, check
-- that this server's IP is listed there.
Config.cdecad = {
    enabled     = true,      -- false force-disables even when the convars are set
    baseUrl     = '',        -- blank = use CDE_CAD_API_URL
    apiKey      = '',        -- blank = use CDE_CAD_API_KEY
    communityId = '',        -- blank = use CDE_CAD_COMMUNITY_ID

    -- Gating. CDE owns permissions (Discord role based), so these are extra
    -- restrictions on top, not replacements for them.
    requireOnDuty    = false,   -- must be on duty IN THE CAD to open the terminal
    requireAtStation = false,

    timeoutMs   = 5000,      -- per-request hard timeout; a dead CAD degrades to empty
    cacheTtlMs  = 10000,     -- default list-read cache window
    unitTtlMs   = 15000,     -- on-duty units / officer identity
    rosterTtlMs = 60000,     -- department roster
    listTtlMs   = 30000,     -- warrants / BOLOs / incidents
    dispatchTtlMs = 10000,   -- active call feed (polled, CDE has no FiveM push)
    chargesTtlMs  = 900000,  -- penal code changes rarely
    permTtlMs     = 60000,   -- per-officer permission level
    policyTtlMs   = 300000,  -- community action-to-level policy

    listLimit = 50,          -- rows per records page

    alertLocation = 'Mission Row Police Station',  -- location on terminal 911 broadcasts
    boloPriority  = 'medium',                      -- low | medium | high | critical

    -- Status values sent to CDE's licence endpoint.
    licenseGrantStatus  = 'valid',
    licenseRevokeStatus = 'revoked',
}

-- Sonoran CAD settings (used when the 'sonoran' adapter is active).
-- No API key here on purpose: sonorancad hands us a pre-authenticated client,
-- and the vendor's own guidance is that third-party resources must NOT read the
-- sonoran_apiKey convar.
Config.sonoran = {
    -- OFF by default, and deliberately so: this adapter has never been run
    -- against a real Sonoran community. Turning it on opts you in to testing an
    -- unverified integration against your LIVE CAD. Reads degrade to empty
    -- pages; record writes stay hidden unless your CAD templates resolve.
    -- If you turn this on, please run `termsonoran_probe` in the server console
    -- and send us the output — it answers everything we still need to know.
    enabled = false,

    -- In Sonoran, "on duty" means signed in to a unit in the CAD. Leave true to
    -- require that before the terminal opens; false lets any CAD-linked player
    -- in, which is looser than Sonoran's own model.
    requireCadUnit = true,

    -- Unit departments allowed to use the terminal. Empty = accept any police
    -- unit regardless of department.
    departments = {},

    -- Optional feature gate keyed on the CAD unit's rank string, e.g.
    --   featureRanks = { create_warrant = { 'Sergeant', 'Lieutenant' } }
    -- Sonoran exposes NO per-officer permission read to integrations, so an
    -- unlisted feature is allowed for every officer who can open the terminal.
    featureRanks = nil,

    timeoutMs      = 6000,      -- hard timeout on their callback exports
    cacheTtlMs     = 10000,     -- default list-read cache window
    listTtlMs      = 30000,     -- warrants / BOLOs / flagged plates
    rosterTtlMs    = 60000,     -- full roster (their REST cap is 3 req/min)
    penalCodeTtlMs = 900000,    -- penal code changes about never (cap 4 req/min)

    pageSize = 100,             -- warrant/BOLO harvest page size
    maxPages = 5,               -- ...and its page cap. Truncation is logged, never silent.

    -- Terminal broadcasts create a dispatch call. Enums are Sonoran's:
    --   origin: CALL_ORIGIN · status: CALL_STATUS · priority: 1 (highest)..
    broadcastOrigin   = 0,
    broadcastStatus   = 1,
    broadcastPriority = 2,
    broadcastCode     = nil,    -- e.g. '10-13'; nil omits the field

    -- Wraith ANPR needs Sonoran's own fork of wk_wars2x. Detected at boot; this
    -- only lets you turn it off when it IS present.
    enableWraithAnpr = true,

    -- Record field UIDs are per-community (they come from a CAD template).
    -- The adapter reads GET /v2/general/templates at boot and builds this map
    -- itself; set it only to override what it found:
    --   fieldMap = { [3] = { plate = true, description = true, status = true } }
    -- Keys are recordTypeId: 2 = Warrant, 3 = BOLO, 4 = License, 5 = Vehicle.
    fieldMap = nil,
}

-- ========================================================================
-- Access — who can OPEN the terminal at all
-- ========================================================================

Config.access = {
    -- Job names treated as police (besides what the adapter detects)
    jobs = { 'police', 'lspd', 'sasp', 'bcso' },

    -- Must be on duty? (job.onduty == true)
    requireOnDuty = true,

    -- ACE permission grants override job check entirely (admin bypass)
    acePermission = 'mrpd_terminal.use',
}

-- ========================================================================
-- Feature gating by rank
-- ========================================================================
-- Groups features by minimum grade. Server can rewire as needed.

Config.features = {
    -- Officer (grade >= 0): basic lookups
    view_citizens          = 0,
    view_vehicles          = 0,
    view_officers          = 0,
    view_flagged_plates    = 0,
    view_impound           = 0,
    view_cameras           = 0,

    -- Sergeant (grade >= 2): enforcement
    issue_fine             = 2,
    flag_plate             = 2,
    unflag_plate           = 2,
    broadcast_911          = 0,  -- any cop can call in a broadcast
    anklet_location        = 2,
    band_add               = 2,  -- attach a tracking band (p_policejob-backed adapters)
    band_remove            = 2,
    release_impound        = 2,

    -- Lieutenant (grade >= 3): serious actions
    remote_unjail          = 3,  -- release a prisoner from anywhere (terminal-only feature)
    jail_citizen           = 3,  -- jail from the terminal (p_policejob-backed adapters)
    clear_cuffs            = 3,  -- admin: force-clear a stuck cuff state

    -- Chief (grade >= 4): HR + private info
    grant_license          = 4,  -- mirrors Config.LicenseRank in qb-policejob
    revoke_license         = 4,
    view_financials        = 4,  -- cash/bank balances on citizen profile
    hire_officer           = 4,
    change_grade           = 4,
    fire_officer           = 4,
}

-- ========================================================================
-- Laptop placements
-- ========================================================================
-- Add as many as you want — each desk gets one. Coords are world space.
-- Model is the prop spawned at placement time (or already in MLO).

-- ========================================================================
-- Targets — one entry PER PROP MODEL (not per location)
-- ========================================================================
-- The terminal places NO location markers. ox_target attaches to the prop
-- model itself, so every instance of the model (placed in MLO, spawned by
-- another resource, dropped manually — doesn't matter) gets the same
-- interaction option. Per-model = same calibration works for every instance
-- because the prop geometry is identical.
--
-- Per target entry:
--   kind        = 'terminal' | 'fleet'        which DUI kind (handle) to open
--   model       = `model_name`                prop model hash
--   targetTxd   = string                      txd to bind the DUI texture against
--   targetTex   = string                      texture name inside that txd
--   label       = string                      ox_target option label
--   icon        = string?                     FontAwesome icon class
--   debugSpawn  = vec3?                       optional: spawn one for testing
--   debugHeading= number?                     heading for the test prop
--   calibration = { cam, tl, tr, bl }         prop-local offsets; run /termcam <idx> to capture
--   garageStrategy = 'nearest'?               for kind='fleet': how to pick qb spawn point
--   activeModel = `prop_hash`?                optional: if set, on focus we
--     hide the static prop the cop clicked and spawn THIS model at the same
--     pose. The active model's prop must carry the RT texture (e.g.
--     script_rt_*) so AddReplaceTexture swaps it. The static MLO version of
--     the same monitor should use a non-RT texture name so it stays static
--     even while another instance is in use. Without this field the old
--     in-place swap is used (every visible static monitor lights up).
-- ========================================================================

Config.targets = {
    -- 1. Garage fleet kiosk
    {
        kind           = 'fleet',
        model          = `prompt_mrpd_training_desk_coltrol_center_veh`,
        targetTxd      = 'prompt_mrpd_training_desk_coltrol_center_veh',
        targetTex      = 'script_rt_briefingscreen_laptop',
        label          = 'Use fleet kiosk',
        icon           = 'fa-solid fa-car-side',
        garageStrategy = 'nearest',
        calibration    = {
            cam = {
                pos = vec3(-0.0597, -0.5750, 0.4022),
                rot = vec3(-2.86, 0.00, 0.25),
                fov = 40.00,
            },
            -- Recaptured 2026-06-09 via /termcam 1 with the live-aspect ray —
            -- fits the real glass; replaced the over-widened ×1.2909 dots.
            tl = vec3(-0.2314, -0.2125, 0.4822),
            tr = vec3( 0.1072, -0.2120, 0.4823),
            bl = vec3(-0.2315, -0.2071, 0.2807),
        },
    },

    -- 2. Hallway monitor display — shares 'terminal' kind so same DUI shows.
    -- Static prop is what ox_target attaches to; activeModel is the DUI-screen
    -- variant we spawn in its place on focus (hide+spawn dance).
    {
        kind        = 'terminal',
        model       = `prompt_mrpd_prop_display_b`,
        activeModel = `prompt_mrpd_prop_display_dui`,
        targetTxd   = 'prompt_mrpd_pcscreen',
        targetTex   = 'script_rt_mrpd_pc',
        label       = 'Use terminal',
        icon        = 'fa-solid fa-display',
        calibration = {
            cam = {
                pos = vec3(0.5430, 0.0189, 0.3505),
                rot = vec3(-7.20, 0.00, 91.68),
                fov = 40.00,
            },
            -- Recaptured 2026-06-09 via /termcam 2 with the live-aspect ray —
            -- fits the real glass; replaced the undersized ×1.2909 dots.
            tl = vec3(0.0023, -0.2535, 0.4407),
            tr = vec3(0.0020,  0.2548, 0.4433),
            bl = vec3(0.0474, -0.2557, 0.1323),
        },
    },

    -- 3. Office monitor — same DUI txd/tex as #2 (the dui prop is what carries
    -- the RT texture; both targets share it since only one is active at a time).
    {
        kind        = 'terminal',
        model       = `prompt_mrpd_aofficemonitor`,
        activeModel = `prompt_mrpd_aofficemonitor_dui`,
        targetTxd   = 'prompt_mrpd_pcscreen',
        targetTex   = 'script_rt_mrpd_pc',
        label       = 'Use terminal',
        icon        = 'fa-solid fa-display',
        calibration = {
            cam = {
                pos = vec3(0.6907, 0.0291, 0.0923),
                rot = vec3(-1.68, 0.00, 91.85),
                fov = 40.00,
            },
            -- Recaptured 2026-06-09 via /termcam 3 with the live-aspect ray —
            -- fits the real glass; replaced the undersized ×1.2909 dots.
            tl = vec3(0.0348, -0.3076,  0.2438),
            tr = vec3(0.0323,  0.3135,  0.2445),
            bl = vec3(0.0489, -0.3081, -0.1284),
        },
    },
}

-- (Legacy alias — some old code might still read Config.laptops; minimal shim)
Config.laptops = { spawnDebugProp = true }

-- ========================================================================
-- DUI rendering
-- ========================================================================

Config.dui = {
    -- DUI render resolution. The HTML is authored against a 1920-wide design and
    -- scaled up to fill this via `zoom` (html) in index.html — so raising these
    -- numbers sharpens the screen WITHOUT shrinking the UI. Keep 16:9 so the zoom
    -- factor (innerWidth / 1920) lands the same on both axes. 3840x2160 ≈ 2x
    -- supersample over a ~1080p-wide glass; drop to 2560x1440 if VRAM is tight.
    canvasWidth  = 3840,
    canvasHeight = 2160,
    textureSize  = 2048,   -- unused (dui.lua sizes the runtime texture from the DUI handle)

    -- One DUI HANDLE per kind. Defines `?mode=` and which views the JS exposes.
    -- Texture binding is now PER-TARGET (see Config.targets) so multiple prop
    -- models can share the same kind — e.g. chief laptop + briefing room monitor
    -- + locker room screen all open the same `terminal` DUI with different
    -- physical textures and calibrations.
    kinds = {
        terminal = {},   -- full MDT
        fleet    = {},   -- garage kiosk
    },
}

-- ========================================================================
-- Control mode (camera + cursor)
-- ========================================================================
-- Calibrated per laptop placement via /copcam (Phase 1).
-- These are DEFAULTS until you calibrate.

Config.controlMode = {
    -- Camera offset relative to the laptop world position
    -- (will be overridden by per-laptop calibration data)
    defaultCam = {
        forward = 0.55,   -- meters behind/in front of the laptop
        up      = 0.35,   -- meters above the laptop
        pitch   = -28.0,
        fov     = 38.0,
    },
    -- Exit keys
    exitOnEsc        = true,
    exitOnRMB        = true,
    exitOnEnter      = false,  -- avoid conflict with text inputs
    -- Cursor sensitivity multiplier
    cursorSpeed      = 1.0,
}

-- ========================================================================
-- Station + map data (used for "at station vs patrolling" classification
-- and for surfacing camera / radar lists in the terminal UI)
-- ========================================================================

-- Mission Row PD coordinates — calibrated for the custom MRPD MLO
Config.stationCoords = vec3(460.25, -998.56, 29.13)
Config.stationRadius = 50.0  -- meters

-- Cameras list.
-- DEFAULT (empty): the terminal reads qb-policejob's Config.SecurityCameras via
-- its `GetCameras` export (added by the 5-line patch). If the export isn't
-- present AND this list is empty, the Cameras card shows "feature unavailable"
-- with setup instructions. NEVER show fake cameras.
-- Admin override: populate this list manually if you don't want to patch qb.
Config.cameras = {}

-- Speed radars list. Same situation as cameras.
-- Empty by default → reads qb-policejob's Config.Radars via `GetRadars` export.
-- If neither is present, the Radars card shows "feature unavailable".
Config.radars = {}

-- ========================================================================
-- Live update channels
-- ========================================================================

Config.live = {
    -- Push policeAlert events to clients with terminal open
    push_911            = true,
    -- Push ANPR FlaggedPlateTriggered events
    push_anpr           = true,
    -- Auto-refresh interval (seconds) for "live" stats like duty count
    -- Set 0 to disable (event-driven only)
    refresh_interval    = 0,
}
