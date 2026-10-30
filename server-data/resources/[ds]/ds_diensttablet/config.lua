Config = {}

-- Keine eigene Taste mehr: geöffnet wird über das Tablet (ds_tablet, F6) → Job-App (Config.JobApps in ds_tablet)

-- Job → Modul. Die Polizei hat ihr MDT, die Werkstatt ihr Werkstatt-Tablet.
Config.Jobs = {
    ambulance = 'rettung',
    krankenhaus = 'rettung',
    taxi = 'taxi',
    cardealer = 'autohaus',
    realestate = 'immobilien',
}

Config.ModulLabel = { rettung = 'Rettungsdienst', taxi = 'Taxi', autohaus = 'Autohaus', immobilien = 'Immobilien' }

-- Taxameter (Spieler-Taxi): Grundpreis + je km gefahrene Strecke + je Minute Wartezeit (unter 10 km/h)
Config.Taxameter = { grund = 40, proKm = 30, proMinWarten = 1, maxKmh = 250 }

-- Rechnungsvorlagen je Modul (Betrag vorschlagen, änderbar)
Config.Vorlagen = {
    rettung = {
        { label = 'Einsatzpauschale', betrag = 500 }, { label = 'Wiederbelebung', betrag = 1500 }, { label = 'Wundversorgung', betrag = 300 },
        { label = 'Krankentransport', betrag = 800 }, { label = 'Ambulante Untersuchung', betrag = 150 }, { label = 'Röntgen und Gips', betrag = 1200 },
        { label = 'Operation (Schussverletzung)', betrag = 3500 },
    },
    taxi = { { label = 'Taxifahrt', betrag = 100 }, { label = 'Wartezeit', betrag = 25 }, { label = 'Gepäck/Sonderfahrt', betrag = 50 } },
    autohaus = { { label = 'Zulassungsservice', betrag = 250 }, { label = 'Fahrzeugüberführung', betrag = 500 }, { label = 'Anzahlung', betrag = 5000 } },
    immobilien = { { label = 'Courtage', betrag = 2500 }, { label = 'Wertgutachten', betrag = 750 }, { label = 'Besichtigungstermin', betrag = 100 } },
}

-- Patientenakte: Arten von Einträgen
Config.AkteArten = { 'Behandlung', 'Diagnose', 'Medikation', 'Transport', 'Notiz' }

-- Untersuchung (Daten aus ds_koerper)
Config.Zonen = { kopf = 'Kopf', brust = 'Brust', bauch = 'Bauch', arm_l = 'Linker Arm', arm_r = 'Rechter Arm', bein_l = 'Linkes Bein', bein_r = 'Rechtes Bein' }
Config.Verletzungen = { prellung = 'Prellung', schnitt = 'Schnittwunde', schuss = 'Schusswunde', bruch = 'Knochenbruch', verbrennung = 'Verbrennung' }
Config.Stufen = { 'leicht', 'mittel', 'schwer' }

-- Statusmeldungen (wie in der Handy-App „Dienste“, gemeinsamer Statebag ds_fms)
Config.FMS = { 'Einsatzbereit (Funk)', 'Einsatzbereit (Wache)', 'Einsatz übernommen', 'Am Einsatzort', 'Sprechwunsch', 'Nicht einsatzbereit' }
