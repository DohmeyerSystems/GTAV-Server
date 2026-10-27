-- Phase 7: NPC-Aufträge, Ruf, Kredite, Anteile.

---------------------------------------------------------------------------
-- NPC-Aufträge: Kunden aus der Stadt (NPCs) bestellen bei Firmen mit Personal im Dienst.
-- Bezahlt wird erst nach Erledigung im Spiel. Das Geld entsteht neu – begrenzt durch Wochentopf und Tageslimit je Firma.
---------------------------------------------------------------------------
Config.NPC = {
    wochenTopf = 300000,                         -- höchstens so viel neues Geld je Kalenderwoche (alle Firmen zusammen; reicht für ~15 aktive Firmen à 10 h)
    proFirmaTag = { anzahl = 8, betrag = 8000 }, -- je Firma und Tag: angenommene Aufträge, ausgezahlter Betrag
    angebote = 2,                                -- offene Angebote je Firma (+1 ab Ruf 60, +2 ab Ruf 85)
    neuAlleMin = 12,                             -- neue Angebote alle X Minuten (nur Firmen mit Personal im Dienst)
    -- Auftragswert aus den eigenen Preisen der Firma, aber höchstens: Großhandelspreis je Stück × Faktor,
    -- ohne Großhandel (selbst hergestellt) bzw. Gerichte ein fester Betrag je Stück – sonst setzt man den Preis hoch und leert den Topf
    preisDeckel = { faktorGrosshandel = 3, sonstStueck = 40, cateringStueck = 80 },
    angebotGueltigMin = 45,                      -- nicht angenommene Angebote verfallen
    radius = 6.0,                                -- Abstand zum Zielpunkt
    spaetFaktor = 0.6,                           -- Bezahlung nach Fristablauf (bis zur doppelten Frist, danach gescheitert)
    kistenItem = 'frachtkiste',
}

-- Auftragsarten. Eine Firma bekommt die Arten, deren `modul` sie hat oder deren `branchen` ihre Branche enthält.
--   frist = Minuten nach Annahme, preis = Grundbetrag (dazu Waren/Strecke), ruf = Mindest-Ruf
--   Phase 10 kalibriert (tests/wirtschaft.py): Waren-/Catering-Aufträge decken Fahrt und Lohn, Dienstleistungen (ohne Wareneinsatz) etwas niedriger
Config.NPC.arten = {
    catering = { label = 'Catering', modul = 'gastro', frist = 30, preis = 500, aufschlag = 1.25, menge = { 3, 8 }, positionen = { 1, 3 },
        titel = { 'Catering für ein Büro', 'Lieferung zur Baustelle', 'Mittagessen für ein Team', 'Bestellung für eine Feier' } },
    ware = { label = 'Warenlieferung', branchen = { 'laden', 'baeckerei', 'brauerei', 'weingut', 'elektronik', 'farm', 'muehle' }, frist = 45, preis = 550, aufschlag = 1.1,
        menge = { 5, 15 }, positionen = { 1, 2 }, titel = { 'Lieferung an einen Kiosk', 'Bestellung eines Hotels', 'Nachschub für einen Verein' } },
    fracht = { label = 'Frachtauftrag', modul = 'logistik', frist = 35, preis = 250, proKm = 180, gewicht = { 15000, 45000 },
        titel = { 'Paletten umsetzen', 'Ersatzteile ausliefern', 'Umzugskisten transportieren', 'Eillieferung' } },
    panne = { label = 'Pannenhilfe', modul = 'werkstatt', frist = 25, preis = 350, dauer = 45, aufschlag = 1.8, werkzeug = 'werkzeugkasten',
        teile = { { item = 'reifen', menge = 1, wert = 120 }, { item = 'motoroel', menge = 1, wert = 60 }, { item = 'autobatterie', menge = 1, wert = 140 }, { item = 'kuehlerteile', menge = 1, wert = 250 } },
        titel = { 'Liegengeblieben am Straßenrand', 'Motor springt nicht an', 'Plattfuß auf dem Parkplatz' } },
    dienst = { label = 'Dienstleistung', branchen = { 'dienstleister', 'reinigung', 'sicherheit', 'event', 'werbung', 'foto', 'it' }, frist = 40,
        je = {
            dienstleister = { titel = 'Auftrag eines Kunden', preis = 380, dauer = 60 },
            reinigung = { titel = 'Büroreinigung', preis = 450, dauer = 90 },
            sicherheit = { titel = 'Objektschutz', preis = 680, dauer = 150 },
            event = { titel = 'Aufbau für eine Veranstaltung', preis = 600, dauer = 120 },
            werbung = { titel = 'Plakate aufhängen', preis = 410, dauer = 60 },
            foto = { titel = 'Fotoshooting', preis = 490, dauer = 75 },
            it = { titel = 'Netzwerk einrichten', preis = 560, dauer = 90 },
        } },
}

