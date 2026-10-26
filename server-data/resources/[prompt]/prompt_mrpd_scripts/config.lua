Config = {}

-- ═══════════════════════════════════════════════════════════════════════════
--  prompt_mrpd_scripts — main config
--  Most-edited settings first. Sensible defaults — runs on a bare server.
-- ═══════════════════════════════════════════════════════════════════════════

--  ── Features ───────────────────────────────────────────────────────────────
--  Turn modules on/off. A disabled module registers nothing (no zones/targets).
Config.Modules = {
    training = true,   -- shooting range · killhouse · team modes
    custody  = true,   -- mugshot · briefing room/TV · memorial
    gym      = true,   -- gym equipment
    elevator = true,   -- multi-floor elevator
    anims    = true,   -- job-gated animated props (lockers, evidence)
    audio    = true,   -- hallway PA + sanctuary ambient bed
    banners  = true,   -- exterior banners IPL (synced on/off toggle)
    showers  = true,   -- locker-room showers (everyone)
}

--  ── Language ────────────────────────────────────────────────────────────────
--  'auto' follows the server-wide  setr ox:locale "xx".  Or hard-set a code that
--  exists in localization/  (currently: en, ru). Files fall back to English per-key.
Config.language = 'en'

--  ── Framework ─────────────────────────────────────────────────────────────--
--  'auto' detects qbx_core / qb-core / es_extended, else standalone.
--  'custom' -> fill the Custom* hooks in bridge/framework.lua.
Config.framework = 'auto'   -- 'auto' | 'qbox' | 'qbcore' | 'esx' | 'standalone' | 'custom'

--  ── Interaction (target) ────────────────────────────────────────────────────
--  'auto' detects ox_target / qb-target.  'custom' -> bridge/target.lua hooks.
Config.target = 'auto'      -- 'auto' | 'ox_target' | 'qb-target' | 'custom'

--  ── Notifications ─────────────────────────────────────────────────────────--
Config.notify = 'auto'      -- 'auto' (ox_lib / qb / esx) | 'ox_lib' | 'qb' | 'esx' | 'custom'

--  ── Text UI (the on-screen "[E] …" prompt) ──────────────────────────────────
Config.textUI = 'auto'      -- 'auto' (ox_lib) | 'ox_lib' | 'qb' | 'custom'

--  ── Access — who may use police-gated features ───────────────────────────────
Config.access = {
    jobs          = { 'police', 'lspd', 'bcso', 'sasp' },  -- any of these passes (QB/QBX/ESX)
    minGrade      = 0,                                     -- minimum job grade
    requireOnDuty = false,                                 -- require on-duty (QB/QBX)
    ace           = 'mrpd.access',                         -- standalone (no framework): this ACE unlocks it
    showcase      = false,                                 -- true = everyone, everything (demo/dev)
}

--  ── Advanced ─────────────────────────────────────────────────────────────--
--  Logging is GLOBAL (Config.debug) OR PER-MODULE (Config.Debug[module]). A module
--  logs when either is on, so you can capture just the module you're troubleshooting
--  and send us that log. Real failures (missing exports, file writes) ALWAYS print
--  regardless. Debug output is always English (developer-facing). Ship both off.
Config.debug = false        -- master: verbose console for EVERY module + enables /mrpdtest and dev/test commands
Config.Debug = {            -- per-module overrides (each logs if this OR Config.debug is on)
    training  = false,
    custody   = false,
    gym       = false,
    elevator  = false,
    anims     = false,
    audio     = false,
    banners   = false,
    showers   = false,
    interiors = false,      -- base-layer IPL manager (replaces the old Config.Interiors.debug)
}
Config.debugZones = false   -- draw ox_lib zone / target outlines in-world (placement tool ONLY — renders every frame; leave false)
