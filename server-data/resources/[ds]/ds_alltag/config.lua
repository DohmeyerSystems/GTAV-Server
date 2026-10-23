Config = {}

-- Werte 0–100. Hygiene: 100 = frisch geduscht. Blase: 0 = leer, 100 = Malheur.
Config.Hygiene = {
    proMinute = 0.35,       -- normal (~4,5 Std. von 100 auf 0)
    anstrengung = 0.6,      -- zusätzlich je Minute Sprinten/Schwimmen
    hinweis = 40,           -- Hinweis „du solltest duschen“
    stinkt = 20,            -- darunter: Fliegen um die Figur (für alle sichtbar), Stress steigt
    stressProIntervall = 2, -- Stress alle 5 Minuten, solange man stinkt
}

Config.Blase = {
    proMinute = 0.5,        -- ~3 Std. von 0 auf 100
    getraenk = 12,          -- je Getränk (Items mit Durst-Wert)
    hinweis = 70,
    dringend = 90,          -- ab hier kein Sprinten mehr
}

-- Aktionen: dauer in ms; hygiene = neuer Mindestwert bzw. Zuwachs; blase = neuer Wert; stress = Abzug
Config.Aktionen = {
    toilette = { label = 'Toilette benutzen', icon = 'toilet', dauer = 15000, blase = 0, hygieneMinus = 2 },
    waschbecken = { label = 'Hände & Gesicht waschen', icon = 'hands-bubbles', dauer = 6000, hygienePlus = 15, hygieneMax = 70 },
    dusche = { label = 'Duschen', icon = 'shower', dauer = 20000, hygiene = 100, stress = 10, sauber = true },
    badewanne = { label = 'Baden', icon = 'bath', dauer = 35000, hygiene = 100, stress = 25, sauber = true },
}

-- Öffentliche Toiletten und Duschen: ingame mit /alltag setzen (Team). Preis in $ (bar, sonst Konto).
Config.Recht = 'group.admin'
Config.Preise = { toilette = 1, dusche = 5 }

---------------------------------------------------------------------------
-- Kochen: Herd/Grill (Möbel, /ausstattung, öffentliche Grills in der Welt), Minigame, Qualität 1–3 Sterne
---------------------------------------------------------------------------

-- Geräte erscheinen über Benutzen(art) wie die Bad-Aktionen (Label/Icon fürs Ziel-Menü)
Config.Aktionen.herd = { label = 'Kochen', icon = 'fire-burner', geraet = true }
Config.Aktionen.grill = { label = 'Grillen', icon = 'fire', geraet = true }

Config.Kochen = {
    maxPortionen = 4,
    abbruchFrist = 8000,          -- Abbruch innerhalb von 8 s: Zutaten zurück, danach sind sie hinüber
    weltGrills = { 'prop_bbq_1', 'prop_bbq_2', 'prop_bbq_3', 'prop_bbq_4', 'prop_bbq_5' }, -- öffentliche Grills (Strand, Parks)
    -- Qualität aus dem Durchschnitt der Schritte (0–1)
    sterne = { 0.6, 0.85 },       -- ab 0.6 = 2 Sterne, ab 0.85 = 3 Sterne
    verbrannt = { schnitt = 0.25, heiss = 0.35 }, -- Schnitt darunter oder > 35 % der Bratzeit zu heiß = verkohlt
}

