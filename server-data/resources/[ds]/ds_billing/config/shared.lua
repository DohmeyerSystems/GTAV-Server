Config = {}

-- Befehl zum Anzeigen/Bezahlen der eigenen Rechnungen
Config.Command = 'rechnungen'

-- Maximaler Abstand zum Empfänger beim Ausstellen (Meter)
Config.Distance = 3.0

-- Maximal offene Rechnungen pro Empfänger (Schutz vor Spam)
Config.MaxOpenPerPlayer = 25

-- Wer darf ausstellen? Nur im Dienst. Geld geht auf das Firmenkonto des Jobs (Renewed-Banking).
--   typ        = 'rechnung' oder 'bussgeld' (nur Anzeige)
--   maxAmount  = Höchstbetrag pro Rechnung
--   commission = Anteil (0.10 = 10 %) für den Aussteller, Rest an die Firma
--   katalog    = Vorlagen aus Config.Kataloge (optional)
Config.Jobs = {
    police     = { typ = 'bussgeld', maxAmount = 100000, commission = 0.0, katalog = 'bussgeld' },
    bcso       = { typ = 'bussgeld', maxAmount = 100000, commission = 0.0, katalog = 'bussgeld' },
    sasp       = { typ = 'bussgeld', maxAmount = 100000, commission = 0.0, katalog = 'bussgeld' },
    ambulance  = { typ = 'rechnung', maxAmount = 10000, commission = 0.10, katalog = 'rettungsdienst' },
    krankenhaus = { typ = 'rechnung', maxAmount = 25000, commission = 0.10, katalog = 'krankenhaus' },
    mechanic   = { typ = 'rechnung', maxAmount = 50000, commission = 0.10 },
    tow        = { typ = 'rechnung', maxAmount = 5000, commission = 0.10 },
    taxi       = { typ = 'rechnung', maxAmount = 2000, commission = 0.20 },
    cardealer  = { typ = 'rechnung', maxAmount = 2000000, commission = 0.05 },
    realestate = { typ = 'rechnung', maxAmount = 5000000, commission = 0.05 },
    lawyer     = { typ = 'rechnung', maxAmount = 50000, commission = 0.20 },
}

-- Abweichende Zielkonten: Geld dieser Jobs geht nicht aufs eigene Firmenkonto (docs/WIRTSCHAFT.md)
Config.TargetAccounts = {
    police = { account = 'staat', label = 'Staatskasse' },
    bcso = { account = 'staat', label = 'Staatskasse' },
    sasp = { account = 'staat', label = 'Staatskasse' },
}

-- Vorlagen (Beispiele – an euer Regelwerk / euren Bußgeldkatalog anpassen)
Config.Kataloge = {
    bussgeld = {}, -- wird unten aus dem Strafkatalog (ds_mdt/config/strafkatalog.lua) gefüllt
    krankenhaus = {
        { label = 'Ambulante Untersuchung', amount = 150 },
        { label = 'Wundversorgung', amount = 250 },
        { label = 'Wundnaht', amount = 450 },
        { label = 'Röntgen und Gips', amount = 1200 },
        { label = 'Operation (Schussverletzung)', amount = 3500 },
        { label = 'Infusion', amount = 300 },
        { label = 'Stationäre Aufnahme (pro Tag)', amount = 800 },
    },
    rettungsdienst = {
        { label = 'Einsatzpauschale', amount = 500 },
        { label = 'Wiederbelebung', amount = 1500 },
        { label = 'Wundversorgung', amount = 300 },
        { label = 'Krankentransport', amount = 800 },
    },
}

-- Strafzettel vor Ort: alle Ordnungswidrigkeiten (nur Bußgeld) aus dem gemeinsamen Strafkatalog; Vergehen und Verbrechen laufen über das MDT
for _, d in ipairs(Strafkatalog or {}) do
    if d.klasse == 'I' then Config.Kataloge.bussgeld[#Config.Kataloge.bussgeld + 1] = { label = ('%s – %s'):format(d.id, d.label), amount = d.fine } end
end

Config.Labels = {
    rechnung = 'Rechnung',
    bussgeld = 'Bußgeld',
}
