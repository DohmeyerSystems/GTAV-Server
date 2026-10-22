Config = {}

Config.Taste = 'F3'          -- Körper-Ansicht öffnen
Config.Befehl = 'koerper'

---------------------------------------------------------------------------
-- Kleidung als Items
---------------------------------------------------------------------------
-- Komponenten (GTA-IDs) und Accessoires (Props), die man einzeln aus-/anziehen kann.
-- nackt = Wert, wenn nichts getragen wird (je Modell). Bitte ingame prüfen.
Config.Kleidung = {
    { key = 'hut', label = 'Kopfbedeckung', gruppe = 'Kopf', prop = 0 },
    { key = 'brille', label = 'Brille', gruppe = 'Kopf', prop = 1 },
    { key = 'maske', label = 'Maske', gruppe = 'Kopf', comp = 1, nackt = { m = 0, f = 0 } },
    { key = 'ohrringe', label = 'Ohrringe', gruppe = 'Kopf', prop = 2 },
    { key = 'kette', label = 'Kette/Schal', gruppe = 'Oberkörper', comp = 7, nackt = { m = 0, f = 0 } },
    { key = 'jacke', label = 'Oberteil/Jacke', gruppe = 'Oberkörper', comp = 11, nackt = { m = 15, f = 15 }, arme = true },
    { key = 'shirt', label = 'Unterhemd/Shirt', gruppe = 'Oberkörper', comp = 8, nackt = { m = 15, f = 14 } },
    { key = 'weste', label = 'Weste', gruppe = 'Oberkörper', comp = 9, nackt = { m = 0, f = 0 } },
    { key = 'tasche', label = 'Tasche/Rucksack', gruppe = 'Oberkörper', comp = 5, nackt = { m = 0, f = 0 } },
    { key = 'uhr', label = 'Uhr', gruppe = 'Arme', prop = 6 },
    { key = 'armband', label = 'Armband', gruppe = 'Arme', prop = 7 },
    { key = 'hose', label = 'Hose/Rock', gruppe = 'Beine', comp = 4, nackt = { m = 61, f = 15 } },
    { key = 'schuhe', label = 'Schuhe', gruppe = 'Füße', comp = 6, nackt = { m = 34, f = 35 } },
}
Config.ArmeNackt = { m = 15, f = 15 } -- Arme ohne Oberteil
Config.KleidungItem = 'kleidungsstueck'

---------------------------------------------------------------------------
-- Körperzonen und Verletzungen
---------------------------------------------------------------------------
Config.Zonen = {
    { key = 'kopf', label = 'Kopf' },
    { key = 'brust', label = 'Brust' },
    { key = 'bauch', label = 'Bauch' },
    { key = 'arm_l', label = 'Linker Arm' },
    { key = 'arm_r', label = 'Rechter Arm' },
    { key = 'bein_l', label = 'Linkes Bein' },
    { key = 'bein_r', label = 'Rechtes Bein' },
}

-- Knochen (Ped-Bones) → Zone
Config.Knochen = {
    [31086] = 'kopf', [39317] = 'kopf', [12844] = 'kopf', [65068] = 'kopf',
    [24816] = 'brust', [24817] = 'brust', [24818] = 'brust', [10706] = 'brust', [64729] = 'brust',
    [11816] = 'bauch', [23553] = 'bauch', [57597] = 'bauch', [0] = 'bauch',
    [45509] = 'arm_l', [61163] = 'arm_l', [18905] = 'arm_l', [26610] = 'arm_l', [4089] = 'arm_l', [4090] = 'arm_l',
    [40269] = 'arm_r', [28252] = 'arm_r', [57005] = 'arm_r', [58866] = 'arm_r', [64016] = 'arm_r', [64017] = 'arm_r',
    [58271] = 'bein_l', [63931] = 'bein_l', [14201] = 'bein_l', [2108] = 'bein_l', [65245] = 'bein_l',
    [51826] = 'bein_r', [36864] = 'bein_r', [52301] = 'bein_r', [20781] = 'bein_r', [35502] = 'bein_r',
}

-- Arten: Schmerz je Stufe, blutet?, heilt von selbst nach Minuten je Stufe (nil = nur mit Behandlung)
Config.Arten = {
    prellung = { label = 'Prellung', schmerz = 10, blutung = false, heilt = 20 },
    schnitt = { label = 'Schnittwunde', schmerz = 15, blutung = true, heilt = 30 },
    schuss = { label = 'Schusswunde', schmerz = 30, blutung = true, heilt = nil },
    bruch = { label = 'Knochenbruch', schmerz = 35, blutung = false, heilt = nil },
    verbrennung = { label = 'Verbrennung', schmerz = 20, blutung = false, heilt = 25 },
}
-- Nach Versorgung (Gips, OP, Naht …) heilt die Verletzung in so vielen Minuten je Stufe
Config.HeiltVersorgt = { prellung = 10, schnitt = 10, schuss = 30, bruch = 45, verbrennung = 15 }

