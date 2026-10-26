-- ════════════════════════════════════════════════════════════════════════════
--  SETS (open file) — furniture bundles sold together at a discount
--
--  Managers create sets in the Console and place them in the showroom; players
--  buy the whole set from the tablet.
-- ════════════════════════════════════════════════════════════════════════════

Config.Sets = {
  enabled              = true,  -- true / false
  maxItemsPerSet       = 20,    -- items one set may contain
  maxInstancesPerStore = 50,    -- sets placed in the showroom, per store
  maxDefinitions       = 100,   -- sets a store can have
}
