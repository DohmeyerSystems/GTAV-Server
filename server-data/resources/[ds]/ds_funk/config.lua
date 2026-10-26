Config = {}

Config.Item = 'radio'

-- Funkgerät öffnen (zusätzlich: Item benutzen, /funk). Taste änderbar in den FiveM-Tastenbelegungen.
Config.Taste = 'PAGEUP'

-- Kanäle 1 bis `Geschuetzt` sind Behördenfunk: nur die hier eingetragenen, nur mit passendem Job (und ggf. im Dienst).
-- Digital wie der echte BOS-Funk: läuft über die Funkmasten, klar oder gar nicht, Sprecher wird angezeigt.
-- Alle Kanäle darüber (bis `MaxKanal`, zwei Nachkommastellen) sind offener Jedermannfunk: analog, direkte Reichweite, Rauschen.
--   typen = { leo = 0 } → alle Jobs dieses Typs (Polizei: police, bcso, sasp) ab Rang 0
--   jobs  = { ambulance = 0 } → einzelne Jobs ab Rang
Config.Geschuetzt = 10
Config.MaxKanal = 999.99
Config.Kanaele = {
    { nr = 1, name = 'Leitstelle Polizei', typen = { leo = 0 }, dienst = true },
    { nr = 2, name = 'Polizei Einsatz 1', typen = { leo = 0 }, dienst = true },
    { nr = 3, name = 'Polizei Einsatz 2', typen = { leo = 0 }, dienst = true },
    { nr = 4, name = 'Polizei Führung', typen = { leo = 3 }, dienst = true },
    { nr = 5, name = 'Leitstelle Rettungsdienst', jobs = { ambulance = 0, krankenhaus = 0 }, dienst = true },
    { nr = 6, name = 'Rettungsdienst Einsatz', jobs = { ambulance = 0, krankenhaus = 0 }, dienst = true },
    { nr = 7, name = 'BOS gemeinsam', typen = { leo = 0 }, jobs = { ambulance = 0, krankenhaus = 0 }, dienst = true },
    { nr = 8, name = 'Werkstatt & Abschleppdienst', jobs = { mechanic = 0, tow = 0 } },
    { nr = 9, name = 'Taxi', jobs = { taxi = 0 } },
    { nr = 10, name = 'Behörden & Justiz', jobs = { lawyer = 0, judge = 0 }, typen = { leo = 2 } },
}

-- Empfang über die Funkmasten (Behördenfunk). Werte 0–1: 1 = am Mast, 0 = kein Netz.
Config.Digital = {
    innenAbzug = 0.25,  -- Gebäude, Tunnel, Tiefgarage
    klar = 0.15,        -- ab hier klare Verbindung (Verbindung = schwächere der beiden Seiten)
    abgehackt = 0.06,   -- darunter abgehackt, noch darunter nichts
}

-- Jedermannfunk: direkte Reichweite Gerät zu Gerät (wie PMR-Funk)
Config.Analog = {
    reichweite = 2500,  -- Meter im Freien
    innenAbzug = 0.2,   -- je Seite in Gebäuden
    klar = 0.5,         -- darüber kaum Rauschen
    rauschen = 0.25,    -- dazwischen deutliches Rauschen, darunter stark gestört
    weg = 0.06,         -- darunter kommt nichts an
}

-- Akku in Prozent (im Item gespeichert). Verbrauch nur, solange das Gerät an ist.
Config.Akku = {
    verbrauch = 0.25,   -- je Minute → gut 6,5 Stunden
    ladenAuto = 2,      -- je Minute im Fahrzeug mit laufendem Motor (Ladeschale)
}

-- Funk-Status (Polizei, wie im MDT)
Config.StatusJobTyp = 'leo'
-- Notruftaste: Polizei im Dienst und diese Jobs
Config.NotrufJobs = { ambulance = true, krankenhaus = true }
