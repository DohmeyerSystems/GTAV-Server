Config = {}

-- Taste zum Öffnen (Spieler können sie in den FiveM-Einstellungen → Tastenbelegung → FiveM ändern)
Config.Key = 'F6'

-- Servername, Website und Discord kommen aus der server.cfg (setr ds:servername / ds:website / ds:discord)

-- Links im Tab "Server" (leer lassen = ausblenden)
Config.RulesLink = 'aurelia-life.de'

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

-- Übersicht im Tab "Einstellungen" (nur Anzeige). Tasten wie auf der deutschen Tastatur beschriftet:
-- FiveM speichert nach US-Position, dort sind Y und Z vertauscht (Radialmenü „z“ = Taste Y, Tempomat „Y“ = Taste Z).
Config.Keybinds = {
    { key = 'F6', label = 'Spieler-Tablet' },
    { key = 'F2', label = 'Inventar' },
    { key = 'K', label = 'Kofferraum (am Heck) / Handschuhfach (im Auto)' },
    { key = 'TAB', label = 'Hotbar einblenden (1–5 benutzen)' },
    { key = 'L-ALT', label = 'Interagieren (ox_target) – Personen, Türen, Kofferraum' },
    { key = 'Y', label = 'Radialmenü (im Auto: Fahrzeug)' },
    { key = 'M', label = 'Handy' },
    { key = 'N', label = 'Sprechen (Push-to-Talk)' },
    { key = 'CAPS', label = 'Über Funk sprechen' },
    { key = '^', label = 'Sprechlautstärke wechseln' },
    { key = 'I', label = 'HUD-Einstellungen' },
    { key = 'F5', label = 'Emote-Menü (X = abbrechen)' },
    { key = 'STRG', label = 'Ducken / Schleichen' },
    { key = 'H', label = 'Hände hoch' },
    { key = 'G', label = 'Notruf (wenn bewusstlos)' },
    { key = 'L', label = 'Fahrzeug auf-/abschließen' },
    { key = 'G', label = 'Motor an/aus (am Steuer)' },
    { key = 'J', label = 'Kurzschließen (ohne Schlüssel)' },
    { key = 'B', label = 'Anschnallen / Abschnallen' },
    { key = '← / →', label = 'Blinker links / rechts' },
    { key = '↓', label = 'Warnblinker' },
    { key = '↑', label = 'Eigenes Fenster hoch/runter' },
    { key = 'O', label = 'Sitz wechseln' },
    { key = 'Z', label = 'Tempomat' },
    { key = '/taxi', label = 'NPC-Taxi rufen (E = Fahrt überspringen)' },
}
