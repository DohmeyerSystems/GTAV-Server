-- Finanzen (Phase 4): Buchungskategorien, Angebote, Aufträge, Rechnungen.
-- guv = zählt in der Gewinn- und Verlustrechnung (Ein-/Auszahlungen des Inhabers und die Eröffnung nicht)
Config.Kategorien = {
    eroeffnung = { label = 'Eröffnungssaldo', guv = false },
    startkapital = { label = 'Startkapital', guv = false },
    einzahlung = { label = 'Einzahlung', guv = false },
    auszahlung = { label = 'Auszahlung', guv = false },
    verkauf = { label = 'Verkauf (Kasse/Regal)', guv = true },
    rechnung = { label = 'Rechnung bezahlt (Kunde)', guv = true },
    ueberweisung = { label = 'Überweisung', guv = true },
    eingangsrechnung = { label = 'Eingangsrechnung', guv = true },
    lohn = { label = 'Löhne', guv = true },
    pacht = { label = 'Pacht & Gewerbesteuer', guv = true },
    einkauf = { label = 'Großhandel', guv = true },
    gebuehr = { label = 'Gebühren', guv = true },
    aufloesung = { label = 'Auflösung', guv = false },
    -- Phase 5
    standort = { label = 'Gewerbeflächen (Kauf/Rückgabe)', guv = false },
    fahrzeug = { label = 'Fahrzeuge (Kauf)', guv = false },
    -- Phase 6
    trinkgeld = { label = 'Trinkgeld (an Personal)', guv = false },
    -- Phase 6b
    betrieb = { label = 'Betriebe (Übernahme/Rückgabe)', guv = false },
    -- Phase 7
    npc = { label = 'Kundenaufträge (Stadt)', guv = true },
    kredit = { label = 'Kredit (Auszahlung/Tilgung)', guv = false },
    zinsen = { label = 'Kreditzinsen', guv = true },
    ausschuettung = { label = 'Ausschüttung an Anteilseigner', guv = false },
    zuschuss = { label = 'Gründungszuschuss (Arbeitsamt)', guv = false },
    -- Phase 8
    vertragsstrafe = { label = 'Vertragsstrafen', guv = true },
}

-- Diese Kategorien zählen ins Tageslimit einer Rolle (Inhaber: unbegrenzt)
Config.LimitKategorien = { 'auszahlung', 'ueberweisung', 'eingangsrechnung', 'standort', 'fahrzeug', 'betrieb', 'kredit' }

Config.Finanzen = {
    journalSeite = 25,     -- Buchungen je Seite im Büro-PC
    guvWochen = 8,         -- Wochen in der GuV
    maxBetrag = 10000000,  -- größter Einzelbetrag (Schutz vor Tippfehlern)
}

Config.Angebote = {
    maxPositionen = 20,
    gueltigTage = 7,       -- Standard-Gültigkeit
    maxGueltigTage = 30,
}

Config.Auftraege = {
    maxOffen = 200,        -- offene Aufträge je Firma
}

Config.Rechnungen = {
    maxOffenProEmpfaenger = 10, -- offene Rechnungen derselben Firma an denselben Empfänger
}

-- Lager (Phase 5): Artikelstamm, Lagerjournal, Inventur
Config.Artikel = {
    maxVk = 1000000,        -- höchster Verkaufs-/Firmenpreis je Stück
    maxMindest = 10000,     -- höchster Mindestbestand
    journalSeite = 30,
}

-- Einkauf bei anderen Firmen (Phase 5)
Config.Bestellungen = {
    maxPositionen = 10,
    maxMenge = 1000,        -- je Position
    maxOffen = 30,          -- offene Bestellungen je Käuferfirma
}

-- Fuhrpark (Phase 5)
Config.Fuhrpark = {
    max = 15,               -- Firmenfahrzeuge je Firma
    schluesselRadius = 12.0, -- Ausparken am Firmenparkplatz: Schlüssel an das berechtigte Mitglied in diesem Umkreis
}

-- Gastronomie (Phase 6): Speisekarte = Artikel mit „Auf der Karte“, Preis = Ladenpreis
Config.Gastro = {
    kategorien = { { key = 'speisen', label = 'Speisen' }, { key = 'getraenke', label = 'Getränke' }, { key = 'desserts', label = 'Desserts' } },
    maxTisch = 40,
    maxPositionen = 15,
    maxOffen = 60,            -- offene Bons je Firma
    radiusStandort = 60.0,    -- Kellner/Küche müssen an einer Fläche der Firma sein
    radiusGast = 5.0,         -- Servieren/Abrechnen: Gast steht am Tisch
    maxTrinkgeld = 0.5,       -- höchstens 50 % der Rechnung
}

-- Logistik (Phase 6): Frachtkisten zwischen Firmen
Config.Logistik = {
    item = 'frachtkiste',
    minPreis = 25,
    maxPreis = 100000,
    radius = 4.0,             -- Abholen/Zustellen am Lager-Punkt
    grundgewicht = 4000,      -- Leergewicht der Kiste (g)
}
