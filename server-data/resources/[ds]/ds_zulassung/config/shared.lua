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

-- Zulassung: Fahrzeug muss versichert sein und eine gültige HU haben.
-- Neuwagen bekommen vom Autohaus ein Kurzzeitkennzeichen (so lange darf man zur Zulassungsstelle fahren).
Config.Zulassung = { gebuehr = 150, kurzzeitTage = 3 }

-- Kfz-Versicherung (Pflicht: mindestens Haftpflicht). Beitrag pro Zeitraum = Anteil am Fahrzeugwert, mindestens `min`.
-- Wer nicht zahlen kann, verliert den Versicherungsschutz (Fahrzeug gilt dann als unversichert).
Config.Versicherung = {
    intervalDays = 7,
    checkMinutes = 60,
    inactiveDays = 30,
    tarife = {
        { key = 'haftpflicht', label = 'Haftpflicht', rate = 0.002, min = 40, leistung = 'Pflichtversicherung für Schäden an anderen' },
        { key = 'teilkasko', label = 'Teilkasko', rate = 0.003, min = 60, leistung = 'Haftpflicht + halbe Abschleppgebühr' },
        { key = 'vollkasko', label = 'Vollkasko', rate = 0.005, min = 90, leistung = 'Haftpflicht + Abschleppen kostenlos' },
    },
}

-- Hauptuntersuchung (HU): gültig für X Tage, bei Neuwagen länger
Config.HU = { gueltigTage = 14, neuwagenTage = 28 }