-- Treffpunkte der NPC-Kunden (öffentlich erreichbar). Koordinaten bitte ingame prüfen.
Config.NPC.orte = {
    { name = 'Legion Square', coords = vec3(195.2, -934.0, 30.7) },
    { name = 'Rathaus Los Santos', coords = vec3(-544.9, -204.4, 38.2) },
    { name = 'Del Perro Pier', coords = vec3(-1640.0, -1015.0, 13.1) },
    { name = 'Vespucci Beach', coords = vec3(-1290.0, -1440.0, 4.4) },
    { name = 'Rockford Plaza', coords = vec3(-830.0, -180.0, 37.6) },
    { name = 'Mirror Park', coords = vec3(1100.0, -640.0, 56.8) },
    { name = 'Maze Bank Arena', coords = vec3(-250.0, -2030.0, 29.9) },
    { name = 'Hafen Elysian Island', coords = vec3(1190.0, -3100.0, 5.9) },
    { name = 'Davis', coords = vec3(100.0, -1950.0, 20.7) },
    { name = 'La Mesa', coords = vec3(830.0, -1050.0, 28.0) },
    { name = 'Richman', coords = vec3(-1500.0, 90.0, 54.0) },
    { name = 'Vinewood Bowl', coords = vec3(686.0, 577.0, 130.5) },
    { name = 'Flughafen LSIA', coords = vec3(-1037.0, -2737.0, 20.2) },
    { name = 'Chumash', coords = vec3(-3150.0, 1090.0, 20.7) },
    { name = 'Sandy Shores', coords = vec3(1730.0, 3310.0, 41.2) },
    { name = 'Grapeseed', coords = vec3(1700.0, 4800.0, 42.0) },
    { name = 'Paleto Bay', coords = vec3(-160.0, 6380.0, 31.5) },
}

---------------------------------------------------------------------------
-- Ruf (0–100, Start 50): pünktliche NPC-Aufträge heben ihn, verpasste senken ihn.
-- Wirkt auf Zahl und Bezahlung der Angebote: Preisfaktor 0,85 (Ruf 0) bis 1,2 (Ruf 100).
---------------------------------------------------------------------------
Config.Ruf = { start = 50, puenktlich = 2, spaet = 0, abgebrochen = -3, gescheitert = -5, kisteAufgebrochen = -8 }

---------------------------------------------------------------------------
-- Kredite: Kreditgeber ist die Staatsbank (Geld aus der Staatskasse, Raten zurück dorthin).
---------------------------------------------------------------------------
Config.Kredite = {
    zinsProWoche = 0.015,        -- einfacher Zins je Woche Laufzeit (8 Wochen = 12 %)
    laufzeit = { 2, 12 },        -- Wochen
    minBetrag = 2000,
    firma = { max = 500000, faktor = 3, mindestAlterTage = 3,    -- höchstens 3 × durchschnittliche Wocheneinnahmen der letzten 4 Wochen
        basis = { 'verkauf', 'rechnung', 'npc' } },              -- zählen als Einnahmen (ohne Geld vom Inhaber und von seinen eigenen Firmen)
    person = { max = 50000, grund = 5000, faktorBank = 2 },      -- 5.000 + 2 × Bankguthaben, nur mit Job oder Firma
    -- Gründungskredit: nur im Gründungsassistenten, Geld aufs Firmenkonto, auch für Arbeitslose. Eigenanteil = Anteil des
    -- eigenen Startkapitals am gesamten Startkapital (eigen + Kredit). Solange er läuft: keine Auszahlung an den Inhaber,
    -- keine Überweisung an ihn oder seine eigenen Firmen, keine Ausschüttung. Fällt er aus, ist auch der Inhaber gesperrt.
    gruendung = { max = 150000, eigenanteil = 0.20, laufzeit = { 4, 24 }, zinsProWoche = 0.01, tilgungsfreiWochen = 2 },
    freigabeAb = 50000,          -- darüber entscheidet das Team (/kredite)
    verzugszins = 0.02,          -- je verpasster Rate auf die Restschuld
    inkassoAb = 3,               -- ab dieser Mahnstufe wird gepfändet (Firmenkonto bzw. Bankkonto)
    insolvenzAb = 5,             -- Firmen: ab dieser Mahnstufe Insolvenz (Restschuld wird abgeschrieben)
    -- Bankschalter (wie Renewed-Banking, Config.peds) – Privatkredite nur dort
    banken = { vec3(241.44, 227.19, 106.29), vec3(313.84, -280.58, 54.16), vec3(149.46, -1042.09, 29.37), vec3(-351.23, -51.28, 49.04),
        vec3(-1211.9, -331.9, 37.78), vec3(-2961.14, 483.09, 15.7), vec3(1174.8, 2708.2, 38.09), vec3(-112.22, 6471.01, 31.63) },
    bankRadius = 8.0,
}

