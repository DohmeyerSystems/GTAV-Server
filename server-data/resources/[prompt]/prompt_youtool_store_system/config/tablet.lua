-- ════════════════════════════════════════════════════════════════════════════
--  TABLET, CART & INTERACTION (open file)
-- ════════════════════════════════════════════════════════════════════════════

Config.Tablet = {
  -- Default key that opens the tablet inside a store. Players can rebind it in
  -- GTA Settings → Key Bindings → FiveM; this only sets the starting key.
  showKey = 'E',

  -- The "[E] Open Tablet" hint shown inside a store while the tablet is closed.
  --   'nui'    — YouTool's own on-screen prompt (default)
  --   'ox_lib' — ox_lib's text UI
  --   'none'   — no hint
  prompt = 'nui',
}

Config.Cart = {
  maxItems = 50,   -- most items one cart may hold
}

Config.Target = {
  distance = 2.5,  -- how close (m) a player must be to target a store prop
}

-- Tablet sounds.
--   false    — no sounds
--   'native' — subtle GTA menu sounds
Config.Sounds = {
  ui = false,
}
