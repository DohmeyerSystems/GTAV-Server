Config = {}

Config.MaklerJob = 'realestate'
Config.MaxObjekte = 3                 -- Kauf + Miete zusammen je Charakter
Config.BucketBasis = 20000            -- Routing-Bucket = BucketBasis + Objekt-ID (eigene Instanz je Objekt)
Config.AdminAce = 'ds.admin.admin'    -- darf ebenfalls Objekte anlegen/bearbeiten

-- Objekttypen (Label, Blip, Nebenkosten pro Woche, Standard-Stellplätze der Garage – je Objekt änderbar)
Config.Typen = {
    wohnung = { label = 'Wohnung', blip = 40, nebenkosten = 60, stellplaetze = 1 },
    penthouse = { label = 'Penthouse', blip = 475, nebenkosten = 220, stellplaetze = 2 },
    haus = { label = 'Haus', blip = 40, nebenkosten = 140, stellplaetze = 2 },
    villa = { label = 'Villa', blip = 492, nebenkosten = 400, stellplaetze = 6 },
    garage = { label = 'Garage', blip = 357, nebenkosten = 25, stellplaetze = 2 },
    gewerbe = { label = 'Gewerbefläche', blip = 473, nebenkosten = 180, stellplaetze = 2 },
}

---------------------------------------------------------------------------
-- Innenräume (GTA-Online-Interiors aus bob74_ipl). `mitte` = Mittelpunkt des Interiors,
-- `radius` = Einrichtungsbereich. Eingang/Ausgang innen lassen sich ingame genauer setzen:
-- im Objekt an der Innentür /immo_ausgang (Admin) – gilt dann für alle Objekte mit dieser Vorlage.
-- dlc = nur verfügbar, wenn der Spiel-Build diesen DLC enthält (Villen: „A Safehouse in the Hills“ –
-- dafür sv_enforceGameBuild in der server.cfg auf den passenden Build anheben).
---------------------------------------------------------------------------
Config.Vorlagen = {
    studio = { label = 'Einzimmer-Apartment', typ = 'wohnung', mitte = vec3(261.4586, -998.8196, -99.0086), radius = 12.0 },
    wohnung_mittel = { label = 'Mittelklasse-Wohnung', typ = 'wohnung', mitte = vec3(347.2686, -999.2955, -99.1962), radius = 14.0 },
    integrity_30 = { label = 'Luxuswohnung 4 Integrity Way (Apt 30)', typ = 'wohnung', mitte = vec3(-35.31277, -580.4199, 88.71221), radius = 18.0 },
    delperro_7 = { label = 'Luxuswohnung Del Perro Heights (Apt 7)', typ = 'wohnung', mitte = vec3(-1477.14, -538.7499, 55.5264), radius = 18.0 },
    delperro_hl = { label = 'Designerwohnung Del Perro Heights', typ = 'wohnung', mitte = vec3(-1462.281, -539.6276, 72.44434), radius = 18.0 },
    richards = { label = 'Designerwohnung Richards Majestic', typ = 'wohnung', mitte = vec3(-914.9026, -374.8731, 112.6748), radius = 18.0 },
    tinsel = { label = 'Designerwohnung Tinsel Towers', typ = 'wohnung', mitte = vec3(-609.5669, 51.28212, 96.60023), radius = 18.0 },
    eclipse = { label = 'Designerwohnung Eclipse Towers', typ = 'wohnung', mitte = vec3(-778.5061, 331.316, 210.3972), radius = 18.0 },
    integrity_28 = { label = 'Designerwohnung 4 Integrity Way (Apt 28)', typ = 'wohnung', mitte = vec3(-22.61353, -590.1432, 78.43091), radius = 18.0 },
    penthouse_1 = { label = 'Penthouse Eclipse Towers (Suite 1)', typ = 'penthouse', mitte = vec3(-787.7805, 334.9232, 215.8384), radius = 22.0, stile = 'GetExecApartment1Object' },
    penthouse_2 = { label = 'Penthouse Eclipse Towers (Suite 2)', typ = 'penthouse', mitte = vec3(-773.2258, 322.8252, 194.8862), radius = 22.0, stile = 'GetExecApartment2Object' },
    penthouse_3 = { label = 'Penthouse Eclipse Towers (Suite 3)', typ = 'penthouse', mitte = vec3(-787.7805, 334.9232, 186.1134), radius = 22.0, stile = 'GetExecApartment3Object' },
    haus_wildoats = { label = 'Haus 3655 Wild Oats Drive', typ = 'haus', mitte = vec3(-169.286, 486.4938, 137.4436), radius = 22.0 },
    haus_conker_44 = { label = 'Haus 2044 North Conker Avenue', typ = 'haus', mitte = vec3(340.9412, 437.1798, 149.3925), radius = 22.0 },
    haus_conker_45 = { label = 'Haus 2045 North Conker Avenue', typ = 'haus', mitte = vec3(373.023, 416.105, 145.7006), radius = 22.0 },
    haus_hillcrest_62 = { label = 'Haus 2862 Hillcrest Avenue', typ = 'haus', mitte = vec3(-676.127, 588.612, 145.1698), radius = 22.0 },
    haus_hillcrest_68 = { label = 'Haus 2868 Hillcrest Avenue', typ = 'haus', mitte = vec3(-763.107, 615.906, 144.1401), radius = 22.0 },
    haus_hillcrest_74 = { label = 'Haus 2874 Hillcrest Avenue', typ = 'haus', mitte = vec3(-857.798, 682.563, 152.6529), radius = 22.0 },
    haus_whispymound = { label = 'Haus 2677 Whispymound Drive', typ = 'haus', mitte = vec3(120.5, 549.952, 184.097), radius = 22.0 },
    haus_madwayne = { label = 'Haus 2133 Mad Wayne Thunder', typ = 'haus', mitte = vec3(-1288.0, 440.748, 97.69459), radius = 22.0 },
    villa_vinewood = { label = 'Villa The Vinewood Residence', typ = 'villa', mitte = vec3(543.852, 712.754, 201.0), radius = 45.0, dlc = 'mp2025_02' },
    villa_richman = { label = 'Villa Richman', typ = 'villa', mitte = vec3(-1630.434, 470.852, 128.0), radius = 45.0, dlc = 'mp2025_02' },
    villa_tongva = { label = 'Villa The Tongva Estate', typ = 'villa', mitte = vec3(-2601.712, 1874.826, 166.0), radius = 45.0, dlc = 'mp2025_02' },

    -- Shells (K4MB1 Starter Pack in [custom]). Ohne `moebliert` = leer (komplett selbst einrichten), mit `moebliert` = fertig eingerichtet.
    -- Fehlende Modelle blendet das Makler-Menü aus. Ein-/Ausgang je Shell einmal mit /immo_ausgang setzen.
    -- Erzeugt unter der Erde bei Sandy Shores, jede an eigener Stelle (100 m Abstand).
    k4_container = { label = 'Container-Wohnung', typ = 'wohnung', shell = 'k4_container_shell', mitte = vec3(1800.0, 3300.0, -90.0), radius = 15.0 },
    k4_trailer = { label = 'Wohnwagen', typ = 'wohnung', shell = 'k4_trailer1_shell', mitte = vec3(1900.0, 3300.0, -90.0), radius = 15.0 },
    k4_v16low = { label = 'Einzimmerwohnung', typ = 'wohnung', shell = 'k4_v16low1_shell', mitte = vec3(2000.0, 3300.0, -90.0), radius = 20.0 },
    k4_v16mid = { label = 'Zweizimmerwohnung', typ = 'wohnung', shell = 'k4_v16mid1_shell', mitte = vec3(2100.0, 3300.0, -90.0), radius = 22.0 },
    k4_medium = { label = 'Mittlere Wohnung', typ = 'wohnung', shell = 'k4_shell_medium1', mitte = vec3(2200.0, 3300.0, -90.0), radius = 25.0 },
    k4_motel = { label = 'Motelzimmer', typ = 'wohnung', shell = 'k4_motel2_furn', mitte = vec3(2300.0, 3300.0, -90.0), radius = 15.0, moebliert = true },
    k4_hotel = { label = 'Hotelzimmer', typ = 'wohnung', shell = 'k4_hotel4_furn', mitte = vec3(2400.0, 3300.0, -90.0), radius = 18.0, moebliert = true },
    k4_trevor = { label = 'Kleines Haus', typ = 'haus', shell = 'k4_trevor1_shell', mitte = vec3(2500.0, 3300.0, -90.0), radius = 25.0 },
    k4_lester = { label = 'Altbauhaus', typ = 'haus', shell = 'k4_lester1_shell', mitte = vec3(2600.0, 3300.0, -90.0), radius = 25.0 },
    k4_house3 = { label = 'Einfamilienhaus', typ = 'haus', shell = 'k4_house3_shell', mitte = vec3(2700.0, 3300.0, -90.0), radius = 30.0 },
    k4_house4 = { label = 'Einfamilienhaus', typ = 'haus', shell = 'k4_house4_furn', mitte = vec3(1800.0, 3450.0, -90.0), radius = 30.0, moebliert = true },
    k4_modern9 = { label = 'Modernes Haus', typ = 'haus', shell = 'k4_modern9_shell', mitte = vec3(1900.0, 3450.0, -90.0), radius = 35.0 },
    k4_ranch = { label = 'Ranchhaus', typ = 'haus', shell = 'k4_ranch1_shell', mitte = vec3(2000.0, 3450.0, -90.0), radius = 35.0 },
    k4_house11 = { label = 'Großes Haus', typ = 'haus', shell = 'k4_house11_shell', mitte = vec3(2100.0, 3450.0, -90.0), radius = 40.0 },
    k4_michael = { label = 'Villa', typ = 'villa', shell = 'k4_michael_shell', mitte = vec3(2200.0, 3450.0, -90.0), radius = 45.0 },
    k4_office = { label = 'Büro', typ = 'gewerbe', shell = 'k4_office6_shell', mitte = vec3(2300.0, 3450.0, -90.0), radius = 25.0 },
    k4_store = { label = 'Ladenlokal', typ = 'gewerbe', shell = 'k4_store1_shell', mitte = vec3(2400.0, 3450.0, -90.0), radius = 25.0 },
    k4_warehouse1 = { label = 'Lagerhalle', typ = 'gewerbe', shell = 'k4_warehouse1_shell', mitte = vec3(2500.0, 3450.0, -90.0), radius = 40.0 },
    k4_warehouse4 = { label = 'Große Lagerhalle', typ = 'gewerbe', shell = 'k4_warehouse4_shell', mitte = vec3(2600.0, 3450.0, -90.0), radius = 50.0 },
    -- Fury-Shells (fury_shell01–05): _u = leer, _f = möbliert. Bezeichnungen bei Bedarf anpassen.
    fury1_u = { label = 'Fury-Wohnung 1', typ = 'wohnung', shell = 'fury_shell01_u', mitte = vec3(1800.0, 3600.0, -90.0), radius = 30.0 },
    fury1_f = { label = 'Fury-Wohnung 1', typ = 'wohnung', shell = 'fury_shell01_f', mitte = vec3(1900.0, 3600.0, -90.0), radius = 30.0, moebliert = true },
    fury2_u = { label = 'Fury-Wohnung 2', typ = 'wohnung', shell = 'fury_shell02_u', mitte = vec3(2000.0, 3600.0, -90.0), radius = 30.0 },
    fury2_f = { label = 'Fury-Wohnung 2', typ = 'wohnung', shell = 'fury_shell02_f', mitte = vec3(2100.0, 3600.0, -90.0), radius = 30.0, moebliert = true },
    fury3_u = { label = 'Fury-Wohnung 3', typ = 'wohnung', shell = 'fury_shell03_u', mitte = vec3(2200.0, 3600.0, -90.0), radius = 30.0 },
    fury3_f = { label = 'Fury-Wohnung 3', typ = 'wohnung', shell = 'fury_shell03_f', mitte = vec3(2300.0, 3600.0, -90.0), radius = 30.0, moebliert = true },
    fury4_u = { label = 'Fury-Wohnung 4', typ = 'wohnung', shell = 'fury_shell04_u', mitte = vec3(2400.0, 3600.0, -90.0), radius = 30.0 },
    fury4_f = { label = 'Fury-Wohnung 4', typ = 'wohnung', shell = 'fury_shell04_f', mitte = vec3(2500.0, 3600.0, -90.0), radius = 30.0, moebliert = true },
    fury5_u = { label = 'Fury-Wohnung 5', typ = 'wohnung', shell = 'fury_shell05_u', mitte = vec3(2600.0, 3600.0, -90.0), radius = 30.0 },
    fury5_f = { label = 'Fury-Wohnung 5', typ = 'wohnung', shell = 'fury_shell05_f', mitte = vec3(2700.0, 3600.0, -90.0), radius = 30.0, moebliert = true },
    -- Quasar-Shells ([mlo]/[shells]: SubhamPRO, NavyPanda, Maruii; Modelle nur auf dem Server). Bezeichnungen und Typ nach dem
    -- ersten Ansehen anpassen. `ausstattung` = Bad/Küche aus den Quasar-Werten (Position der Person relativ zum Shell-Ursprung,
    -- Blickrichtung wie bei /ausstattung); gilt, solange für die Vorlage nichts mit /ausstattung gesetzt wurde.
    sp_m1 = { label = 'Moderne Wohnung (SP M1)', typ = 'wohnung', shell = 'm_sh_01_subhampro_tebex_io', mitte = vec3(1800.0, 3750.0, -90.0), radius = 30.0 },
    sp_m2 = { label = 'Moderne Wohnung (SP M2)', typ = 'wohnung', shell = 'm_sh_02_subhampro_tebex_io', mitte = vec3(1900.0, 3750.0, -90.0), radius = 30.0 },
    sp_m3 = { label = 'Moderne Wohnung (SP M3)', typ = 'wohnung', shell = 'm_sh_03_subhampro_tebex_io', mitte = vec3(2000.0, 3750.0, -90.0), radius = 30.0 },
    sp_m4 = { label = 'Moderne Wohnung (SP M4)', typ = 'wohnung', shell = 'm_sh_04_subhampro_tebex_io', mitte = vec3(2100.0, 3750.0, -90.0), radius = 30.0, ausstattung = { { 'dusche', vec4(-1.54, 12.319, 1.335, 86.576) }, { 'waschbecken', vec4(2.616, 11.784, 1.293, 91.496) }, { 'toilette', vec4(0.437, 10.76, 1.293, 93.584) } } },
    sp_m5 = { label = 'Moderne Wohnung (SP M5)', typ = 'wohnung', shell = 'm_sh_05_subhampro_tebex_io', mitte = vec3(2200.0, 3750.0, -90.0), radius = 30.0, ausstattung = { { 'dusche', vec4(11.6, 0.673, 1.042, 357.955) }, { 'waschbecken', vec4(8.135, 5.857, 1.055, 92.021) }, { 'toilette', vec4(11.026, 5.858, 1.042, 269.05) } } },
    sp_m6 = { label = 'Moderne Wohnung (SP M6)', typ = 'wohnung', shell = 'm_sh_06_subhampro_tebex_io', mitte = vec3(2300.0, 3750.0, -90.0), radius = 30.0 },
    sp_m7 = { label = 'Moderne Wohnung (SP M7)', typ = 'wohnung', shell = 'm_sh_07_subhampro_tebex_io', mitte = vec3(2400.0, 3750.0, -90.0), radius = 30.0, ausstattung = { { 'dusche', vec4(0.418, 10.911, 1.243, 2.406) }, { 'herd', vec4(7.377, -12.09, 1.182, 269.027) } } },
    sp_m8 = { label = 'Maisonette (SP M8)', typ = 'haus', shell = 'm_sh_08_subhampro_tebex_io', mitte = vec3(2500.0, 3750.0, -90.0), radius = 35.0, ausstattung = { { 'dusche', vec4(8.148, 6.933, 11.828, 2.107) }, { 'waschbecken', vec4(2.568, 10.106, 11.828, 89.418) }, { 'herd', vec4(-3.333, 2.839, 7.396, 275.998) }, { 'toilette', vec4(-0.173, 9.804, 11.828, 355.883) } } },
    sp_m9 = { label = 'Modernes Haus (SP M9)', typ = 'haus', shell = 'm_sh_09_subhampro_tebex_io', mitte = vec3(2600.0, 3750.0, -90.0), radius = 35.0, ausstattung = { { 'dusche', vec4(-10.636, 1.814, 1.837, 95.381) }, { 'waschbecken', vec4(-7.883, 5.023, 1.795, 89.38) }, { 'herd', vec4(-1.818, 16.028, 1.795, 359.86) }, { 'toilette', vec4(-8.01, 1.43, 1.795, 89.116) } } },
    sp_mv1 = { label = 'Villa (SP MV1)', typ = 'villa', shell = 'mv_sh_01_subhampro_tebex_io', mitte = vec3(2700.0, 3750.0, -90.0), radius = 40.0, ausstattung = { { 'dusche', vec4(-6.0, 15.639, 1.112, 260.764) }, { 'waschbecken', vec4(-5.688, 12.683, 1.04, 176.396) }, { 'herd', vec4(2.283, 2.628, 1.04, 20.58) }, { 'toilette', vec4(-5.8, 13.918, 0.872, 0.427) } } },
    sp_mv2 = { label = 'Villa (SP MV2)', typ = 'villa', shell = 'mv_sh_02_subhampro_tebex_io', mitte = vec3(1800.0, 3900.0, -90.0), radius = 40.0, ausstattung = { { 'dusche', vec4(-0.74, -5.059, 3.739, 264.085) }, { 'waschbecken', vec4(0.955, -2.797, 3.698, 356.482) }, { 'herd', vec4(-2.344, -3.053, 3.698, 358.448) }, { 'toilette', vec4(-0.352, -3.046, 3.698, 356.421) } } },
    np_1 = { label = 'Wohnung (NavyPanda 1)', typ = 'wohnung', shell = 'd3_shell_shellv1', mitte = vec3(1900.0, 3900.0, -90.0), radius = 30.0 },
    np_2 = { label = 'Wohnung (NavyPanda 2)', typ = 'wohnung', shell = 'd3_shell_shellv2', mitte = vec3(2000.0, 3900.0, -90.0), radius = 30.0 },
    np_3 = { label = 'Wohnung (NavyPanda 3)', typ = 'wohnung', shell = 'd3_shell_shellv3', mitte = vec3(2100.0, 3900.0, -90.0), radius = 30.0 },
    mr_1 = { label = 'Wohnung (Maruii 1)', typ = 'wohnung', shell = 'mv13_shell_demo1', mitte = vec3(2200.0, 3900.0, -90.0), radius = 30.0 },
    mr_2 = { label = 'Wohnung (Maruii 2)', typ = 'wohnung', shell = 'mv13_shell_demo2', mitte = vec3(2300.0, 3900.0, -90.0), radius = 30.0 },
    mr_3 = { label = 'Wohnung (Maruii 3)', typ = 'wohnung', shell = 'mv13_shell_demo3', mitte = vec3(2400.0, 3900.0, -90.0), radius = 30.0 },
}

