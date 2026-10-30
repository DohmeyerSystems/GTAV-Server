Config = {}

-- Wer Übungen anlegen darf (/uebung, /testperson, /testnotruf). Live nutzbar, alles wird geloggt.
Config.Recht = 'group.admin'

Config.JobPolizei = 'leo' -- Job-Typ, der mit Testpersonen arbeiten kann
Config.JobRettung = 'ems'

Config.Notruf = {
    abstand = { 150.0, 600.0 }, -- Einsatzort zufällig in dieser Entfernung vom Admin (auf einer Straße)
    spawnRadius = 140.0,        -- die Szene entsteht, sobald Polizei/Rettung (oder der Admin) so nah ist
}
Config.Lebensdauer = 45 * 60    -- Sekunden, danach räumt der Server die Übung weg
Config.FluchtRadius = 14.0      -- „flieht“: läuft los, sobald Polizei im Dienst so nah ist

-- Fiktive Personalien. Bürger-ID immer „UEB“ + 5 Ziffern, Kennzeichen „UEB“ + 5 Zeichen:
-- so erkennt das MDT Übungsdaten und /uebung → „Testdaten löschen“ findet sie wieder.
Config.Vornamen = {
    m = { 'Jason', 'Tyler', 'Marcus', 'Kevin', 'Luis', 'Derek', 'Brandon', 'Victor', 'Sean', 'Andre', 'Travis', 'Miguel' },
    w = { 'Ashley', 'Brittany', 'Megan', 'Rosa', 'Tanya', 'Kayla', 'Monique', 'Erin', 'Lucia', 'Dana', 'Crystal', 'Nicole' },
}
Config.Nachnamen = { 'Miller', 'Hernandez', 'Johnson', 'Walker', 'Kowalski', 'Nguyen', 'Brooks', 'Ramirez', 'Fischer', 'Carter', 'Lopez', 'Hayes', 'Price', 'Moreno' }
Config.Nationalitaeten = { 'Amerikanisch', 'Amerikanisch', 'Amerikanisch', 'Mexikanisch', 'Deutsch', 'Kanadisch' }
Config.Modelle = {
    m = { 'a_m_y_stwhi_01', 'a_m_m_eastsa_01', 'a_m_y_genstreet_01', 'a_m_y_skater_01', 'a_m_m_soucent_02', 'a_m_y_hipster_02' },
    w = { 'a_f_y_genhot_01', 'a_f_m_eastsa_01', 'a_f_y_hipster_01', 'a_f_y_tourist_01', 'a_f_m_soucent_01' },
}
Config.Jobs = { 'Arbeitslos', 'Lagerarbeiter', 'Kellnerin', 'Kurierfahrer', 'Bauarbeiter', 'Verkäufer', 'Student' }
Config.Fahrzeuge = { { 'asea', 'Declasse Asea' }, { 'premier', 'Declasse Premier' }, { 'blista', 'Dinka Blista' },
    { 'emperor', 'Albany Emperor' }, { 'ingot', 'Vulcar Ingot' }, { 'primo', 'Albany Primo' }, { 'sultan', 'Karin Sultan' } }

