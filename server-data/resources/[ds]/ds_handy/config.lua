Config = {}

Config.Modell = 'iFruit 18'
Config.Taste = 'M'
Config.GeraetItem = 'phone'      -- bleibt „phone“, damit andere Scripts (Einreise …) weiter funktionieren
Config.SimItem = 'simkarte'
Config.Farben = { 'Schwarz', 'Weiß', 'Blau', 'Pink', 'Titan' }

-- Rufnummern: deutsches Mobilfunkformat (Vorwahl + 7 Ziffern)
Config.Vorwahlen = { '0151', '0157', '0160', '0162', '0170', '0172', '0176', '0177' }
Config.Wunschnummer = 250        -- Aufpreis für eine Wunschnummer

-- Notruf (geht immer – ohne SIM, ohne Guthaben, auch im Funkloch des eigenen Anbieters)
Config.Notruf = {
    ['110'] = 'polizei',
    ['112'] = 'rettung',
    ['911'] = 'frage', -- Leitstelle fragt: Polizei oder Rettungsdienst?
}

---------------------------------------------------------------------------
-- Tarife (Preise in $; Minuten/SMS in Cent). periode = Tage
---------------------------------------------------------------------------
Config.Tarife = {
    prepaid = {
        label = 'Prepaid Basic', art = 'prepaid', simPreis = 10, startguthaben = 5,
        minute = 9, sms = 9, startdaten = 1024, beschreibung = '9 ¢/Min., 9 ¢/SMS, 1 GB Startpaket',
    },
    smart = {
        label = 'Prepaid Smart', art = 'prepaid', simPreis = 10, startguthaben = 25, abo = 25, periode = 30,
        minute = 0, sms = 0, daten = 8192, beschreibung = '$25 / 30 Tage vom Guthaben: Flat + 8 GB',
    },
    vertrag = {
        label = 'Vertrag Unlimited', art = 'vertrag', simPreis = 0, abo = 60, periode = 30,
        minute = 0, sms = 0, daten = -1, beschreibung = '$60 / 30 Tage vom Bankkonto: Flat + unbegrenzt Daten',
    },
}

-- Datenpakete (zubuchbar in Einstellungen → Mobilfunk, vom Guthaben)
Config.Datenpakete = {
    { mb = 2048, preis = 5, label = '2 GB / 30 Tage' },
    { mb = 10240, preis = 12, label = '10 GB / 30 Tage' },
}

-- Datenverbrauch in MB
Config.Daten = { imessage = 0.1, imessageMitStandort = 0.3, videoProMinute = 8 } -- Videoanruf: ca. 8 MB je Minute (über WLAN frei)

-- Telefonate
Config.Telefon = {
    konferenzMax = 5,          -- Teilnehmer je Gespräch (Zusammenführen)
    lautsprecherRadius = 3.0,  -- Umstehende in diesem Umkreis hören beim Lautsprecher mit (und werden gehört)
    klingelnSekunden = 30,     -- danach „Keine Antwort“
    videoStart = 'front',      -- Videoanruf beginnt mit 'front' (Selfie-Ansicht) oder 'rueck' (normales Spielbild)
    videoFps = 24,             -- Live-Bild: Bilder je Sekunde (direkt bzw. über TURN)
    stun = { 'stun:stun.l.google.com:19302', 'stun:stun1.l.google.com:19302' },
    turnGueltig = 3600,        -- Sekunden: so lange gelten die TURN-Zugangsdaten (TURN: ds_handy:turn_url/turn_secret in secrets.cfg)
}