-- Möblierte Innenräume (GTA-Interiors und Shells mit moebliert = true): Einrichtung gehört zur Wohnung. Dazukaufen nur Deko und Kleinkram:
Config.Moebliert = {
    kategorien = { deko = true, pflanze = true, bild = true, licht = true, technik = true, sicherheit = true, hinterzimmer = true },
    erlaubt = { tresor = true }, -- einzelne Möbel aus anderen Kategorien
}

-- Innenarchitekt: Stil der Penthäuser (bob74_ipl, wie GTA Online). Erste Gestaltung nach dem Kauf kostenlos.
Config.Stile = {
    { key = 'modern', label = 'Modern' }, { key = 'moody', label = 'Moody' }, { key = 'vibrant', label = 'Lebhaft' }, { key = 'sharp', label = 'Klar' },
    { key = 'monochrome', label = 'Monochrom' }, { key = 'seductive', label = 'Verführerisch' }, { key = 'regal', label = 'Königlich' }, { key = 'aqua', label = 'Aqua' },
}
Config.Innenarchitekt = { preis = 15000 } -- je Umgestaltung, ans Firmenkonto der Immobilienfirma

---------------------------------------------------------------------------
-- Kosten (wöchentlich, echte Tage)
---------------------------------------------------------------------------
Config.Kosten = {
    intervallTage = 7,
    grundsteuer = 0.0005,       -- 0,05 % vom Kaufpreis pro Woche (Eigentümer)
    grunderwerbsteuer = 0.05,   -- einmalig beim Kauf (Staatskasse)
    courtage = 0.03,            -- Makler-Courtage beim Kauf über einen Makler (Firmenkonto Immobilien)
    kautionWochen = 2,          -- Mietkaution in Wochenmieten (zurück bei Kündigung ohne Rückstand)
    staatskonto = 'staat',
    stadtRueckkauf = 0.7,       -- Rückkauf durch die Immobilienfirma: 70 % vom Listenpreis (zahlt das Firmenkonto)
    rueckstandKuendigung = 2,   -- Mieter: nach so vielen offenen Wochen Kündigung
    rueckstandPfaendung = 4,    -- Eigentümer: Zwangsversteigerung (Erlös 60 % minus Schulden)
}

