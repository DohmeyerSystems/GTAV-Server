Config = {
    -- ── Modules ──────────────────────────────────────────────────────────────
    Modules = {
        creator     = true,   -- /boxarcade in-game placement tool
        leaderboard = true,   -- global high-score board on the cabinet screen
    },

    -- ── Language ─────────────────────────────────────────────────────────────
    -- 'auto' follows the ox:locale convar (default en). Or a code:
    -- en es fr de pt ru zh ko sv no fi ar
    language = 'en',

    -- ── Bridges ('auto' detects; set only to force) ──────────────────────────
    framework = 'auto',   -- 'auto' | 'qbox' | 'qbcore' | 'esx' | 'standalone'
    target    = 'auto',   -- 'auto' | 'ox_target' | 'qb-target' | 'none'
    notify    = 'auto',   -- 'auto' | 'ox_lib' | 'qb' | 'esx' | 'native' | 'custom'
    textUI    = 'auto',   -- 'auto' | 'qb' | 'native' | 'custom'

    -- devMode bypasses ONLY the creator ACE (for dev servers).
    -- It never enables debug commands; Config.debug never grants creator access.
    devMode = false,

    debug = false,  -- /boxanim /boxplay /boxpunch /boxstop + console output
}
