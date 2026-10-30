---------------------------------------------------------------------------
-- Klinik: Behandlungsplätze (per Befehl gesetzt), Blutgruppen und Konserven, Ultraschall (eFAST), Röntgen, Operation
---------------------------------------------------------------------------
Config.Klinik = {
    -- Plätze setzen/löschen: /klinikpunkt <typ> [Name], /klinikpunkte
    recht = 'group.admin',

    -- Wer darf was (Job → Mindestrang, im Dienst). /medtest hebt die Prüfung für Tests auf.
    rechte = {
        lagern = { ambulance = 0, krankenhaus = 0 },
        blutgruppe = { ambulance = 1, krankenhaus = 1 },
        transfusion = { krankenhaus = 1, ambulance = 3 },
        ultraschall = { krankenhaus = 1, ambulance = 3 },
        roentgen = { krankenhaus = 1, ambulance = 3 },
        op = { krankenhaus = 2 },
        gips = { krankenhaus = 2 },
    },

    -- Platz-Typen und was dort geht (Ultraschall geht zusätzlich überall mit dem tragbaren Gerät)
    typen = {
        op = { label = 'OP-Tisch', op = true, gips = true, ultraschall = true, transfusion = true },
        schockraum = { label = 'Schockraum', gips = true, ultraschall = true, transfusion = true },
        roentgen = { label = 'Röntgen', roentgen = true },
        bett = { label = 'Krankenbett', transfusion = true },
    },
    reichweite = 3.0,             -- Meter vom Platz, in denen ein Patient hingelegt werden kann
    liegen = { dict = 'anim@gangops@morgue@table@', clip = 'body_search' },
    -- Infusionsständer neben OP-Tisch/Schockraum/Bett (erstes vorhandene Modell; fehlt alles, gibt es keinen)
    staender = { modelle = { 'v_med_cor_ivstand', 'prop_iv_stand_01', 'v_med_drip' }, offset = vec3(0.9, 0.6, -1.0) },

    items = {
        konserve = 'blutkonserve', test = 'bedsidetest', narkose = 'narkosemittel', ultraschall = 'ultraschallgeraet',
        nahtset = 'nahtset', verband = 'verband', gips = 'gips',
    },

    -- Blut: 1 Konserve ≈ 500 ml. Das Spiel rechnet in Prozent Blutvolumen (100 % = 5000 ml)
    volumenMl = 5000,
    konserve = { prozent = 12, sekunden = 60 },           -- Wirkung einer Konserve über die Laufzeit
    reaktion = { schaden = 30, kammerflimmern = 0.35 },   -- falsche Blutgruppe: Transfusionsreaktion

    ultraschall = { punkte = { 'ruq', 'luq', 'becken', 'herz', 'lunge_r', 'lunge_l' }, sekJePunkt = 3 },

    op = {
        minSek = 40,               -- kürzeste glaubwürdige OP-Dauer (Server-Prüfung)
        blutungMl = 14,            -- Blutverlust je Sekunde, solange es im Wundgebiet blutet
        narkoseMaxSek = 420,       -- wacher Patient schläft höchstens so lange
    },
    gips = { minSek = 20 },
}
