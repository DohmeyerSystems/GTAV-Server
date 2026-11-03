-- Übernehmbare Job-Betriebe (Phase 6b, Betreiber-Adapter). Ohne Betreiber laufen sie als Staatsbetrieb weiter
-- (Qbox-Job, Job-Konto, ds_karriere). Mit Betreiber zahlt und kassiert das Firmenkonto, die Firma bestimmt Personal und Ränge.
--   key      job:kennung – kennung = Werkstatt-ID in ds_mechaniker/config.lua (nicht mehr ändern, wenn ein Betrieb übernommen ist)
--   modul    Branchen-Modul, das eine Firma für die Übernahme braucht (config/branchen.lua)
--   preis    Kaufpreis (Firmenkonto → Staatskasse); Rückgabe an die Stadt zu Config.RueckkaufStadt
--   pacht    zusätzliche Wochenpacht (läuft mit der Pacht der Gewerbeflächen)
--   coords   Lage für die Karte; ohne coords fragt ds_firmen ds_mechaniker (Werkstatt muss dort in Betrieb sein)
-- Werkzeug, Lagerbestand und Spinde gehören zum Betrieb: Sie gehen bei Übernahme und Rückgabe mit.
Config.Betriebe = {
    { key = 'mechanic:burton', job = 'mechanic', kennung = 'burton', label = 'Los Santos Customs Burton', modul = 'werkstatt',
        preis = 180000, pacht = 1800, coords = vec3(-334.3, -134.9, 38.6) },
    { key = 'mechanic:sandy', job = 'mechanic', kennung = 'sandy', label = 'Los Santos Customs Sandy Shores', modul = 'werkstatt',
        preis = 90000, pacht = 1000, coords = vec3(1180.8, 2640.1, 38.55) },
    -- [fmfranco]-Interiors: Lage kommt aus ds_mechaniker (/werkstattpunkt); übernehmbar erst, wenn dort alle Punkte gesetzt sind
    { key = 'mechanic:tuner', job = 'mechanic', kennung = 'tuner', label = 'Tuner-Werkstatt', modul = 'werkstatt', preis = 140000, pacht = 1500 },
    { key = 'mechanic:rusty', job = 'mechanic', kennung = 'rusty', label = 'Rusty Garage', modul = 'werkstatt', preis = 70000, pacht = 800 },
    -- [ds_immobilien] Immobilienagentur (Büro Dynasty 8, Rockford Hills – Lage bei Bedarf anpassen, Stempeluhr: ds_immobilien Config.Agentur)
    { key = 'realestate:agentur', job = 'realestate', kennung = 'agentur', label = 'Immobilienagentur Los Santos', modul = 'immobilien',
        preis = 150000, pacht = 1500, coords = vec3(-716.4, 261.1, 84.1) },
}

-- Je Job: Recht für den Dienst, höchster Qbox-Grad für Firmenpersonal und Grad-Namen für die Rollen-Einstellung.
-- maxGrad bleibt unter dem Chef-Grad des Staatsbetriebs (mechanic 4 = Werkstattleitung mit Zugriff aufs Job-Konto und Boss-Menü).
Config.BetriebJobs = {
    realestate = { label = 'Immobilien', recht = 'immobilien.arbeiten', maxGrad = 3,
        grade = { [0] = 'Auszubildende/r', [1] = 'Makler/in', [2] = 'Senior-Makler/in', [3] = 'Teamleitung' } },
    mechanic = { label = 'Werkstatt', recht = 'werkstatt.arbeiten', maxGrad = 3,
        grade = { [0] = 'Auszubildende/r', [1] = 'Geselle/Gesellin', [2] = 'Altgeselle/Altgesellin', [3] = 'Meister/in' } },
}

Config.MaxBetriebeProFirma = 2
