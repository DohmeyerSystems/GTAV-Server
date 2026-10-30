Config = {}

-- Taste zum Öffnen des Tablets (Spieler können sie in den FiveM-Einstellungen → Tastenbelegung → FiveM ändern)
Config.Key = 'F6'

-- Job-Apps: erscheinen automatisch auf dem Tablet, je nach Job (Name oder Typ), Firma, Gang oder Teamrecht.
-- art: 'dienst' (ds_diensttablet), 'werkstatt' (ds_mechaniker), 'mdt' (ds_mdt), 'firma' (ds_firmen), 'crew' (ds_gangs), 'admin' (ds_admin), 'karriere' (ds_karriere)
Config.JobApps = {
    { key = 'rettung', name = 'Rettungsdienst', art = 'dienst', jobs = { ambulance = true }, icon = 'rettung' },
    { key = 'klinik', name = 'Klinik', art = 'dienst', jobs = { krankenhaus = true }, icon = 'klinik' },
    { key = 'taxi', name = 'Taxi', art = 'dienst', jobs = { taxi = true }, icon = 'taxi' },
    { key = 'autohaus', name = 'Autohaus', art = 'dienst', jobs = { cardealer = true }, icon = 'autohaus' },
    { key = 'immobilien', name = 'Immobilien', art = 'dienst', jobs = { realestate = true }, icon = 'immobilien' },
    { key = 'werkstatt', name = 'Werkstatt', art = 'werkstatt', jobs = { mechanic = true }, icon = 'werkstatt' },
    { key = 'mdt', name = 'MDT', art = 'mdt', jobTypen = { leo = true }, icon = 'mdt' },
    { key = 'firma', name = 'Firma', art = 'firma', icon = 'firma' },
    { key = 'crew', name = 'Crew', art = 'crew', icon = 'crew' },
    { key = 'admin', name = 'Admin', art = 'admin', icon = 'admin' },
}
Config.AdminAce = 'ds.admin.support' -- ab dieser Stufe erscheint die Admin-App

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
    { key = 'F6', label = 'Tablet (alle Apps, Job-Apps je nach Job)' },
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
