Config = {}

-- Whitelist aktiv? (false = jeder darf joinen)
Config.Enabled = true

-- Diese Identifier-Typen werden gegen die Whitelist geprüft.
-- Ein Treffer reicht. Empfehlung: discord (Bewerbung läuft meist über Discord)
-- und license als Fallback.
Config.IdentifierTypes = { 'discord', 'license', 'license2', 'fivem' }

-- Wer dieses ACE-Recht hat, kommt immer rein (siehe permissions.cfg)
Config.BypassAce = 'ds.whitelist.bypass'

-- Diese Gruppe(n) dürfen /whitelist benutzen
Config.AdminGroups = { 'group.admin' }

-- Wird beim Ablehnen angezeigt
Config.Messages = {
    checking = 'Whitelist wird geprüft …',
    denied = 'Du bist nicht auf der Whitelist.\n\nBewirb dich auf aurelia-life.de oder im Discord (dsc.gg/aurelia-life) und gib dabei diese Kennung an:\n%s',
    noIdentifier = 'Bitte starte FiveM mit verknüpftem Discord-Account (Einstellungen → Konten).',
}