---------------------------------------------------------------------------
-- Versorgung (Strom, Wasser, Internet): abgerechnet mit den wöchentlichen Kosten an den, der dort wohnt
-- (Mieter bei Vermietung, sonst Eigentümer). Nebenkosten der Typen oben = Grundgebühren (Müll, Hausmeister, Zähler).
---------------------------------------------------------------------------
Config.Versorgung = {
    preis = { strom = 0.40, wasser = 0.005 },     -- $ je kWh bzw. Liter
    internet = { preis = 35, label = 'Glasfaser 500 Mbit/s' }, -- $/Woche; nötig für Fernzugriff (Schloss, Licht)
    -- Grundlast je Tag (Kühlschrank, Standby, Heizungspumpe) in kWh
    grundlast = { wohnung = 3, penthouse = 8, haus = 6, villa = 15, garage = 0.5, gewerbe = 10 },
    anwesend = 1.2,      -- kWh je Stunde und Person im Objekt
    licht = { wohnung = 0.3, penthouse = 0.8, haus = 0.6, villa = 1.5, garage = 0.1, gewerbe = 1.0 }, -- kWh je Stunde bei eingeschaltetem Licht (auch wenn niemand da ist)
    -- Verbrauch je Benutzung (ds_alltag-Funktionen)
    funktion = {
        dusche = { wasser = 60, strom = 2.0 }, badewanne = { wasser = 150, strom = 4.0 }, toilette = { wasser = 6 },
        waschbecken = { wasser = 3 }, herd = { strom = 1.5, wasser = 2 }, grill = {},
    },
    sperreAb = 2,        -- offene Wochen des Bewohners, ab denen der Versorger Strom und Wasser sperrt
}

