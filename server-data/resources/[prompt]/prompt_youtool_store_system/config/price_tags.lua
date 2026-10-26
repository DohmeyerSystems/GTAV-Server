-- ════════════════════════════════════════════════════════════════════════════
--  PRICE TAGS & PRICE BOARDS (open file)
-- ════════════════════════════════════════════════════════════════════════════

-- Price tags that managers place next to display furniture in the store.
-- Each tag shows the live price, including the store's markup.
--   enabled  — true / false
--   currency — symbol, and position 'before' ($100) or 'after' (100€)
Config.PriceTags = {
  enabled  = true,
  currency = { symbol = '$', position = 'before' },
}

-- The price boards built into the store (the printed price tables). With this
-- on, their prices are drawn live from the catalog, so price and markup changes
-- show up in the store.
--   enabled  — true / false (false = the script doesn't draw board prices; keep true)
--   currency — as above
Config.PriceAtlas = {
  enabled  = true,
  currency = { symbol = '$', position = 'before' },
}
