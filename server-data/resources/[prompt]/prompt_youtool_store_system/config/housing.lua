-- ════════════════════════════════════════════════════════════════════════════
--  HOUSING (open file) — options for specific housing scripts
--
--  YouTool detects the housing script you run by itself. To make it skip one,
--  set enabled = false in integrations/<script>/client/config.lua. Install steps
--  for each script are in integrations/<script>/README.md.
-- ════════════════════════════════════════════════════════════════════════════

-- vms_housing: YouTool adds its catalog to vms's furniture list at start (only
-- models vms doesn't have; vms's own rows are never touched). The price written
-- there is catalog price × Config.EconomyScale × priceMultiplier. Above 1.0 so
-- vms's own furniture menu never undercuts the YouTool store.
Config.VmsHousing = {
  priceMultiplier = 1.5,
}

-- rcore_housing: purchases go into the property's furniture stock, where the owner
-- places them with rcore's furniture editor.
--   deliveryDelay — minutes. 0 = straight into stock (default). Above 0, rcore's own
--                   delivery runs instead: after that many minutes a box and pallet
--                   appear in the property's DELIVERY zone (one per product ordered).
Config.RcoreHousing = {
  deliveryDelay = 0,
}
