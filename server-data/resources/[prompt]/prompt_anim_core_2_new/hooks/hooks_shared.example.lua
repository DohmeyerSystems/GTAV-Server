-- ════════════════════════════════════════════════════════════════════════════
--  SHARED hooks — loaded by BOTH sides (client = visibility, server =
--  authority) and AND-ed with each side's own file, so a check written here
--  runs everywhere once. On first run this template is copied to
--  hooks/hooks_shared.lua — edit THAT file.
-- ════════════════════════════════════════════════════════════════════════════

return {
    anim = {
        global = {},
        entries = {},
    },
}
