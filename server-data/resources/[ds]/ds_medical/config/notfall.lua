---------------------------------------------------------------------------
-- Notfallversorgung: Kreislauf, Erste Hilfe, Defibrillator, Ausrüstung
-- Medizinisch nach den Grundzügen der Reanimationsleitlinien (ERC): Schock nur bei Kammerflimmern,
-- bei Asystolie/PEA Herzdruckmassage + Adrenalin und Ursachen behandeln (z. B. Blutung, Volumen).
---------------------------------------------------------------------------
Config.Notfall = {
    -- Rechte: 'alle' = Erste Hilfe für jeden; 'dienst' = Rettungsdienst/Krankenhaus im Dienst
    rechte = {
        puls = 'alle', atmung = 'alle', blutung = 'alle', hdm = 'alle', aufhelfen = 'alle',
        ansicht = 'dienst', defi = 'dienst', adrenalin = 'dienst', infusion = 'dienst', leichensack = 'dienst', behandeln = 'dienst',
    },
    reichweite = 2.2,           -- Meter zum Patienten
    taste = 'E',                -- Menü am Patienten öffnen

    -- Items (verband/infusion kommen aus ds_koerper, die übrigen sind neu)
    items = { verband = 'verband', defi = 'defibrillator', adrenalin = 'adrenalin', infusion = 'infusion', leichensack = 'leichensack' },

    kreislauf = {
        takt = 5,                   -- Sekunden je Verlaufsschritt
        blutPea = 15,               -- Blutvolumen (%) darunter: Herz-Kreislauf-Stillstand (PEA, Volumenmangel)
        blutSchock = 40,            -- darunter: Schock (schneller, schwacher Puls, flache Atmung)
        blutRadialis = 45,          -- darunter: Puls am Handgelenk nicht mehr tastbar
        aufwachenBlut = 50,         -- Patient wird erst ab so viel Blutvolumen wieder ansprechbar
        aufwachenSek = 30,          -- … und so lange stabil (kein Stillstand, keine Blutung)
        kammerflimmernMin = 4,      -- Minuten Kammerflimmern ohne Herzdruckmassage → Asystolie
        peaMin = 3,                 -- Minuten PEA ohne Herzdruckmassage → Asystolie
        hdmWirkt = 25,              -- Sekunden: so lange gilt eine gute Herzdruckmassage als „laufend“
        hdmGut = 0.6,               -- Mindestqualität (0–1) einer Herzdruckmassage
        adrenalinMin = 4,           -- Minuten Wirkung, Gabe frühestens alle 3 Minuten sinnvoll
        adrenalinAbstand = 180,
        rueckfallSek = 45,          -- nach ROSC: blutet es weiter und ist das Blut knapp → erneuter Stillstand
        todNachMin = 10,            -- Stillstand so lange, jetzt Asystolie: Tod feststellbar (Leichensack)
        behandlungSek = 60,         -- solange jemand in dieser Zeit behandelt hat, wartet der Krankenhaus-Respawn
        -- Chancen (0–1)
        schock = 0.45, schockHdm = 0.15, schockAdrenalin = 0.10, schockJeMinute = 0.04,
        peaRosc = 0.35,             -- je Massagezyklus, wenn Ursache behoben (Blut ≥ blutSchock, keine Blutung) und Adrenalin wirkt
        asysZuKf = 0.15,            -- Asystolie → Kammerflimmern je Zyklus mit Adrenalin
        asysRosc = 0.05,
        ohneAdrenalin = 0.05,       -- ROSC-Chance je Zyklus ohne Adrenalin (PEA, Ursache behoben)
    },

    -- Startzustand beim Bewusstloswerden (Chancen für Kammerflimmern je nach Verletzung)
    start = { kfKopfschuss = 0.4, kfBrustschuss = 0.25, kfStrom = 0.6 },

    defi = {
        energie = { 120, 150, 200 }, -- Joule (biphasisch), Drehknopf
        laden = 4000,                -- ms Leertaste halten
        analyse = 5000,              -- ms Rhythmusanalyse
    },

    -- Puls messen: Druck 0–100, ideal je Ort; außerhalb ± spürt man nichts
    puls = { zaehlSek = 15, druck = { carotis = { ideal = 45, toleranz = 18 }, radialis = { ideal = 35, toleranz = 15 } } },
    atmung = { sek = 10 },
    blutung = { durchgaenge = 4, fehlerErlaubt = 2 },
    hdm = { zyklus = 30, zielMs = { 500, 600 }, block = 5 }, -- 30 Kompressionen, 100–120 je Minute; nach 5 Zyklen (≈ 2 Min.) Rhythmus prüfen (ERC)

    -- Ausrüstung
    rucksack = { item = 'notfallrucksack', model = 'xm_prop_x17_bag_med_01a', ersatz = 'prop_cs_heist_bag_01', reichweite = 4.0 },
    rollstuhl = { item = 'rollstuhl', model = 'prop_wheelchair_01', sitz = vec3(0.0, 0.05, 0.42), schieben = vec3(0.0, 0.85, -0.45),
        sitzAnim = { dict = 'anim@heists@fleeca_bank@ig_7_jetski_owner', clip = 'owner_idle' } },
    leichensack = { model = 'xm_prop_body_bag', ersatz = 'prop_ld_binbag_01' },

    puppeVerlust = { schnitt = 0.6, schuss = 1.8 }, -- Blutverlust der Übungspuppe (% je Minute und Stufe), wie ds_koerper

    -- Übungspuppe / Testpatient (Team): /notfallpuppe <szenario>
    puppe = { model = 'a_m_y_business_01', recht = 'group.admin' },
    szenarien = {
        stabil = { label = 'Stabil bewusstlos (Sturz)', rhythmus = 'sinus', blut = 90, verletzungen = { { 'kopf', 'prellung', 2 } } },
        blutung = { label = 'Schussverletzung mit starker Blutung', rhythmus = 'tachy', blut = 38, verletzungen = { { 'brust', 'schuss', 3 }, { 'arm_r', 'schuss', 1 } } },
        kammerflimmern = { label = 'Kammerflimmern', rhythmus = 'vf', blut = 85, verletzungen = {} },
        pea = { label = 'Stillstand durch Blutverlust (PEA)', rhythmus = 'pea', blut = 12, verletzungen = { { 'bein_l', 'schuss', 3 } } },
        asystolie = { label = 'Asystolie', rhythmus = 'asystolie', blut = 80, verletzungen = {} },
    },
}