---------------------------------------------------------------------------
-- Vermietung durch Eigentümer an Spieler (Kaution liegt treuhänderisch bei der Hausverwaltung)
---------------------------------------------------------------------------
Config.Vermietung = {
    minMiete = 50, maxMiete = 50000,
    kautionWochen = { 0, 3 },     -- wählbar beim Angebot
    kuendigungsfristTage = 7,     -- Eigentümer kündigt mit Frist; bei Rückstand ab `fristlosAb` sofort
    fristlosAb = 2,               -- offene Mieten → Eigentümer darf fristlos kündigen
    raeumungAb = 4,               -- offene Mieten → Räumung automatisch (Kaution geht an den Eigentümer)
}

---------------------------------------------------------------------------
-- Finanzierung (Hypothek) über die Staatsbank: Darlehen aus der Staatskasse, Raten zieht ds_firmen (Kredite) ein
-- und zeigt ds_bank im Online-Banking. Bei Inkasso ab `versteigerungAb` Mahnstufen wird die Immobilie zwangsversteigert.
---------------------------------------------------------------------------
Config.Hypothek = {
    eigenkapital = 0.20,          -- mindestens 20 % des Kaufpreises selbst (dazu Grunderwerbsteuer)
    laufzeit = { 8, 52 },         -- Wochen
    zinsProWoche = 0.004,         -- einfacher Zins je Woche (52 Wochen ≈ 20,8 %)
    maxAktiv = 2,                 -- laufende Hypotheken je Charakter
    versteigerungAb = 4,          -- Mahnstufe (ds_firmen: Inkasso ab 3)
    versteigerungQuote = 0.6,     -- Erlös in % vom Kaufpreis
}

---------------------------------------------------------------------------
-- Ausbauten (Verwaltung → Ausbauten). Kauft der Eigentümer, sie bleiben beim Objekt (auch bei Verkauf).
-- Bezahlt wird vom Bankkonto an die Immobilienfirma (Handwerker). Klingelton darf auch der Mieter ändern.
---------------------------------------------------------------------------
Config.Upgrades = {
    kamera = { label = 'Überwachungskameras', preis = 4500, text = 'Türkamera und aufgestellte Kameras im Garten ansehen – vor Ort oder per Internet von unterwegs' },
    bewegungsmelder = { label = 'Bewegungsmelder', preis = 1200, text = 'Meldet allen Bewohnern, wenn jemand ohne Schlüssel an der Haustür steht', radius = 3.5, pauseSek = 90 },
    wandtresor = { label = 'Wandtresor mit Code', preis = 8000, text = 'Einbautresor mit Zahlencode – drinnen an die gewünschte Stelle stellen', slots = 30, gewicht = 100000 },
    lagerpin = { label = 'Codeschlösser', preis = 2500, text = 'Jeder Schrank, jede Truhe und jeder Tresor kann eine eigene PIN bekommen' },
    stauraum = { label = 'Mehr Stellfläche', text = 'Mehr Möbel drinnen und im Garten', stufen = {
        { preis = 3000, innen = 50, garten = 10 }, { preis = 7500, innen = 100, garten = 25 } } },
    klingel = { label = 'Klingelton', preis = 250, text = 'Eigener Klingelton (danach jederzeit wechselbar)' },
}
-- Klingeltöne (GTA-Frontend-Sounds)
Config.Klingeltoene = {
    { key = 'summer', label = 'Summer', name = 'DOOR_BUZZ', set = 'MP_PLAYER_APARTMENT' },
    { key = 'glocke', label = 'Glocke', name = 'CHECKPOINT_PERFECT', set = 'HUD_MINI_GAME_SOUNDSET' },
    { key = 'piepen', label = 'Piepen', name = 'Beep_Red', set = 'DLC_HEIST_HACKING_SNAKE_SOUNDS' },
    { key = 'melodie', label = 'Melodie', name = 'Mission_Pass_Notify', set = 'DLC_HEISTS_GENERAL_FRONTEND_SOUNDS' },
}
Config.Pin = { laenge = { 4, 6 }, fehlversuche = 3, sperreSek = 120 }
-- Betten: Hinlegen zum Erholen (Stress runter, etwas Gesundheit), alle `intervall` Sekunden
Config.Erholung = { intervall = 10, stress = 4, leben = 3 }

