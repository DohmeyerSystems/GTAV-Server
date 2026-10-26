Config = {}

-- ═══════════════════════════════════════════════════════════════════════════
--  prompt_pillbox_hospital — main config
--  Most-edited settings first. Sensible defaults — runs on a bare server.
-- ═══════════════════════════════════════════════════════════════════════════

--  ── Features ───────────────────────────────────────────────────────────────
--  Turn modules on/off. A disabled module registers nothing (no zones/targets).
Config.Modules = {
    mri      = true,   -- MRI scanner: sliding bed, patient attach, scan light, operator controls
    elevator = true,   -- teleport elevators (floor-select panel) — two shafts, four floors
}

--  ── Language ────────────────────────────────────────────────────────────────
--  'auto' follows the server-wide  setr ox:locale "xx".  Or hard-set a code that
--  exists in localization/. Files fall back to English per-key.
Config.language = 'en'

--  ── Framework ─────────────────────────────────────────────────────────────--
--  'auto' detects qbx_core / qb-core / es_extended, else standalone.
--  'custom' -> fill the Custom* hooks in bridge/framework.lua.
Config.framework = 'auto'   -- 'auto' | 'qbox' | 'qbcore' | 'esx' | 'standalone' | 'custom'

--  ── Interaction (target) ────────────────────────────────────────────────────
--  'auto' detects ox_target / qb-target.  'custom' -> bridge/target.lua hooks.
--  No target resource at all? Interactions fall back to an on-screen [E] prompt.
Config.target = 'auto'      -- 'auto' | 'ox_target' | 'qb-target' | 'none' ([E] prompts) | 'custom'

--  ── Notifications ─────────────────────────────────────────────────────────--
Config.notify = 'auto'      -- 'auto' (qb / esx / ox_lib / native) | 'ox_lib' | 'qb' | 'esx' | 'native' | 'custom'

--  ── Text UI (the on-screen "[E] …" prompt) ──────────────────────────────────
Config.textUI = 'auto'      -- 'auto' (ox_lib / qb / native) | 'ox_lib' | 'qb' | 'native' | 'custom'

--  ── Progress bar + menus (MRI scan bar, MRI operator menu) ─────────────────
Config.progress = 'auto'    -- 'auto' (ox_lib / native) | 'ox_lib' | 'native' | 'custom'
Config.menu     = 'auto'    -- 'auto' (ox_lib) | 'ox_lib' | 'custom'

--  ── Access — who counts as MEDICAL STAFF ─────────────────────────────────────
--  Only consulted when you turn staff gating ON: Config.MRI.operatorAccess and/or
--  Config.Elevator.access (both ship OFF = everyone). Patients never need it.
--  Standalone (no framework): grant the ACE, e.g.  add_ace group.admin pillbox.access allow
Config.access = {
    jobs          = { 'ambulance', 'ems', 'doctor' },   -- any of these passes (QB/QBX/ESX)
    minGrade      = 0,                                  -- minimum job grade
    requireOnDuty = false,                              -- require on-duty (QB/QBX)
    ace           = 'pillbox.access',                   -- standalone (no framework): this ACE unlocks it
    showcase      = false,                              -- true = everyone, everything (demo/dev)
}

--  ── Advanced ─────────────────────────────────────────────────────────────--
--  Logging is GLOBAL (Config.debug) OR PER-MODULE (Config.Debug[module]). A module
--  logs when either is on, so you can capture just the module you're troubleshooting
--  and send us that log. Real failures ALWAYS print regardless. Debug output is
--  always English (developer-facing). Ship both off.
Config.debug = false        -- master: verbose console for EVERY module + enables /pillboxtest
Config.Debug = {            -- per-module overrides (each logs if this OR Config.debug is on)
    mri      = false,
    elevator = false,
}
Config.debugZones = false   -- draw target zone outlines in-world (placement only — renders every frame)
