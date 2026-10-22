Config = {}

-- Taste zum Öffnen (Spieler können sie in den FiveM-Einstellungen → Tastenbelegung → FiveM ändern)
Config.Key = 'F6'

Config.ServerName = 'Los Santos RP'

-- Links im Tab "Server" (leer lassen = ausblenden)
Config.DiscordLink = 'discord.gg/deinserver'
Config.RulesLink = 'Regelwerk im Discord unter #regelwerk'

-- Wer zählt als Polizei bzw. Rettungsdienst (Job-Typ aus qbx_core shared/jobs.lua)
Config.PoliceJobType = 'leo'
Config.EmsJobType = 'ems'

-- Support-Anfragen
Config.Report = {
    categories = { 'Frage', 'Bug / Fehler', 'Regelverstoß melden', 'Sonstiges' },
    maxLength = 500,
    cooldown = 60, -- Sekunden zwischen zwei Anfragen
    staffAce = 'ds.support',
}

-- Übersicht im Tab "Einstellungen" (nur Anzeige)
Config.Keybinds = {
    { key = 'F6', label = 'Spieler-Tablet' },
    { key = 'TAB', label = 'Inventar' },
    { key = 'K', label = 'Kofferraum / Handschuhfach' },
    { key = 'F1', label = 'Schnellzugriff (Hotbar)' },
    { key = 'L-ALT', label = 'Interagieren (ox_target)' },
    { key = 'F5', label = 'Emote-Menü' },
    { key = 'I', label = 'HUD-Einstellungen' },
    { key = 'N', label = 'Sprechen (Push-to-Talk)' },
    { key = '^', label = 'Sprechlautstärke wechseln' },
    { key = 'M', label = 'Handy' },
    { key = 'G', label = 'Notruf (wenn bewusstlos)' },
    { key = '/taxi', label = 'NPC-Taxi rufen (E = Fahrt überspringen)' },
}
