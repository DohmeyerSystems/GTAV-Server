Config = {}

-- Kfz-Steuer (docs/WIRTSCHAFT.md): Anteil des Fahrzeugwerts (Autohauspreis) pro Abrechnungszeitraum
Config.VehicleTax = {
    enabled = true,
    rate = 0.005,        -- 0,5 % des Fahrzeugwerts
    intervalDays = 7,    -- alle 7 Tage
    minimum = 50,        -- Mindeststeuer pro Fahrzeug
    checkMinutes = 60,   -- wie oft der Server fällige Steuern prüft
    inactiveDays = 30,   -- wer so lange nicht online war, zahlt nichts (keine Schulden für Inaktive)
}

-- Steuereinnahmen gehen in die Staatskasse (Renewed-Banking-Konto)
Config.Account = { name = 'staat', label = 'Staatskasse' }
