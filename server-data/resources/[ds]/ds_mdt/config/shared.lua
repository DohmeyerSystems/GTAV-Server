Config = {}

-- Taste zum Öffnen (nur Polizei im Dienst). Zusätzlich: Laptop im Revier (ds_police).
Config.Key = 'F7'

Config.Title = 'LSPD · Mobile Data Terminal'

-- Ab welchem Rang (grade.level) darf man ...
Config.Permissions = {
    closeWarrant = 0,   -- Fahndung erledigen
    deleteNote = 2,     -- Notizen löschen
}

-- Haft nur verhängen, wenn die Person höchstens so weit entfernt ist (Meter)
Config.JailDistance = 10.0

-- Strafkatalog (Beispiele – an euer Regelwerk anpassen!)
-- fine = Bußgeld in $, jail = Haft in Minuten
Config.PenalCode = {
    { id = 'V1', category = 'Verkehr', label = 'Geschwindigkeitsüberschreitung', fine = 500, jail = 0 },
    { id = 'V2', category = 'Verkehr', label = 'Rotlichtverstoß', fine = 500, jail = 0 },
    { id = 'V3', category = 'Verkehr', label = 'Fahren ohne Führerschein', fine = 2500, jail = 0 },
    { id = 'V4', category = 'Verkehr', label = 'Gefährlicher Eingriff in den Straßenverkehr', fine = 5000, jail = 10 },
    { id = 'V5', category = 'Verkehr', label = 'Unfallflucht', fine = 5000, jail = 5 },
    { id = 'V6', category = 'Verkehr', label = 'Flucht vor der Polizei', fine = 7500, jail = 15 },

    { id = 'O1', category = 'Ordnung', label = 'Beleidigung', fine = 1000, jail = 0 },
    { id = 'O2', category = 'Ordnung', label = 'Ruhestörung', fine = 500, jail = 0 },
    { id = 'O3', category = 'Ordnung', label = 'Verweigerung der Identitätsfeststellung', fine = 1500, jail = 5 },
    { id = 'O4', category = 'Ordnung', label = 'Widerstand gegen Vollstreckungsbeamte', fine = 5000, jail = 15 },
    { id = 'O5', category = 'Ordnung', label = 'Behinderung von Rettungskräften', fine = 3000, jail = 10 },

    { id = 'G1', category = 'Gewalt', label = 'Körperverletzung', fine = 5000, jail = 15 },
    { id = 'G2', category = 'Gewalt', label = 'Gefährliche Körperverletzung', fine = 10000, jail = 30 },
    { id = 'G3', category = 'Gewalt', label = 'Geiselnahme', fine = 25000, jail = 60 },
    { id = 'G4', category = 'Gewalt', label = 'Versuchter Mord', fine = 30000, jail = 80 },
    { id = 'G5', category = 'Gewalt', label = 'Mord', fine = 50000, jail = 120 },

    { id = 'E1', category = 'Eigentum', label = 'Diebstahl', fine = 2500, jail = 10 },
    { id = 'E2', category = 'Eigentum', label = 'Fahrzeugdiebstahl', fine = 7500, jail = 20 },
    { id = 'E3', category = 'Eigentum', label = 'Einbruch', fine = 7500, jail = 20 },
    { id = 'E4', category = 'Eigentum', label = 'Raub / Überfall', fine = 15000, jail = 40 },
    { id = 'E5', category = 'Eigentum', label = 'Bankraub', fine = 30000, jail = 60 },
    { id = 'E6', category = 'Eigentum', label = 'Sachbeschädigung', fine = 2000, jail = 0 },

    { id = 'W1', category = 'Waffen', label = 'Unerlaubter Waffenbesitz', fine = 10000, jail = 20 },
    { id = 'W2', category = 'Waffen', label = 'Schusswaffengebrauch in der Öffentlichkeit', fine = 10000, jail = 25 },

    { id = 'D1', category = 'Drogen', label = 'Besitz von Betäubungsmitteln (geringe Menge)', fine = 2500, jail = 5 },
    { id = 'D2', category = 'Drogen', label = 'Handel mit Betäubungsmitteln', fine = 15000, jail = 40 },

    { id = 'S1', category = 'Staat', label = 'Bestechung', fine = 10000, jail = 20 },
    { id = 'S2', category = 'Staat', label = 'Amtsanmaßung', fine = 7500, jail = 15 },
}
