ServerConfig = {}

-- Anzahl Charakter-Slots pro Account
ServerConfig.DefaultSlots = 2

-- Abweichende Slot-Anzahl für einzelne Accounts (license2:... oder license:...)
ServerConfig.SlotOverrides = {
    -- ['license2:abcdef0123456789'] = 4,
}

-- Verbotene Wörter in Namen (Kleinschreibung, Teilstring-Treffer)
ServerConfig.BlockedNameParts = {
    'admin', 'support', 'test', 'hitler', 'nazi',
}

-- Verbotene komplette Namen (Kleinschreibung, "vorname nachname")
ServerConfig.BlockedFullNames = {
    ['john doe'] = true,
    ['max mustermann'] = true,
}