-- Vorlagen für Testpersonen
--   verhalten: kooperativ | nervoes (flieht ggf. bei der Ausweiskontrolle) | flucht (läuft/fährt weg, sobald Polizei nah ist) | widerstand (wehrt sich beim ersten Fesseln)
--   fs/ws: Führerschein/Waffenschein, promille: Atemalkohol, fahndung: aktiver Haftbefehl im MDT
--   items: { name, anzahl } – landen in der Durchsuchung (ox_inventory), szenario: Standanimation
Config.Personen = {
    unauffaellig = { label = 'Unauffällige Person', verhalten = 'kooperativ', fs = true, items = { { 'phone', 1 }, { 'money', 60 } }, szenario = 'WORLD_HUMAN_STAND_MOBILE' },
    drogen       = { label = 'Person mit Drogen', verhalten = 'nervoes', fs = true, items = { { 'cokebaggy', 4 }, { 'joint', 2 }, { 'black_money', 450 }, { 'phone', 1 } }, szenario = 'WORLD_HUMAN_SMOKING' },
    fahndung     = { label = 'Person mit Haftbefehl', verhalten = 'flucht', fs = false, fahndung = 'Haftbefehl: schwerer Diebstahl (Übung)', items = { { 'lockpick', 2 }, { 'rolex', 1 } }, szenario = 'WORLD_HUMAN_HANG_OUT_STREET' },
    bewaffnet    = { label = 'Bewaffnet ohne Waffenschein', verhalten = 'widerstand', fs = true, ws = false, items = { { 'WEAPON_PISTOL', 1 }, { 'money', 120 } }, szenario = 'WORLD_HUMAN_STAND_IMPATIENT' },
    betrunken    = { label = 'Stark alkoholisiert', verhalten = 'kooperativ', fs = true, promille = 1.9, items = { { 'beer', 2 }, { 'money', 25 } }, betrunken = true },
    ladendieb    = { label = 'Ladendieb', verhalten = 'flucht', fs = true, items = { { 'rolex', 2 }, { 'beer', 3 } }, szenario = 'WORLD_HUMAN_STAND_IMPATIENT' },
    fahrer       = { label = 'Autofahrer (Verkehrskontrolle)', verhalten = 'kooperativ', fs = true, fahrzeug = 'faehrt', items = { { 'phone', 1 }, { 'money', 80 } } },
    fahrer_ohne  = { label = 'Fahrer ohne Führerschein, betrunken', verhalten = 'nervoes', fs = false, promille = 1.1, fahrzeug = 'faehrt', items = { { 'beer', 1 } } },
    raser        = { label = 'Fahrer flieht vor der Kontrolle', verhalten = 'flucht', fs = true, fahrzeug = 'faehrt', fahrzeugFahndung = 'Fahrzeug gestohlen (Übung)', items = { { 'lockpick', 1 } } },
}

-- Testnotrufe. teile: Personen (Vorlage), Fahrzeuge (leer/beschädigt), patient (Szenario aus ds_medical)
--   polizei/rettung: wer alarmiert wird
Config.Notrufe = {
    ladendiebstahl = { label = 'Ladendiebstahl', polizei = true, text = 'Ladendieb hat Ware eingesteckt und ist zu Fuß unterwegs. Beschreibung: dunkle Jacke.',
        teile = { { person = 'ladendieb' } } },
    streit         = { label = 'Streit / Ruhestörung', polizei = true, text = 'Zwei Personen streiten lautstark auf der Straße, einer wirkt betrunken.',
        teile = { { person = 'betrunken' }, { person = 'unauffaellig', abstand = 1.6 } } },
    verdaechtig    = { label = 'Verdächtige Person', polizei = true, text = 'Person schaut in parkende Autos und probiert Türen.',
        teile = { { person = 'fahndung' } } },
    drogen         = { label = 'Drogenhandel', polizei = true, text = 'Anwohner beobachten Übergaben an einer Ecke.',
        teile = { { person = 'drogen' }, { person = 'unauffaellig', abstand = 1.4 } } },
    fahrzeug       = { label = 'Gestohlenes Fahrzeug abgestellt', polizei = true, text = 'Fahrzeug steht seit Stunden mit eingeschlagener Scheibe am Straßenrand.',
        teile = { { fahrzeug = 'gestohlen' } } },
    raser          = { label = 'Raser / Fahrzeug flüchtig', polizei = true, text = 'Fahrzeug fährt mit hoher Geschwindigkeit und gefährdet andere.',
        teile = { { person = 'raser' } } },
    unfall         = { label = 'Verkehrsunfall mit Verletzten', polizei = true, rettung = true, text = 'Zwei Autos zusammengestoßen, eine Person liegt am Boden und blutet.',
        teile = { { fahrzeug = 'unfall' }, { fahrzeug = 'unfall', abstand = 4.5 }, { person = 'fahrer_ohne', zuFuss = true }, { patient = 'blutung', abstand = 3.0 } } },
    schuss         = { label = 'Person angeschossen', polizei = true, rettung = true, text = 'Schüsse gehört, eine Person liegt am Boden.',
        teile = { { patient = 'blutung' } } },
    sturz          = { label = 'Gestürzte Person', rettung = true, text = 'Person ist gestürzt und reagiert kaum.',
        teile = { { patient = 'stabil' } } },
    herz           = { label = 'Person bewusstlos, atmet nicht', rettung = true, text = 'Mann ist umgefallen, atmet nicht. Anrufer beginnt mit Herzdruckmassage.',
        teile = { { patient = 'kammerflimmern' } } },
}