Config.Blut = {
    verlust = { schnitt = 0.6, schuss = 1.8 }, -- Prozentpunkte pro Minute je Stufe (unversorgt)
    regeneration = 0.5,                        -- pro Minute ohne Blutung
    schwindel = 60,                            -- darunter: Schwindel
    kritisch = 40,                             -- darunter: Gesundheit sinkt
    ohnmacht = 25,                             -- darunter: bewusstlos
}

-- Ab wie viel Schaden (GTA-Gesundheitspunkte) welche Stufe
Config.Stufen = { 10, 30, 60 }

---------------------------------------------------------------------------
-- Behandlungen
---------------------------------------------------------------------------
-- wer: 'selbst' = jeder an sich selbst; sonst Jobs mit Mindestrang { job = rang }
-- arten/maxStufe: wofür; wirkung: 'versorgt' | 'blutstopp' | 'heilen' | 'gips' | 'schiene' | 'schmerz' | 'blut' | 'medikit'
-- ort = 'krankenhaus': nur im Krankenhaus möglich
local PFLEGE = { krankenhaus = 1, ambulance = 1 }
local ARZT = { krankenhaus = 2, ambulance = 3 }
Config.Behandlungen = {
    { key = 'pflaster', label = 'Pflaster', item = 'pflaster', wer = 'selbst', arten = { schnitt = 1 }, wirkung = 'versorgt', dauer = 3000 },
    { key = 'verband', label = 'Verband anlegen (Blutung stoppen)', item = 'verband', wer = 'selbst', arten = { schnitt = 3, schuss = 3 }, wirkung = 'blutstopp', dauer = 5000 },
    { key = 'kuehlpack', label = 'Kühlen', item = 'kuehlpack', wer = 'selbst', arten = { prellung = 3 }, wirkung = 'versorgt', dauer = 4000 },
    { key = 'brandsalbe', label = 'Brandsalbe', item = 'brandsalbe', wer = 'selbst', arten = { verbrennung = 1 }, wirkung = 'versorgt', dauer = 4000 },
    { key = 'schmerzmittel', label = 'Schmerzmittel nehmen', item = 'schmerzmittel', wer = 'selbst', global = true, wirkung = 'schmerz', minuten = 10, dauer = 2500 },
    { key = 'medikit', label = 'Erste-Hilfe-Set (Medikit)', item = 'medikit', wer = 'selbst', arten = { prellung = 1, schnitt = 1 }, wirkung = 'medikit', heilt = 25, dauer = 8000 },

    { key = 'wundversorgung', label = 'Wunde reinigen und versorgen', item = 'verband', wer = PFLEGE, arten = { schnitt = 3, verbrennung = 2 }, wirkung = 'versorgt', dauer = 8000 },
    { key = 'druckverband', label = 'Druckverband (Blutung stoppen)', item = 'verband', wer = PFLEGE, arten = { schuss = 3, schnitt = 3 }, wirkung = 'blutstopp', dauer = 6000 },
    { key = 'schiene', label = 'Schienen (provisorisch)', item = 'schiene', wer = PFLEGE, arten = { bruch = 3 }, wirkung = 'schiene', dauer = 8000 },
    { key = 'infusion', label = 'Infusion (Blutvolumen)', item = 'infusion', wer = PFLEGE, global = true, wirkung = 'blut', menge = 40, dauer = 12000 },
    { key = 'schmerz_iv', label = 'Starke Schmerzmittel (i. v.)', item = 'schmerzmittel', wer = PFLEGE, global = true, wirkung = 'schmerz', minuten = 25, dauer = 4000 },

    { key = 'naht', label = 'Wunde nähen', item = 'nahtset', wer = ARZT, arten = { schnitt = 3 }, wirkung = 'heilen', dauer = 12000 },
    { key = 'op', label = 'Operation (Projektil entfernen)', item = 'nahtset', wer = { krankenhaus = 2 }, ort = 'krankenhaus', arten = { schuss = 3 }, wirkung = 'versorgt', dauer = 25000 },
    { key = 'gips', label = 'Röntgen und Gips', item = 'gips', wer = { krankenhaus = 2 }, ort = 'krankenhaus', arten = { bruch = 3 }, wirkung = 'gips', dauer = 20000 },
    { key = 'verbrennung', label = 'Verbrennung behandeln', item = 'brandsalbe', wer = ARZT, arten = { verbrennung = 3 }, wirkung = 'versorgt', dauer = 10000 },
}

-- Krankenhäuser (Behandlungen mit ort = 'krankenhaus', Notaufnahme)
Config.Krankenhaeuser = {
    { label = 'Pillbox Hill Medical Center', coords = vec3(307.2, -595.3, 43.28), radius = 45.0, empfang = vec4(311.8, -593.4, 43.28, 340.0) },
    { label = 'Sandy Shores Medical Center', coords = vec3(1835.3, 3674.4, 34.28), radius = 30.0 },
    { label = 'Paleto Bay Medical Center', coords = vec3(-254.9, 6331.5, 32.43), radius = 30.0 },
}

-- Notaufnahme (NPC), wenn kein Krankenhaus-Personal und kein Rettungsdienst im Dienst ist
Config.Notaufnahme = { grundpreis = 150, proVerletzung = 200, dauer = 45000 }