-- Gründungszuschuss (Arbeitsamt): einmalig je Charakter, nicht rückzahlbar, nur arbeitslos (Job „unemployed“),
-- aus der Staatskasse aufs Firmenkonto bei der Gründung
Config.Gruendungszuschuss = { betrag = 3000, job = 'unemployed' }

---------------------------------------------------------------------------
-- Anteile: Umwandlung in eine Anteilsgesellschaft (100 Anteile). Wer mehr als 50 hält, ist Inhaber.
---------------------------------------------------------------------------
Config.Anteile = { anzahl = 100, umwandlung = 2500, maxHalter = 20, maxPreis = 10000000 }

---------------------------------------------------------------------------
-- Lieferverträge (Phase 8): feste Ware, Menge, Preis und Rhythmus zwischen zwei Firmen. Jede Lieferung ist eine
-- normale Bestellung (direkt oder per Spedition), die automatisch entsteht. Nicht geliefert bis zur Frist → Vertragsstrafe.
---------------------------------------------------------------------------
Config.Vertraege = {
    maxProFirma = 10,          -- laufende Verträge je Firma (als Käufer und Lieferant zusammen)
    rhythmus = { 1, 7 },       -- alle X Tage eine Lieferung
    wochen = { 1, 8 },         -- Laufzeit
    maxMenge = 500,            -- je Lieferung
    strafeMax = 50,            -- Vertragsstrafe höchstens 50 % des Lieferwerts
    lieferfristStunden = 24,   -- so lange hat der Lieferant für jede Lieferung (höchstens bis zur nächsten)
    rufAusfall = -3,           -- Ruf des Lieferanten je ausgefallener Lieferung
}

---------------------------------------------------------------------------
-- Bewertungen (Phase 8): Kunden bewerten nach Einkauf, Restaurantbesuch oder bezahlter Rechnung (/bewerten).
---------------------------------------------------------------------------
Config.Bewertungen = {
    anlassTage = 3,            -- so lange nach dem Kauf darf man bewerten
    sperreTage = 7,            -- eine Bewertung je Person und Firma in diesem Zeitraum
    rufJeStern = 1,            -- Ruf-Änderung: (Sterne − 3) × diesen Wert
    textMax = 300,
}

---------------------------------------------------------------------------
-- Stellenanzeigen und Bewerbungen (Phase 11: Handy-App „Firmen“, Website). Verwalten: Recht „personal.einstellen“.
-- Eine Zusage ersetzt nicht die Einstellung – die passiert wie bisher persönlich im Büro (Personal → Einstellen).
---------------------------------------------------------------------------
Config.Stellen = {
    maxOffen = 5,           -- offene Stellenanzeigen je Firma
    maxBewerbungen = 3,     -- offene Bewerbungen je Person (alle Firmen zusammen)
    text = { 40, 1500 },    -- Länge des Bewerbungstexts
    titel = { 5, 60 },
    beschreibung = { 20, 1000 },
    antwort = 300,          -- Länge der Antwort der Firma (geht per Mail an die Person)
    verzeichnisSek = 60,    -- Firmenverzeichnis (Handy) so lange zwischenspeichern
}

