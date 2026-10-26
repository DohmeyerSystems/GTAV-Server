-- ════════════════════════════════════════════════════════════════════════════
--  YouTool Furniture Store — main settings (open file, safe to edit)
--
--  Feature settings live next to this file, in config/:
--    config/pricing.lua          store markup, markup cap, live price editing
--    config/stock.lua            stock levels per stock class (Active mode)
--    config/delivery.lua         restock orders: freight cost, trucks, unloading
--    config/delivery_layout.lua  dock spots, storage drops, truck spawns (coordinates)
--    config/price_tags.lua       in-store price tags and price boards
--    config/sets.lua             furniture sets (bundles sold at a discount)
--    config/tablet.lua           tablet key, cart size, target distance, sounds
--    config/housing.lua          housing-script options
--    config/showcase.lua         demo mode for recording footage
--  On/off switch per housing script: integrations/<script>/client/config.lua
--
--  Changes take effect when the resource restarts.
-- ════════════════════════════════════════════════════════════════════════════

Config = {}

-- ── Language ────────────────────────────────────────────────────────────────
-- Language of every player-facing text (notifications, tablet, manager UI).
--   'auto' — follow ox_lib's  setr ox:locale "de"  convar (recommended)
--   'en' 'de' 'es' 'fr' 'ru' 'pt' 'sv' 'no' 'fi' 'ar' 'ko' 'zh'
-- Edit the texts in localization/<lang>.lua. Missing keys fall back to English.
Config.language = 'auto'

-- ── Interaction ─────────────────────────────────────────────────────────────
-- How players interact with props in the store.
--   'auto'      — ox_target if it is running, else qb-target (recommended)
--   'ox_target' — force ox_target
--   'qb-target' — force qb-target
--   'none'      — no targeting at all
Config.interactionMode = 'auto'

-- ── Money ───────────────────────────────────────────────────────────────────
-- How YouTool charges players at checkout and pays wages and refunds.
--   'auto'   — use the framework's money (QBCore / QBox / ESX). With no
--              framework running this behaves as 'free'.
--   'free'   — nothing costs anything and every charge succeeds. For a bare
--              standalone server with no economy.
--   'custom' — you write the logic. Define these globals at the bottom of
--              server/framework.lua (an open file; functions in another
--              resource are invisible to YouTool) and YouTool calls them:
--                CustomGetMoney(src, account)            -> number
--                CustomRemoveMoney(src, amount, account) -> boolean (charged?)
--                CustomAddMoney(src, amount, account)    -> boolean (paid?)
--              `account` is 'bank' or 'cash'. If one is missing, purchases are
--              blocked rather than given away.
Config.MoneySystem = 'auto'

-- ── Economy ─────────────────────────────────────────────────────────────────
-- Multiplies EVERY price (catalog items, sets, freight, wages) before it is
-- shown or charged. Use it to match your server's economy.
--   1.0  = catalog prices as shipped
--   10.0 = a $1,000 item costs $10,000
Config.EconomyScale = 1.0

-- Stock mode.
--   'Passive' — stores never run out (default)
--   'Active'  — every store holds limited stock per stock class. Sales use it
--               up; managers refill it by ordering freight paid from the store
--               vault (config/stock.lua, config/delivery.lua).
Config.EconomyMode = 'Passive'

-- ── Stores ──────────────────────────────────────────────────────────────────
-- One entry per YouTool store placed on the map. Both stores use the same
-- MLO shell (v_i45pt_youtool_shell); `id` is saved with every store's data,
-- so don't rename it once the store has been used.
--   interiorCoords  — a point inside the store (used to find the interior)
--   checkoutProp    — the till model players check out at
--   targetableProps — true = set up the store's targets (display furniture and
--                     the checkout till); false = no targets in this store
Config.Stores = {
  {
    id = 'youtool_sandy',
    name = 'YouTool Furniture Store - Sandy Shores',
    interiorCoords = vector3(2722.26538, 3483.44873, 57.6610527),
    checkoutProp = 'i45pt_youtool_till_checkout',
    targetableProps = true,
  },
  {
    id = 'youtool_vespucci',
    name = 'YouTool Furniture Store - Davis',
    interiorCoords = vector3(69.41113, -1768.76257, 31.4098167),
    checkoutProp = 'i45pt_youtool_till_checkout',
    targetableProps = true,
  },
}

-- Anti-spoof: when a player says they entered a store, the server checks they
-- are within this many metres of its interiorCoords. Generous on purpose: it
-- stops a manager of one store acting on another, it is not a cheat detector.
Config.StoreEnterRadius = 120.0

-- ── Access ──────────────────────────────────────────────────────────────────
-- Store access is per store. Each store owner hires staff and decides what
-- every position may do, in the Console's Staff tab.
-- Corporate tools (base prices, product names, adding products) need this ACE,
-- for example in server.cfg:  add_ace group.admin youtool.admin allow
Config.Roles = {
  corporateAce = 'youtool.admin',
}

-- ── Debug & support ─────────────────────────────────────────────────────────
-- Extra [YouTool ...] console output. Real errors always print.
--   true / false (ship false)
Config.Debug = false

-- DEVELOPMENT ONLY. true gives EVERY player every store permission and
-- corporate admin. Keep false on a live server. To see what a position can do,
-- use /youtool_viewas <role> instead.
Config.Manager = {
  devBypass = false,
}

-- Diagnostic commands for server admins, run from the server console or by
-- players with the ACE below. In game they always test yourself; from the
-- console pass a player id:
--   /youtool_diag [id]     — what YouTool detected (framework, housing script)
--   /youtool_testall [id]  — full housing test: places a few test items in
--                            that player's house and makes one real purchase
-- false = the commands are not registered.
Config.TestCommands = {
  enabled = true,
  acePerm = 'youtool.tester',
}