---------------------------------------------------------------------------
-- Mobilfunkladen: Verkaufsstand mit Tresen (die Elektronikläden in GTA sind nicht begehbar).
-- Ort ingame setzen: /handyladen (Team) – dort hinstellen, wo der Verkäufer stehen soll, Blick zu den Kunden.
-- Der gesetzte Ort wird gespeichert und gilt vor diesen Standardkoordinaten (geschätzt, vor dem Digital Den in Little Seoul).
---------------------------------------------------------------------------
Config.Laden = {
    label = 'iFruit Store & Mobilfunk',
    npc = { model = 'a_f_y_business_02', coords = vec4(-660.5, -861.5, 24.5, 0.0) },
    stand = { tresen = 'prop_table_03', deko = 'prop_npc_phone_02', abstand = 0.9 }, -- Tresen vor dem Verkäufer (nil = ohne)
    recht = 'group.admin',
    blip = { sprite = 521, color = 3 },
    preise = { phone = 899, ladekabel = 19, powerbank = 49 },
    aufladen = { 10, 25, 50, 100 },
}

---------------------------------------------------------------------------
-- Netz: Funkmasten { x, y, Reichweite in m }. Signal = bester Mast; Innenräume dämpfen.
---------------------------------------------------------------------------
Config.Funkmasten = Funkmasten -- Liste in funkmasten.lua (gemeinsam mit ds_funk)

---------------------------------------------------------------------------
-- Akku (Prozent). Verbrauch je Minute, Laden je Minute
---------------------------------------------------------------------------
Config.Akku = {
    standby = 0.2,   -- ~8 Stunden Standby
    bildschirm = 1.5,
    anruf = 1.0,     -- zusätzlich während eines Gesprächs
    video = 2.5,     -- zusätzlich während eines Videoanrufs (statt anruf)
    ladenAuto = 4,   -- Ladekabel im Fahrzeug (Motor an)
    ladenZuhause = 6, -- Ladekabel in der eigenen Wohnung
    powerbank = 3,   -- je Minute, solange Powerbank-Ladung da ist
    powerbankKapazitaet = 150, -- 1,5 volle Ladungen
}

---------------------------------------------------------------------------
-- App Store: Apps zum Laden/Löschen (groesse in MB = Datenvolumen beim Laden ohne WLAN)
-- System-Apps (Telefon, Nachrichten, Kontakte, Einstellungen, App Store) sind immer da.
---------------------------------------------------------------------------
Config.Apps = {
    { key = 'karten', name = 'Karten', groesse = 85, kategorie = 'Navigation', beschreibung = 'Straßenkarte mit PLZ und Hausnummern, Suche, Wegpunkt. Ca. 1 MB pro Minute.' },
    { key = 'banking', name = 'Banking', groesse = 60, kategorie = 'Finanzen', beschreibung = 'Fleeca Online-Banking: Kontostand, Zahlungen, Überweisen per Kontonummer, offene Rechnungen, Karten sperren, Kredite und Bonität. Anmeldung mit der Karten-PIN.' },
    { key = 'rechnungen', name = 'Rechnungen', groesse = 15, kategorie = 'Finanzen', beschreibung = 'Offene Rechnungen und Bußgelder ansehen und bezahlen.' },
    { key = 'mail', name = 'Mail', groesse = 40, kategorie = 'Produktivität', beschreibung = 'Postfach für Mails von Behörden, Arbeitgebern und Firmen.' },
    { key = 'kamera', name = 'Kamera', groesse = 30, kategorie = 'Foto & Video', beschreibung = 'Fotos und Selfies aufnehmen.' },
    { key = 'fotos', name = 'Fotos', groesse = 25, kategorie = 'Foto & Video', beschreibung = 'Deine Fotos ansehen, löschen, als Hintergrund nutzen oder per iMessage senden.' },
    { key = 'notizen', name = 'Notizen', groesse = 8, kategorie = 'Produktivität', beschreibung = 'Notizen schreiben – im iFruit-Konto gesichert.' },
    { key = 'kalender', name = 'Kalender', groesse = 12, kategorie = 'Produktivität', beschreibung = 'Termine mit Erinnerung.' },
    { key = 'uhr', name = 'Uhr', groesse = 6, kategorie = 'Dienstprogramme', beschreibung = 'Wecker, Timer und Stoppuhr.' },
    { key = 'rechner', name = 'Rechner', groesse = 3, kategorie = 'Dienstprogramme', beschreibung = 'Taschenrechner.' },
    { key = 'wetter', name = 'Wetter', groesse = 10, kategorie = 'Wetter', beschreibung = 'Aktuelles Wetter in Los Santos.' },
    -- Phase 3: Stadtleben
    { key = 'garage', name = 'Garage', groesse = 35, kategorie = 'Navigation', beschreibung = 'Deine Fahrzeuge: Standort, Zustand, Zulassung, Versicherung und HU. Fahrzeug per GPS orten.' },
    { key = 'arbeit', name = 'Arbeit', groesse = 30, kategorie = 'Business', beschreibung = 'Job, Laufbahn und Beförderung, Bewerbungen, Firma und Immobilien auf einen Blick.' },
    { key = 'dienste', name = 'Dienste', groesse = 45, kategorie = 'Business', beschreibung = 'Mobile Leitstelle für Polizei, Rettungsdienst, Werkstatt und Taxi: Einsätze übernehmen, Status melden.' },
    { key = 'taxi', name = 'Taxi', groesse = 20, kategorie = 'Reisen', beschreibung = 'Taxi zu deinem Standort bestellen – Fahrer im Dienst oder Downtown Cab Co.' },
    { key = 'markt', name = 'Marktplatz', groesse = 40, kategorie = 'Shopping', beschreibung = 'Kleinanzeigen: Fahrzeuge, Immobilien, Dienstleistungen, Jobs und mehr.' },
    { key = 'birdy', name = 'Birdy', groesse = 70, kategorie = 'Soziale Netze', beschreibung = 'Was passiert gerade in Los Santos? Kurzbeiträge mit Fotos, Antworten und Likes.' },
    { key = 'news', name = 'Weazel News', groesse = 50, kategorie = 'Nachrichten', beschreibung = 'Nachrichten aus Los Santos – geschrieben von den Reportern von Weazel News. Eilmeldungen als Mitteilung.' },
    { key = 'crew', name = 'Crew', groesse = 18, kategorie = 'Soziale Netze', beschreibung = 'Deine Leute, eure Gebiete, eure Kasse. Ohne Crew: Einladungen annehmen oder eine eigene gründen.' },
    { key = 'firmen', name = 'Firmen', groesse = 28, kategorie = 'Business', beschreibung = 'Branchenbuch mit Bewertungen und Öffnungszeiten, Jobbörse mit Bewerbung, und für Personal: Kundenaufträge, Bons und Bewerbungen der eigenen Firma.' },
}

