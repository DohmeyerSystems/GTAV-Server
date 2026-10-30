Config = {}

Config.Bank = {
    name = 'Fleeca',
    voll = 'Fleeca Bank',
    -- Items (Karte und PIN-Brief tragen ihre Daten in den Metadaten, Ausweis für Ersatzkarte)
    items = { karte = 'bankkarte', brief = 'bankbrief', ausweis = 'id_card' },
    pinFehlversuche = 3,          -- danach ist die Karte gesperrt (Entsperren am Schalter mit Ausweis)
    gueltigJahre = 4,             -- Karte gültig bis MM/JJ
    ersatzkartePreis = 25,        -- vom Konto, das die Karte bekommt
    automatTageslimit = 5000,     -- Abhebung je Karte und Tag am Geldautomaten
    automatBetraege = { 20, 50, 100, 200, 500, 1000 },
    schnellBetraege = { 100, 500, 1000, 5000 },
    lohnIntervallMin = 10,        -- wie qbx_core config.money.paycheckTimeout (Anzeige „Nächste Auszahlung“)
    verlaufTage = 30,             -- Statistik und Kontostand-Verlauf
    buchungenMax = 400,           -- so viele Buchungen je Konto werden angezeigt
    ueberfaelligTage = 7,         -- offene Rechnungen älter als das gelten als überfällig
    sitzungMin = 15,              -- Online-Banking-Sitzung (Schalter/App) läuft so lange ohne Aktivität
    kartenzahlungNurMitKarte = true, -- Läden (ox_inventory): Bankkonto nur, wenn eine eigene Karte im Inventar ist
    -- Bankschalter (wie Renewed-Banking Config.peds): Karte holen, PIN ändern, Online-Banking am Schalter
    schalter = {
        vec3(241.44, 227.19, 106.29), vec3(313.84, -280.58, 54.16), vec3(149.46, -1042.09, 29.37), vec3(-351.23, -51.28, 49.04),
        vec3(-1211.9, -331.9, 37.78), vec3(-2961.14, 483.09, 15.7), vec3(1174.8, 2708.2, 38.09), vec3(-112.22, 6471.01, 31.63),
    },
    schalterRadius = 4.0,
}

-- Kategorie einer Buchung aus dem Buchungstext (Reihenfolge zählt, Kleinschreibung)
Config.Kategorien = {
    { 'Gehalt', { 'gehalt', 'lohn', 'paycheck', 'arbeitslosengeld', 'provision' } },
    { 'Tanken', { 'tank', 'fuel', 'zapf' } },
    { 'Wohnen', { 'miete', 'rent', 'immobil', 'wohnung', 'haus', 'nebenkosten' } },
    { 'Finanzierung', { 'kredit', 'rate', 'tilgung', 'darlehen' } },
    { 'Fahrdienst', { 'taxi', 'fahrdienst', 'bus', 'nahverkehr', 'ticket' } },
    { 'Gebühren', { 'gebühr', 'gebuehr', 'fee', 'ersatzkarte' } },
    { 'Bargeld', { 'abhebung', 'einzahlung', 'withdraw', 'deposit', 'automat', 'bargeld' } },
    { 'Fahrzeug', { 'fahrzeug', 'vehicle', 'autohaus', 'zulassung', 'versicherung', 'werkstatt', 'reparatur', 'garage', 'mietwagen' } },
    { 'Steuern', { 'steuer' } },
    { 'Rechnung', { 'rechnung', 'bußgeld', 'bussgeld', 'strafzettel' } },
    { 'Überweisung', { 'überweisung', 'ueberweisung', 'transfer' } },
    { 'Einkauf', { 'kartenzahlung', 'einkauf', 'shop', 'kauf' } },
}
