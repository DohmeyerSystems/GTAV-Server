Config = {}

-- Zulassungsstelle & Schlüsseldienst. Koordinaten bitte ingame prüfen/anpassen.
Config.Office = {
    label = 'Zulassungsstelle',
    clerk = { model = 'a_f_y_business_02', coords = vec4(-265.0, -963.6, 30.22, 205.0) },
    blip = { sprite = 525, color = 4, scale = 0.8 },
    radius = 10.0, -- beide Parteien beim Halterwechsel müssen so nah am Schalter sein
}

-- Gebühren (vom Bankkonto)
Config.Fees = {
    wunschkennzeichen = 2500,
    nachschluessel = 250,
    halterwechsel = 500, -- zahlt der Käufer
}

-- Wunschkennzeichen: 2–8 Zeichen, nur A–Z, 0–9 und Leerzeichen (GTA erlaubt max. 8)
Config.PlateMin = 2
Config.PlateMax = 8

-- Verbotene Teile im Wunschkennzeichen (Großbuchstaben)
Config.BlockedPlates = { 'LSPD', 'POLICE', 'POLIZEI', 'EMS', 'ADMIN', 'NAZI', 'HITLER', 'PROBE' }
