Config = {}

-- Einsatzfahrzeuge (Fahrzeugklasse). Scanner und Kontrolle nur hier, nur Polizei im Dienst, Fahrer oder Beifahrer.
Config.Fahrzeugklassen = { [18] = true }

-- Tasten (änderbar in den FiveM-Tastenbelegungen). Zusätzlich im Radialmenü (Z) unter „Streife“.
Config.Tasten = {
    scanner = 'NUMPAD5',     -- Kennzeichen-Scanner an/aus
    abfrage = 'NUMPAD8',     -- Kennzeichen (letzter Treffer, sonst vorn) im MDT abfragen
    kontrolle = 'NUMPAD9',   -- Verkehrskontrolle starten/beenden
}

-- Kennzeichen-Scanner (ALPR): je eine Kamera vorn und hinten
Config.Scanner = {
    reichweite = 35.0,       -- Meter
    kegel = 0.94,            -- Öffnungswinkel als Kosinus (0.94 ≈ ±20°)
    intervall = 300,         -- ms zwischen zwei Messungen
    merken = 90,             -- Sekunden: dasselbe Kennzeichen wird so lange nicht erneut abgefragt
    maxProSekunde = 6,       -- Abfragen je Beamter und Sekunde (Server-Schutz)
    -- Diebstahl wird erst nach einer Weile gemeldet: Carjacking ruft das Opfer schnell an, ein geparktes Auto fällt später auf
    gestohlenNach = { carjacking = 60, kurzgeschlossen = 600 },
    ton = 0.4,               -- Lautstärke des Treffer-Tons (0 = aus)
}

-- Verkehrskontrolle
Config.Kontrolle = {
    abstand = 30.0,          -- Fahrzeug vor dir bis zu dieser Entfernung (sonst das nächste im Umkreis von 12 m)
    ergebnisse = { 'Ohne Beanstandung', 'Mündliche Verwarnung', 'Bußgeld', 'Festnahme', 'Fahrzeug sichergestellt', 'Abgebrochen' },
}

---------------------------------------------------------------------------
-- Einsatzausrüstung im Kofferraum (nur Dienstfahrzeuge aus dem Fuhrpark, ds_dutyVehicle)
-- Am Heck per Target-Auge „Einsatzausrüstung“. Objekte nimmt man in die Hand und stellt sie mit [E] ab.
-- Auffüllen nur an der Wache (Fuhrpark, Umkreis Config.Ausruestung.wacheRadius).
---------------------------------------------------------------------------
Config.Ausruestung = {
    wacheRadius = 40.0,
    maxObjekte = 16,        -- aufgestellte Objekte je Beamter
    lebensdauer = 60,       -- Minuten, danach räumt der Server liegengebliebene Objekte weg
    einsammeln = 2.5,       -- Meter
    objekte = {
        -- key = Vorrat im Fahrzeug, modell, tragen = Haltung, fest = eingefroren (Kegel bleiben umstoßbar)
        kegel      = { label = 'Leitkegel',      anzahl = 6, modell = 'prop_roadcone02a',   tragen = 'hand',  fest = false, icon = 'traffic-cone' },
        absperrung = { label = 'Absperrgitter',  anzahl = 2, modell = 'prop_barrier_work05', tragen = 'kiste', fest = true,  icon = 'road-barrier' },
        fackel     = { label = 'Straßenfackel',  anzahl = 6, modell = 'prop_flare_01',      tragen = 'hand',  fest = true,  icon = 'fire', brennt = 15 },
        nagelband  = { label = 'Nagelband',      anzahl = 1, modell = 'p_ld_stinger_s',     tragen = 'kiste', fest = true,  icon = 'grip-lines' },
    },
    -- Verbrauchsmaterial: kommt als Item ins Inventar
    items = {
        { item = 'verband', label = 'Verband', anzahl = 4 },
        { item = 'pflaster', label = 'Pflaster', anzahl = 6 },
        { item = 'ammo-9', label = 'Munition 9 mm', anzahl = 48, je = 12 },
    },
}

-- Waffenhalterung (Gun Rack) zwischen den Vordersitzen: nur im Dienst, Fahrer/Beifahrer, Rang nach Waffe.
-- Die Waffe trägt die Fahrzeugkennung und kann nur in dieses Fahrzeug zurück; der Fuhrpark nimmt das Fahrzeug
-- erst zurück, wenn die Halterung wieder voll ist.
Config.Halterung = {
    dauer = 2500,           -- ms zum Entriegeln
    waffen = {
        { waffe = 'WEAPON_PUMPSHOTGUN',  label = 'Schrotflinte', rang = 0, munition = { item = 'ammo-shotgun', anzahl = 8 } },
        { waffe = 'WEAPON_CARBINERIFLE', label = 'Karabiner',    rang = 2, munition = { item = 'ammo-rifle', anzahl = 30 } },
    },
}
