-- CREATOR — /boxarcade in-game placement tool. (OPEN config)
-- Access: the ACE below (add_ace group.admin prompt_boxing.creator allow)
-- OR Config.devMode = true (dev servers). Playing needs no permission.
Config.Creator = {
    ace          = 'prompt_boxing.creator',
    maxDistance  = 50.0,   -- server rejects placements farther than this from the player
    ghostAlpha   = 150,
    rotateStep   = 5.0,    -- degrees per scroll notch
    heightRate   = 0.5,    -- metres per second while an arrow key is held (disables ground snap)
    raycastRange = 30.0,

    -- PlaceObjectOnGroundProperly rests the cabinet on its collision bound,
    -- which floats ~10cm above the visual feet - this offset corrects it.
    snapOffset   = -0.10,
}