-- Schritte des Minigames:
--   schneiden { n = Schnitte }            Leertaste, wenn das Messer im Feld ist
--   ruehren   { dauer = ms }              A/D abwechselnd, Balken im grünen Bereich halten
--   braten    { dauer = ms, wenden = n, zone = Breite }  Leertaste halten = mehr Hitze; [E] zum Wenden
--   abschmecken {}                        Leertaste im richtigen Moment (würzen)
-- menge = Portionen je Durchgang (Zutaten × gewählte Durchgänge)
Config.Rezepte = {
    ruehrei = { label = 'Rührei mit Speck', item = 'ruehrei', menge = 1, geraete = { herd = true }, zutaten = { ei = 3, speck = 1, butter = 1 },
        schritte = { { typ = 'ruehren', dauer = 6000, text = 'Eier verquirlen' }, { typ = 'braten', dauer = 10000, text = 'In der Pfanne stocken lassen' }, { typ = 'abschmecken', text = 'Salzen und pfeffern' } } },
    pfannkuchen = { label = 'Pfannkuchen', item = 'pfannkuchen', menge = 2, geraete = { herd = true }, zutaten = { mehl = 1, ei = 2, milch = 1, zucker = 1 },
        schritte = { { typ = 'ruehren', dauer = 8000, text = 'Teig glatt rühren' }, { typ = 'braten', dauer = 12000, wenden = 1, text = 'Ausbacken – rechtzeitig wenden' } } },
    spaghetti_bolognese = { label = 'Spaghetti Bolognese', item = 'spaghetti_bolognese', menge = 2, geraete = { herd = true }, zutaten = { nudeln = 1, hackfleisch = 1, tomate = 2, zwiebel = 1 },
        schritte = { { typ = 'schneiden', n = 5, text = 'Zwiebel und Tomaten schneiden' }, { typ = 'braten', dauer = 10000, text = 'Hack scharf anbraten' },
            { typ = 'ruehren', dauer = 8000, text = 'Soße köcheln lassen, Nudeln umrühren' }, { typ = 'abschmecken', text = 'Abschmecken' } } },
    bratkartoffeln = { label = 'Bratkartoffeln', item = 'bratkartoffeln', menge = 2, geraete = { herd = true }, zutaten = { kartoffeln = 1, zwiebel = 1, speck = 1, butter = 1 },
        schritte = { { typ = 'schneiden', n = 6, text = 'Kartoffeln in Scheiben schneiden' }, { typ = 'braten', dauer = 14000, wenden = 2, text = 'Goldbraun braten, zwischendurch wenden' }, { typ = 'abschmecken', text = 'Würzen' } } },
    haehnchen_reis = { label = 'Hähnchen mit Reis', item = 'haehnchen_reis', menge = 1, geraete = { herd = true }, zutaten = { haehnchen = 1, reis = 1, paprika = 1 },
        schritte = { { typ = 'schneiden', n = 5, text = 'Hähnchen und Paprika schneiden' }, { typ = 'braten', dauer = 12000, wenden = 1, text = 'Hähnchen durchbraten' },
            { typ = 'ruehren', dauer = 6000, text = 'Reis umrühren' }, { typ = 'abschmecken', text = 'Abschmecken' } } },
    steak_gegrillt = { label = 'Steak mit Ofenkartoffel', item = 'steak_gegrillt', menge = 1, geraete = { herd = true, grill = true }, zutaten = { steak = 1, kartoffeln = 1, butter = 1 },
        schritte = { { typ = 'braten', dauer = 14000, wenden = 1, zone = 0.16, text = 'Medium braten – nicht zu heiß' }, { typ = 'abschmecken', text = 'Salz und Pfeffer' } } },
    burger = { label = 'Burger', item = 'burger', menge = 1, geraete = { herd = true, grill = true }, zutaten = { broetchen = 1, hackfleisch = 1, salat = 1, tomate = 1, kaese = 1 },
        schritte = { { typ = 'schneiden', n = 4, text = 'Tomate und Salat schneiden' }, { typ = 'braten', dauer = 10000, wenden = 1, text = 'Patty braten, Käse drauf' } } },
    hotdog = { label = 'Hotdog', item = 'hotdog', menge = 1, geraete = { herd = true, grill = true }, zutaten = { broetchen = 1, wuerstchen = 1 },
        schritte = { { typ = 'braten', dauer = 8000, wenden = 1, text = 'Würstchen braten' } } },
    kaesetoast = { label = 'Käsetoast', item = 'kaesetoast', menge = 1, geraete = { herd = true }, zutaten = { broetchen = 1, kaese = 1 },
        schritte = { { typ = 'braten', dauer = 6000, wenden = 1, text = 'In der Pfanne rösten' } } },
}
