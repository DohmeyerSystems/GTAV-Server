-- ════════════════════════════════════════════════════════════════════════════
--  PRICING (open file) — store markup and live catalog price edits
-- ════════════════════════════════════════════════════════════════════════════

-- Markup = the store's cut on top of the base price (after Config.EconomyScale),
-- banked in that store's vault on every sale.
-- These are STARTING values for a store that has no saved markup yet. After that,
-- managers set markup per store in the Console (Markup tab) and their values win.
--   0   = sell at base price (no store profit)
--   20  = +20% for the buyer
--   -10 = a 10% discount (needs the markup.negative permission)
Config.Markup = {
  global = 0,          -- % for every category without its own entry below
  categories = {
    -- ['Bar & Entertainment'] = 25,
  },
  -- Highest markup % a manager may set (global, category or single item). The
  -- server rejects anything higher. 0 = no cap (hard ceiling 10000%).
  maxPercent = 0,
}

-- Live editing of base prices and product names from the Console. Only players
-- with the corporate ACE (Config.Roles.corporateAce) see these tools.
--   true / false
Config.PriceAdmin = {
  enabled = true,
}