-- Datenverbrauch der Apps in MB je Aufruf (über WLAN kostenlos)
Config.AppDaten = { banking = 0.2, rechnungen = 0.1, mail = 0.05, wetter = 0.1, foto = 1.0,
    garage = 0.1, arbeit = 0.1, dienste = 0.05, taxi = 0.02, markt = 0.3, birdy = 0.5, news = 0.3, crew = 0.1, firmen = 0.3 }

-- Jobs für Taxi, Dienste und News
Config.TaxiJob = 'taxi'
Config.WerkstattJob = 'mechanic'
Config.ReporterJob = 'reporter'

-- Statusmeldungen (wie Funkmeldesystem; Polizei zusätzlich an ds_police/MDT)
Config.FMS = {
    [1] = 'Einsatzbereit (Funk)',
    [2] = 'Einsatzbereit (Wache)',
    [3] = 'Einsatz übernommen',
    [4] = 'Am Einsatzort',
    [5] = 'Sprechwunsch',
    [6] = 'Nicht einsatzbereit',
}

-- Marktplatz: Kleinanzeigen
Config.Markt = {
    tage = 7,        -- Laufzeit einer Anzeige
    maxJeKonto = 5,  -- aktive Anzeigen je iFruit-Konto
    kategorien = {
        { key = 'fahrzeuge', label = 'Fahrzeuge' },
        { key = 'immobilien', label = 'Immobilien' },
        { key = 'dienste', label = 'Dienstleistungen' },
        { key = 'jobs', label = 'Jobs' },
        { key = 'verkauf', label = 'Zu verkaufen' },
        { key = 'gesuch', label = 'Gesuche' },
        { key = 'sonstiges', label = 'Sonstiges' },
    },
}