-- Einbruch: Lockpick an abgeschlossener Tür; Alarmanlage (Möbel) meldet sofort, sonst rufen Nachbarn manchmal
Config.Einbruch = {
    items = { advancedlockpick = { 'medium', 'medium' }, lockpick = { 'medium', 'hard', 'hard' } },
    bruchChance = 0.35,       -- Dietrich bricht bei Fehlversuch
    dauerSek = 600,            -- so lange bleibt die Tür nach dem Aufbrechen für den Einbrecher offen
    nachbarChance = 0.4,       -- ohne Alarmanlage: Nachbar ruft die Polizei
}

-- Möbel stehlen (nach dem Einbruch), Tresor aufbohren, Polizei: Rammbock und Beschlagnahme, Tür reparieren
Config.Diebstahl = {
    dauerSek = 8,                  -- Abbauen je Möbelstück
    groesse = { { bis = 500, item = 'diebesgut_klein' }, { bis = 2500, item = 'diebesgut_mittel' }, { bis = math.huge, item = 'diebesgut_gross' } }, -- nach Katalogpreis
    nichtMitnehmbar = { bild = true }, -- Kategorien
    bohrer = 'drill', bohrDauerSek = 45, bohrCheck = { 'medium', 'hard', 'hard' },
}
Config.Polizei = {
    jobTyp = 'leo',                -- Qbox-Jobtyp der Polizei (im Dienst)
    rammbock = 'rammbock',
    reparatur = 750,               -- Schlüsseldienst/Tür nach dem Aufbrechen (ans Firmenkonto der Immobilienfirma)
}
-- Hausschlüssel als Item und Zugriff für Job/Gang
Config.Schluessel = { item = 'hausschluessel', nachmachen = 50, schlossTauschen = 300, maxGruppen = 6 }

---------------------------------------------------------------------------
-- Alltag im Haus: Raumtemperatur (Klima/Kamin), Dreck und Putzen (Saugroboter), Lieferungen, Gäste
---------------------------------------------------------------------------
Config.Alltag = {
    temperatur = {
        -- Außentemperatur (°C) je Wetter, nachts (22–6 Uhr) kälter; ohne Klima/Kamin liegt es drinnen dazwischen
        wetter = { EXTRASUNNY = 31, CLEAR = 27, CLOUDS = 22, OVERCAST = 19, SMOG = 24, FOGGY = 15, RAIN = 16, THUNDER = 15, CLEARING = 18,
            NEUTRAL = 20, SNOW = -2, BLIZZARD = -6, SNOWLIGHT = 0, XMAS = -3, HALLOWEEN = 14 },
        nacht = 7, innen = 21, daemmung = 0.5,   -- drinnen = innen + (außen - innen) × (1 - daemmung)
        wohlfuehl = { 18, 26 }, stressProMinute = 1, -- außerhalb: Stress für alle drinnen
        soll = { 16, 28 }, klimaStrom = 1.5,     -- kWh je Stunde bei laufender Klimaanlage
    },
    dreck = {
        proStundeUndPerson = 3, funktion = { herd = 4, toilette = 2, dusche = 1, badewanne = 1, waschbecken = 0.5 },
        roboterProStunde = 8,                    -- Saugroboter (Möbel) räumt selbst auf
        putzen = { dauerSek = 20, minus = 35 },
        muellAb = 60, stressAb = 75,             -- ab 60 liegen Müllsäcke herum, ab 75 Stress drinnen
    },
    lieferung = { minuten = { 2, 4 }, wagen = 'boxville2', paket = 'prop_cs_cardbox_01', maxAbstandTuer = 80.0 },
    gaeste = { maxStunden = 24, max = 10 },
}

---------------------------------------------------------------------------
-- Haustiere: leben an ihrem Korb (drinnen oder im Garten), wollen gefüttert werden, laufen sonst weg
---------------------------------------------------------------------------
Config.Haustiere = {
    max = 2,
    korb = { 'sf_prop_sf_bed_dog_01b', 'prop_cs_dog_bed' }, -- erstes vorhandenes Modell
    futter = 'haustierfutter',
    arten = {
        { id = 'husky', label = 'Husky', model = 'a_c_husky', art = 'hund', preis = 5000 },
        { id = 'retriever', label = 'Retriever', model = 'a_c_retriever', art = 'hund', preis = 5000 },
        { id = 'schaeferhund', label = 'Schäferhund', model = 'a_c_shepherd', art = 'hund', preis = 5000 },
        { id = 'rottweiler', label = 'Rottweiler', model = 'a_c_rottweiler', art = 'hund', preis = 5000 },
        { id = 'pudel', label = 'Pudel', model = 'a_c_poodle', art = 'hund', preis = 4000 },
        { id = 'mops', label = 'Mops', model = 'a_c_pug', art = 'hund', preis = 4000 },
        { id = 'westie', label = 'West Highland Terrier', model = 'a_c_westy', art = 'hund', preis = 4000 },
        { id = 'katze', label = 'Katze', model = 'a_c_cat_01', art = 'katze', preis = 3000 },
        { id = 'kaninchen', label = 'Kaninchen', model = 'a_c_rabbit_01', art = 'kaninchen', preis = 2500, nurGarten = true },
        { id = 'schwein', label = 'Schwein', model = 'a_c_pig', art = 'schwein', preis = 6000, nurGarten = true },
    },
    hungerProTag = 35,     -- Sattheit sinkt um 35 % je echtem Tag; eine Dose Futter = +50 %
    futterPlus = 50,
    weglaufenTage = 2,     -- so lange hungrig (0 %), dann holt es das Tierheim
    streicheln = { stress = 5, pauseSek = 120 },
    bewegung = { innen = 4.0, garten = 10.0 }, -- Radius um den Korb
}

