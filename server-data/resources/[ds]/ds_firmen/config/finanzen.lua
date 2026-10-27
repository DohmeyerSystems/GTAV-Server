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
}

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
