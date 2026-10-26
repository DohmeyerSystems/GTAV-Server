-- ════════════════════════════════════════════════════════════════════════════
--  STOCK (open file) — only used when Config.EconomyMode = 'Active'
--
--  Every store keeps one stock pool per stock class. Each catalog item belongs
--  to a class; selling one unit removes its points from that class. Managers
--  refill classes by ordering freight (config/delivery.lua).
-- ════════════════════════════════════════════════════════════════════════════

Config.Stock = {
  initialFill  = 1000,  -- points put into EACH class the first time a store runs in Active mode
  palletPoints = 100,   -- points in one pallet (the unit managers order)
  maxPoints    = 1000,  -- capacity of any class not listed in classMax
  lowPercent   = 20,    -- at or below this % of capacity a class shows as running low (red) in the Console

  -- Capacity per class in points (the 100% mark on the stock bar). The comment
  -- shows how many units that is at the classPoints cost below.
  classMax = {
    clutter     = 800,   -- ~800 units (1 pt each)
    lighting    = 800,   -- ~400 units (2 pt)
    soft        = 700,   -- ~350 units (2 pt)
    electronics = 800,   -- ~200 units (4 pt)
    surfaces    = 960,   -- ~120 units (8 pt)
    seating     = 1000,  -- ~100 units (10 pt)
    storage     = 960,   -- ~80 units  (12 pt)
    fixtures    = 980,   -- ~70 units  (14 pt)
    bulky       = 900,   -- ~50 units  (18 pt)
  },

  -- Points one sold unit uses, per class.
  classPoints = {
    clutter = 1, lighting = 2, soft = 2, electronics = 4, surfaces = 8,
    seating = 10, storage = 12, fixtures = 14, bulky = 18,
  },
}
