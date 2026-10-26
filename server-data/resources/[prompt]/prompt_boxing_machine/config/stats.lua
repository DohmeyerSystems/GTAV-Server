-- STATS — award gym stats per scored punch. (OPEN config)
-- provider is a MANUAL pick (no auto-detect — several gym scripts can coexist).
-- ⚠ rtx_gym and vms_gym really do spell it 'strenght' — vendor-confirmed for
--   rtx_gym (2026-07-30). "Fixing" the spelling makes every push silently no-op.
-- ⚠ Only rtx_gym is vendor-confirmed; vms_gym / OT_skills / devhub_skillTree
--   signatures are best-effort — verify against a real install before relying.
Config.Stats = {
    enable   = false,
    provider = 'none',   -- 'none' | 'rtx_gym' | 'vms_gym' | 'OT_skills' | 'devhub_skillTree' | 'custom'

    providerMap = {
        rtx_gym          = { strength = 'strenght' },
        vms_gym          = { strength = 'strenght' },
        OT_skills        = { strength = 'strength' },
        devhub_skillTree = { strength = 'personal' },
    },

    -- XP-based providers store integers; fractional gains bank up until whole.
    xpScale = { OT_skills = 1.0, devhub_skillTree = 20 },

    -- stat gain per punch, by tier — plus a record bonus
    rates = {
        light  = { strength = 0.05 },
        medium = { strength = 0.10 },
        high   = { strength = 0.20 },
        record = { strength = 0.50 },
    },
}
