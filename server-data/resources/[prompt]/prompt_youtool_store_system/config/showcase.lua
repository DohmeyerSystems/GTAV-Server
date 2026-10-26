-- ════════════════════════════════════════════════════════════════════════════
--  SHOWCASE (open file) — demo mode for recording footage or a quick try-out
--
--  Runs the store on a bare server (ox_lib + a target script, no framework, no
--  database, no housing script). Money is free, every permission is granted and
--  a stand-in property accepts the order, so checkout completes. Stock, the
--  vault and Sales History all update for real, but the furniture is NOT
--  delivered anywhere, and the checkout message says so (`note` below).
--
--  Turning it on forces Config.MoneySystem = 'free', Config.Manager.devBypass =
--  true, Config.Delivery.mode = 'instant' and Config.Logistics.enabled = false.
--  Config.EconomyMode is left alone; set it to 'Active' to show the stock bars.
--
--  NEVER enable this on a live server: it hands out free furniture and full admin.
-- ════════════════════════════════════════════════════════════════════════════

Config.Showcase = {
  enabled     = false,
  -- Stand-in properties offered at checkout (more than one, so the property
  -- picker appears like it does for a player who owns several homes).
  properties  = { 'Mercer Villa', 'Vinewood Hills Apartment', 'Paleto Bay House' },
  -- Added to the checkout message ('' to hide).
  note        = ' (showcase demo - the furniture is not delivered)',
  displayName = 'Showcase Account',  -- name on the Console login (a bare server has no character names)
  displayRole = 'Store Owner',       -- position on the Console login ('' keeps the real one)
  -- Display names for identifiers saved in data/store_roles.json, so the Staff
  -- tab doesn't show every member as displayName. Showcase mode only.
  names = {
    -- ['demo_owner'] = 'Alex Mercer',
  },
}
