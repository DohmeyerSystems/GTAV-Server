-- Übernehmbare Job-Betriebe (Phase 6b, Betreiber-Adapter). Ohne Betreiber laufen sie als Staatsbetrieb weiter
-- (Qbox-Job, Job-Konto, ds_karriere). Mit Betreiber zahlt und kassiert das Firmenkonto, die Firma bestimmt Personal und Ränge.
--   key      job:kennung – kennung = Werkstatt-ID in ds_mechaniker/config.lua (nicht mehr ändern, wenn ein Betrieb übernommen ist)
--   modul    Branchen-Modul, das eine Firma für die Übernahme braucht (config/branchen.lua)
--   preis    Kaufpreis (Firmenkonto → Staatskasse); Rückgabe an die Stadt zu Config.RueckkaufStadt
--   pacht    zusätzliche Wochenpacht (läuft mit der Pacht der Gewerbeflächen)
-- Werkzeug, Lagerbestand und Spinde gehören zum Betrieb: Sie gehen bei Übernahme und Rückgabe mit.
Config.Betriebe = {
    { key = 'mechanic:burton', job = 'mechanic', kennung = 'burton', label = 'Los Santos Customs Burton', modul = 'werkstatt',
        preis = 180000, pacht = 1800, coords = vec3(-334.3, -134.9, 38.6) },
    { key = 'mechanic:sandy', job = 'mechanic', kennung = 'sandy', label = 'Los Santos Customs Sandy Shores', modul = 'werkstatt',
        preis = 90000, pacht = 1000, coords = vec3(1180.8, 2640.1, 38.55) },
}

-- Je Job: Recht für den Dienst, höchster Qbox-Grad für Firmenpersonal und Grad-Namen für die Rollen-Einstellung.
-- maxGrad bleibt unter dem Chef-Grad des Staatsbetriebs (mechanic 4 = Werkstattleitung mit Zugriff aufs Job-Konto und Boss-Menü).
Config.BetriebJobs = {
    mechanic = { label = 'Werkstatt', recht = 'werkstatt.arbeiten', maxGrad = 3,
        grade = { [0] = 'Auszubildende/r', [1] = 'Geselle/Gesellin', [2] = 'Altgeselle/Altgesellin', [3] = 'Meister/in' } },
}

Config.MaxBetriebeProFirma = 2
