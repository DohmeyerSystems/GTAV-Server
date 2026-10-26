-- ════════════════════════════════════════════════════════════════════════════
--  DELIVERY (open file) — how restock orders reach the store (Active mode)
--
--  A manager orders pallets in the Console's Stock tab and the store vault pays
--  the freight. Dock spots, storage drop points, truck spawns and warehouses are
--  in config/delivery_layout.lua.
-- ════════════════════════════════════════════════════════════════════════════

-- How an order is fulfilled:
--   'instant'   — stock is credited the moment the order is paid (default)
--   'auto'      — pallets appear at the store dock after arrivalDelayMs
--   'self'      — an employee takes the store truck to the warehouse, loads it
--                 and drives back to the dock
--   'logistics' — another resource delivers it (see Config.Logistics below)
-- Every mode except 'instant' ends with pallets at the dock that employees
-- unload box by box into storage (unless requireUnload = false).
Config.Delivery = {
  mode           = 'instant',
  requireUnload  = true,        -- false = arrival credits stock directly (no pallets, no unloading, no wage)
  arrivalDelayMs = 180000,      -- 'auto' mode: ms until the pallets arrive
  boxesPerPallet = 5,           -- boxes an employee carries per pallet

  -- Unloading wage per pallet, before Config.EconomyScale. Paid per box
  -- (perPallet / boxesPerPallet) to whoever drops it.
  --   source  'vault' = reserved from the store vault when the order is placed
  --           'mint'  = created from nothing (casual servers)
  --   account 'cash' | 'bank'
  -- At the default 15, the cheapest item breaks even at about 25% markup instead of 20%.
  unloadWage = { source = 'vault', perPallet = 15, account = 'cash' },

  claimIdleMs     = 300000,     -- a claimed pallet is released after this long without progress
  dockLeaveRadius = 60.0,       -- the claim is also released when the worker leaves the dock area (m)
  renderRadius    = 200.0,      -- players see dock pallets within this range (m)
  dropBoxTtlMs    = 25000,      -- how long a dropped box stays visible in storage

  -- 'self' mode truck.
  -- vehicleKeys.system: 'auto' (wasabi_carlock / qbx_vehiclekeys / qb-vehiclekeys)
  --   | 'qb' | 'qbx' | 'wasabi' | 'none'. For any other key script set
  --   vehicleKeys.custom = function(src, plate, netId) ... end (runs on the server).
  vehicleKeys    = { system = 'auto' },
  truckTimeoutMs = 1200000,     -- 20 min: an unfinished run is cancelled (truck removed, order can be dispatched again)
}

-- Freight cost of an order = points ordered × rate(class) × Config.EconomyScale.
-- rate(class) is the per-class value below, else costPerPoint. One pallet is
-- Config.Stock.palletPoints points. A rate below what markup earns makes the
-- store profitable; above it, restocking loses money.
Config.Freight = {
  costPerPoint = 1,            -- $ per point for any class not listed below

  -- $ per point per class. Defaults are set so the CHEAPEST item of each class
  -- breaks even at 20% markup: cheapest price × 0.20 / points per unit.
  classCostPerPoint = {
    clutter     = 2.0,   -- cheapest $10 · 1 pt   (~100 items/pallet)
    lighting    = 4.5,   -- cheapest $45 · 2 pt   (~50)
    soft        = 2.5,   -- cheapest $25 · 2 pt   (~50)
    electronics = 1.75,  -- cheapest $35 · 4 pt   (~25)
    surfaces    = 1.25,  -- cheapest $50 · 8 pt   (~12)
    seating     = 0.6,   -- cheapest $30 · 10 pt  (10)
    storage     = 0.83,  -- cheapest $50 · 12 pt  (~8)
    fixtures    = 0.71,  -- cheapest $50 · 14 pt  (~7)
    bulky       = 0.56,  -- cheapest $50 · 18 pt  (~5)
  },
}

-- 'logistics' mode: a delivery resource of your own takes the order. YouTool
-- fires the server event 'youtool:freight:shipmentCreated' with the shipment, and
-- the partner reports arrival with exports.prompt_youtool_store_system:FreightArrived.
-- If the partner resource isn't running, the pallets arrive by themselves after
-- fallbackDelayMs.
Config.Logistics = {
  enabled         = false,
  resource        = '',        -- name of the partner resource
  fallbackDelayMs = 0,         -- 0 = arrive immediately
}
