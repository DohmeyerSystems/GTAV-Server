Config = {}

Config.KeyItem = 'fahrzeugschluessel'

-- Taste zum Auf-/Abschließen und maximaler Abstand zum Fahrzeug
Config.LockKey = 'L'
Config.LockDistance = 6.0

-- Fahrzeugklassen ohne Schlüssel (13 = Fahrräder)
Config.NoKeyClasses = { [13] = true }

-- Geparkte NPC-Fahrzeuge: Anteil, der abgeschlossen ist (0.0–1.0)
Config.NpcLockedChance = 0.85

-- NPC-Fahrer aus dem Auto ziehen nur mit Schusswaffe in der Hand (Carjacking)
Config.CarjackRequiresWeapon = true

-- Aufbrechen mit Dietrich
Config.Lockpick = {
    items = { lockpick = { breakChance = 0.35, difficulty = { 'easy', 'medium', 'medium' } },
              advancedlockpick = { breakChance = 0.10, difficulty = { 'easy', 'easy', 'medium' } } },
    alarmChance = 0.6, -- Alarm bei erfolgreichem Aufbrechen (bei Fehlschlag immer)
    cooldown = 5,      -- Sekunden zwischen zwei Versuchen
}

-- Kurzschließen im Fahrzeug ohne Schlüssel
Config.Hotwire = {
    key = 'J',
    duration = 8000,
    difficulty = { 'easy', 'medium', 'medium', 'hard' },
    cooldown = 15, -- Sekunden nach einem Fehlschlag
}