---------------------------------------------------------------------------
-- Makler-Agentur: übernehmbarer Betrieb in ds_firmen (realestate:agentur). Ohne Betreiber Staatsbetrieb (Job-Konto realestate,
-- Boss-Menü von Qbox); mit Betreiber gehen Courtage/Vermittlungsgebühren aufs Firmenkonto, Personal und Ränge über die Firmen-App.
---------------------------------------------------------------------------
Config.Agentur = {
    betrieb = { job = 'realestate', kennung = 'agentur' },
    stempeluhr = vec3(-716.4, 261.1, 84.1),  -- Büro (Dynasty 8, Rockford Hills) – Dienst bei privater Agentur
    provision = 0.25,                        -- Anteil an Courtage/Vermittlung für den Makler persönlich
    mietVermittlungWochen = 1,               -- Vermittlungsgebühr bei Miete über einen Makler (in Wochenmieten, zahlt der Mieter)
    auftragCourtage = 0.03,                  -- Privatverkauf über Makler: Courtage vom Käufer
    inseratLaenge = 300,
}

-- Eingebaute Ausstattung der Innenräume (vom Team je Innenraum-Stil mit /ausstattung auf die vorhandenen Möbel gesetzt).
-- Jeder Besitzer hat eigenen Inhalt; lager = Stauraum (Slots, Gewicht in g), outfits = Umziehen
Config.Ausstattung = {
    kleiderschrank = { label = 'Kleiderschrank', icon = 'shirt', lager = { slots = 20, gewicht = 40000 }, outfits = true },
    schrank = { label = 'Schrank', icon = 'box-archive', lager = { slots = 15, gewicht = 30000 } },
    kuehlschrank = { label = 'Kühlschrank', icon = 'temperature-low', lager = { slots = 15, gewicht = 30000 } },
    -- Bad (ds_alltag): beim Setzen vor Toilette/Waschbecken stellen und es ansehen; in Dusche/Wanne hineinstellen, Blick zur Tür
    toilette = { label = 'Toilette', icon = 'toilet', funktion = 'toilette' },
    waschbecken = { label = 'Waschbecken', icon = 'hands-bubbles', funktion = 'waschbecken' },
    dusche = { label = 'Dusche', icon = 'shower', funktion = 'dusche' },
    badewanne = { label = 'Badewanne', icon = 'bath', funktion = 'badewanne' },
    -- Küche (ds_alltag): vor den Herd stellen und ihn ansehen
    herd = { label = 'Herd', icon = 'fire-burner', funktion = 'herd' },
}

-- Möbelhaus (NPC; dort ohne Liefergebühr). Standort ingame mit /moebelhaus setzen (Admin), sonst diese Werte
Config.Moebelhaus = {
    label = 'Möbelhaus Los Santos',
    npc = { model = 'a_m_y_business_02', coords = vec4(-591.62, -275.56, 35.68, 210.0) },
    blip = { sprite = 566, color = 47 },
    liefergebuehr = 0.1, liefergebuehrMin = 50, -- Katalog im Einrichtungsmodus: Express-Lieferung
}

---------------------------------------------------------------------------
-- Möbelkatalog. model = GTA-Prop (nicht vorhandene Modelle blendet das Spiel automatisch aus).
-- lager = Stauraum (Slots, Gewicht in g), kleiderschrank = Outfits, bild = Bilderrahmen (Breite × Höhe in m),
-- alarm = Alarmanlage, garten = auch draußen erlaubt
---------------------------------------------------------------------------
Config.Kategorien = {
    { key = 'sofa', label = 'Sofas & Sessel' }, { key = 'tisch', label = 'Tische' }, { key = 'stuhl', label = 'Stühle' },
    { key = 'bett', label = 'Betten' }, { key = 'lager', label = 'Schränke & Lager' }, { key = 'kueche', label = 'Küche' },
    { key = 'bad', label = 'Bad' }, { key = 'technik', label = 'Technik' }, { key = 'licht', label = 'Lampen' },
    { key = 'deko', label = 'Deko & Teppiche' }, { key = 'pflanze', label = 'Pflanzen' }, { key = 'bild', label = 'Bilder' },
    { key = 'garten', label = 'Garten' }, { key = 'sport', label = 'Sport' }, { key = 'sicherheit', label = 'Sicherheit' },
    { key = 'hinterzimmer', label = 'Hinterzimmer' }, -- Drogenlabor, Geld usw. aus dem Quasar-Katalog
}

