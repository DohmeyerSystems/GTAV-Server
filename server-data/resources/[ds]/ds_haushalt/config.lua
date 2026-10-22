Config = {}

-- Staatskasse (Renewed-Banking-Konto). Füllt sich aus Kfz-Steuer, Bußgeldern, Grunderwerbsteuer, Nebenkosten …
Config.Staat = { konto = 'staat', label = 'Staatskasse' }

-- Einmaliges Startkapital der Staatskasse beim ersten Start (damit Budgets und Startkapital ab Tag 1 laufen).
-- Das ist das einzige Geld, das hier „neu entsteht“ – alles andere kommt aus der Staatskasse.
Config.StaatStartkapital = 300000

-- Einmaliges Startkapital für Firmen, die vom Firmenkonto Ausgaben haben (aus der Staatskasse).
-- Wird nur gebucht, wenn das Konto noch nie ein Startkapital bekommen hat.
-- Nur Firmen mit echten Ausgaben eintragen – sonst ist es geschenktes Geld für den Chef.
Config.Startkapital = {
    mechanic = 15000, -- Teile beim Großhandel (ds_mechaniker)
    -- cardealer = 0,
    -- realestate = 0,
}

-- Wochenbudget für Behörden: wird aus der Staatskasse bis zu diesem Betrag AUFGEFÜLLT (nicht addiert),
-- damit sich auf Behördenkonten kein Geld ansammelt. Ausgaben: Materialschrank, Waffenkammer.
Config.Budget = {
    intervallTage = 7,
    konten = {
        ambulance = 15000,   -- Rettungsdienst
        krankenhaus = 10000, -- Krankenhaus
        police = 25000,      -- LSPD
        bcso = 15000,        -- Sheriff
        sasp = 15000,        -- State Police
    },
}

-- Team-Befehl /haushalt (Übersicht, Budget sofort auszahlen)
Config.Recht = 'group.admin'