Config.Moebel = {
    -- Sofas & Sessel
    { key = 'sofa_ecke', label = 'Ecksofa', kat = 'sofa', model = 'apa_mp_h_stn_sofacorn_01', preis = 2400 },
    { key = 'sofa_ecke2', label = 'Ecksofa Modern', kat = 'sofa', model = 'apa_mp_h_stn_sofacorn_05', preis = 2600 },
    { key = 'sofa_2', label = 'Zweisitzer', kat = 'sofa', model = 'apa_mp_h_stn_sofa2seat_02', preis = 1200 },
    { key = 'sofa_leder', label = 'Ledersofa', kat = 'sofa', model = 'prop_couch_lg_05', preis = 1500 },
    { key = 'sofa_klassisch', label = 'Sofa klassisch', kat = 'sofa', model = 'prop_couch_01', preis = 700 },
    { key = 'sofa_alt', label = 'Altes Sofa', kat = 'sofa', model = 'prop_couch_03', preis = 250 },
    { key = 'sessel_1', label = 'Sessel Lounge', kat = 'sofa', model = 'apa_mp_h_stn_chairarm_01', preis = 650 },
    { key = 'sessel_2', label = 'Sessel Retro', kat = 'sofa', model = 'apa_mp_h_stn_chairarm_12', preis = 600 },
    { key = 'sessel_3', label = 'Sessel Design', kat = 'sofa', model = 'apa_mp_h_stn_chairarm_23', preis = 800 },
    { key = 'sitzsack', label = 'Sitzsack', kat = 'sofa', model = 'apa_mp_h_stn_chairstool_12', preis = 120 },
    -- Tische
    { key = 'esstisch_1', label = 'Esstisch Holz', kat = 'tisch', model = 'apa_mp_h_din_table_04', preis = 900 },
    { key = 'esstisch_2', label = 'Esstisch Glas', kat = 'tisch', model = 'apa_mp_h_din_table_01', preis = 1100 },
    { key = 'esstisch_3', label = 'Esstisch rund', kat = 'tisch', model = 'apa_mp_h_din_table_05', preis = 800 },
    { key = 'couchtisch_1', label = 'Couchtisch', kat = 'tisch', model = 'apa_mp_h_tab_coffee_07', preis = 350 },
    { key = 'couchtisch_2', label = 'Couchtisch Glas', kat = 'tisch', model = 'apa_mp_h_tab_coffee_05', preis = 420 },
    { key = 'beistelltisch', label = 'Beistelltisch', kat = 'tisch', model = 'apa_mp_h_tab_sidelrg_01', preis = 180 },
    { key = 'sideboard', label = 'Sideboard', kat = 'tisch', model = 'apa_mp_h_tab_sidelrg_07', preis = 480 },
    { key = 'schreibtisch', label = 'Schreibtisch', kat = 'tisch', model = 'prop_office_desk_01', preis = 400 },
    -- Stühle
    { key = 'stuhl_1', label = 'Esszimmerstuhl', kat = 'stuhl', model = 'apa_mp_h_din_chair_04', preis = 150 },
    { key = 'stuhl_2', label = 'Designerstuhl', kat = 'stuhl', model = 'apa_mp_h_din_chair_08', preis = 220 },
    { key = 'stuhl_3', label = 'Stuhl schlicht', kat = 'stuhl', model = 'apa_mp_h_din_chair_12', preis = 120 },
    { key = 'buerostuhl', label = 'Bürostuhl', kat = 'stuhl', model = 'prop_off_chair_01', preis = 250 },
    { key = 'barhocker', label = 'Barhocker', kat = 'stuhl', model = 'prop_bar_stool_01', preis = 90 },
    -- Betten
    { key = 'bett_doppel', label = 'Doppelbett', kat = 'bett', model = 'apa_mp_h_bed_double_08', preis = 1600, liegen = true },
    { key = 'bett_doppel2', label = 'Doppelbett Design', kat = 'bett', model = 'apa_mp_h_bed_double_09', preis = 1900, liegen = true },
    { key = 'bett_breit', label = 'Boxspringbett', kat = 'bett', model = 'apa_mp_h_bed_wide_05', preis = 2400, liegen = true },
    { key = 'bett_einzel', label = 'Einzelbett', kat = 'bett', model = 'v_res_msonbed_s', preis = 500, liegen = true },
    { key = 'nachttisch', label = 'Nachttisch', kat = 'bett', model = 'apa_mp_h_bed_table_wide_12', preis = 160 },
    -- Schränke & Lager
    { key = 'kleiderschrank', label = 'Kleiderschrank', kat = 'lager', model = 'apa_mp_h_bed_chestdrawer_02', preis = 900, kleiderschrank = true, lager = { slots = 20, gewicht = 40000 } },
    { key = 'kommode', label = 'Kommode', kat = 'lager', model = 'apa_mp_h_str_sideboardl_06', preis = 450, lager = { slots = 15, gewicht = 30000 } },
    { key = 'regal', label = 'Regal', kat = 'lager', model = 'apa_mp_h_str_shelffloorm_02', preis = 300, lager = { slots = 10, gewicht = 20000 } },
    { key = 'holzkiste', label = 'Holzkiste', kat = 'lager', model = 'prop_box_wood02a', preis = 120, garten = true, lager = { slots = 12, gewicht = 50000 } },
    { key = 'werkzeugschrank', label = 'Werkzeugschrank', kat = 'lager', model = 'prop_toolchest_05', preis = 650, garten = true, lager = { slots = 25, gewicht = 80000 } },
    { key = 'tresor', label = 'Tresor', kat = 'lager', model = 'p_v_43_safe_s', preis = 2500, lager = { slots = 10, gewicht = 15000 } },
    { key = 'kuehltruhe', label = 'Kühltruhe', kat = 'lager', model = 'prop_chest_freezer_01', preis = 700, lager = { slots = 20, gewicht = 60000 } },
    -- Küche
    { key = 'kuehlschrank', label = 'Kühlschrank', kat = 'kueche', model = 'prop_fridge_01', preis = 800, lager = { slots = 15, gewicht = 30000 } },
    { key = 'kuehlschrank_gross', label = 'Side-by-Side-Kühlschrank', kat = 'kueche', model = 'prop_fridge_03', preis = 1600, lager = { slots = 25, gewicht = 50000 } },
    { key = 'herd', label = 'Herd', kat = 'kueche', model = 'prop_cooker_03', preis = 650, funktion = 'herd' },
    { key = 'mikrowelle', label = 'Mikrowelle', kat = 'kueche', model = 'prop_micro_01', preis = 120 },
    { key = 'kaffeemaschine', label = 'Kaffeemaschine', kat = 'kueche', model = 'prop_coffee_mac_02', preis = 250 },
    { key = 'toaster', label = 'Toaster', kat = 'kueche', model = 'prop_toaster_01', preis = 40 },
    { key = 'spuele', label = 'Spüle', kat = 'kueche', model = 'prop_sink_02', preis = 300, funktion = 'waschbecken' },
    { key = 'waschmaschine', label = 'Waschmaschine', kat = 'kueche', model = 'prop_washer_02', preis = 550 },
    -- Bad
    { key = 'toilette', label = 'Toilette', kat = 'bad', model = 'prop_toilet_01', preis = 300, funktion = 'toilette' },
    { key = 'waschbecken', label = 'Waschbecken', kat = 'bad', model = 'prop_sink_06', preis = 250, funktion = 'waschbecken' },
    { key = 'dusche', label = 'Dusche', kat = 'bad', model = 'prop_shower_rack_01', preis = 900, funktion = 'dusche' },
    { key = 'badewanne', label = 'Badewanne', kat = 'bad', model = 'v_res_mbath', preis = 1400, funktion = 'badewanne' },
    { key = 'handtuch', label = 'Handtuchhalter', kat = 'bad', model = 'prop_towel_rail_01', preis = 60 },
    -- Technik
    { key = 'tv_gross', label = 'Fernseher 75"', kat = 'technik', model = 'prop_tv_flat_01', preis = 2200 },
    { key = 'tv_mittel', label = 'Fernseher 55"', kat = 'technik', model = 'prop_tv_flat_02', preis = 1200 },
    { key = 'tv_klein', label = 'Fernseher 32"', kat = 'technik', model = 'prop_tv_flat_03', preis = 500 },
    { key = 'stereo', label = 'Stereoanlage', kat = 'technik', model = 'prop_hifi_01', preis = 600 },
    { key = 'lautsprecher', label = 'Standlautsprecher', kat = 'technik', model = 'prop_speaker_06', preis = 450 },
    { key = 'laptop', label = 'Laptop', kat = 'technik', model = 'prop_laptop_01a', preis = 900 },
    { key = 'pc', label = 'PC mit Monitor', kat = 'technik', model = 'prop_monitor_w_large', preis = 1400 },
    { key = 'spielautomat', label = 'Arcade-Automat', kat = 'technik', model = 'prop_arcade_01', preis = 1800 },
    -- Lampen
    { key = 'stehlampe_1', label = 'Stehlampe', kat = 'licht', model = 'apa_mp_h_floorlamp_a', preis = 220 },
    { key = 'stehlampe_2', label = 'Stehlampe Bogen', kat = 'licht', model = 'apa_mp_h_floorlamp_b', preis = 340 },
    { key = 'stehlampe_3', label = 'Stehlampe Design', kat = 'licht', model = 'apa_mp_h_floorlamp_c', preis = 300 },
    { key = 'tischlampe', label = 'Tischlampe', kat = 'licht', model = 'apa_mp_h_lit_lamptable_02', preis = 90 },
    -- Deko & Teppiche
    { key = 'teppich_1', label = 'Teppich groß', kat = 'deko', model = 'apa_mp_h_acc_rugwoolm_01', preis = 400 },
    { key = 'teppich_2', label = 'Teppich Muster', kat = 'deko', model = 'apa_mp_h_acc_rugwoolm_03', preis = 450 },
    { key = 'teppich_3', label = 'Teppich hell', kat = 'deko', model = 'apa_mp_h_acc_rugwoolm_04', preis = 380 },
    { key = 'vase_1', label = 'Vase', kat = 'deko', model = 'apa_mp_h_acc_vase_01', preis = 80 },
    { key = 'vase_2', label = 'Bodenvase', kat = 'deko', model = 'apa_mp_h_acc_vase_05', preis = 150 },
    { key = 'kerzen', label = 'Kerzen', kat = 'deko', model = 'apa_mp_h_acc_candles_01', preis = 40 },
    { key = 'schale', label = 'Dekoschale', kat = 'deko', model = 'apa_mp_h_acc_bowl_ceramic_01', preis = 60 },
    { key = 'buecher', label = 'Bücherstapel', kat = 'deko', model = 'apa_mp_h_acc_box_trinket_01', preis = 50 },
    -- Pflanzen
    { key = 'pflanze_hoch', label = 'Zimmerpflanze hoch', kat = 'pflanze', model = 'apa_mp_h_acc_plant_tall_01', preis = 120 },
    { key = 'palme', label = 'Zimmerpalme', kat = 'pflanze', model = 'apa_mp_h_acc_plant_palm_01', preis = 160 },
    { key = 'pflanze_1', label = 'Topfpflanze', kat = 'pflanze', model = 'prop_plant_int_01a', preis = 60 },
    { key = 'pflanze_2', label = 'Grünpflanze', kat = 'pflanze', model = 'prop_plant_int_02a', preis = 70 },
    { key = 'pflanze_3', label = 'Kübelpflanze', kat = 'pflanze', model = 'prop_plant_int_03a', preis = 90 },
    { key = 'blumentopf', label = 'Blumentopf (Garten)', kat = 'pflanze', model = 'prop_pot_plant_01a', preis = 50, garten = true },
    { key = 'busch', label = 'Busch (Garten)', kat = 'pflanze', model = 'prop_bush_lrg_04b', preis = 140, garten = true },
    -- Bilder (eigenes Bild per Link)
    { key = 'bild_klein', label = 'Bilderrahmen klein (40×30)', kat = 'bild', bild = { 0.4, 0.3 }, preis = 40 },
    { key = 'bild_mittel', label = 'Bilderrahmen mittel (80×60)', kat = 'bild', bild = { 0.8, 0.6 }, preis = 80 },
    { key = 'bild_hoch', label = 'Poster hochkant (60×90)', kat = 'bild', bild = { 0.6, 0.9 }, preis = 60 },
    { key = 'bild_gross', label = 'Leinwand groß (160×90)', kat = 'bild', bild = { 1.6, 0.9 }, preis = 180 },
    { key = 'bild_xxl', label = 'Wandbild XXL (240×135)', kat = 'bild', bild = { 2.4, 1.35 }, preis = 300 },
    -- Garten
    { key = 'grill', label = 'Grill', kat = 'garten', model = 'prop_bbq_1', preis = 450, garten = true, funktion = 'grill' },
    { key = 'grill_gas', label = 'Gasgrill', kat = 'garten', model = 'prop_bbq_5', preis = 900, garten = true, funktion = 'grill' },
    { key = 'liege', label = 'Sonnenliege', kat = 'garten', model = 'prop_patio_lounger1', preis = 250, garten = true },
    { key = 'liege_tisch', label = 'Liege-Beistelltisch', kat = 'garten', model = 'prop_patio_lounger1_table', preis = 80, garten = true },
    { key = 'sonnenschirm', label = 'Sonnenschirm', kat = 'garten', model = 'prop_parasol_01', preis = 180, garten = true },
    { key = 'gartentisch', label = 'Gartentisch', kat = 'garten', model = 'prop_table_03', preis = 220, garten = true },
    { key = 'gartenstuhl', label = 'Gartenstuhl', kat = 'garten', model = 'prop_chair_01a', preis = 60, garten = true },
    { key = 'gartenbank', label = 'Gartenbank', kat = 'garten', model = 'prop_bench_01a', preis = 200, garten = true },
    { key = 'whirlpool', label = 'Whirlpool', kat = 'garten', model = 'prop_hottub2', preis = 6500, garten = true },
    { key = 'pavillon', label = 'Pavillon', kat = 'garten', model = 'prop_gazebo_02', preis = 1200, garten = true },
    { key = 'brunnen', label = 'Springbrunnen', kat = 'garten', model = 'prop_fountain2', preis = 2800, garten = true },
    -- Sport
    { key = 'hantelbank', label = 'Hantelbank', kat = 'sport', model = 'prop_weight_bench_02', preis = 600, garten = true },
    { key = 'kraftstation', label = 'Kraftstation', kat = 'sport', model = 'prop_muscle_bench_03', preis = 1200, garten = true },
    -- Sicherheit
    { key = 'alarmanlage', label = 'Alarmanlage', kat = 'sicherheit', model = 'prop_ld_keypad_01', preis = 1500, alarm = true },
}

Config.MaxMoebel = { innen = 150, garten = 40 } -- je Objekt
Config.Bild = { maxLaenge = 300, sichtweite = 20.0, maxGleichzeitig = 12 }

-- Grundstück: Grenze zieht der Makler/Admin (Ecke für Ecke ablaufen), Besitzer darf darin Gartenmöbel stellen,
-- einzelne Welt-Objekte ausblenden (Büsche, Mülltonnen, Zaunteile …) und Tore als abschließbar registrieren.
Config.Grundstueck = {
    minPunkte = 3,
    maxPunkte = 24,
    maxFlaeche = 8000,          -- m²
    maxAbstandTuer = 150.0,     -- jede Ecke höchstens so weit von der Haustür
    hoehe = { unten = 6.0, oben = 20.0 }, -- erlaubter Höhenbereich um die Bodenhöhe der Grenze
    maxEntfernt = 40,           -- ausgeblendete Welt-Objekte je Grundstück
    maxTore = 8,
    torToleranz = 6.0,          -- Tore dürfen bis zu 6 m außerhalb der Grenzlinie stehen (sie liegen auf ihr; der Bezugspunkt breiter Tore sitzt oft an einem Ende)
    torReichweite = 25.0,       -- Fernbedienung aus dem Fahrzeug
}
