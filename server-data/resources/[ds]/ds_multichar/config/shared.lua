Config = {}

-- Spieler dürfen eigene Charaktere löschen (vollen Namen eintippen; wird archiviert,
-- das Team kann mit /charwiederherstellen <Bürger-ID> zurückholen)
Config.AllowDelete = true

-- Alter des Charakters (wird gegen das Geburtsdatum geprüft)
Config.MinAge = 18
Config.MaxAge = 85

-- Länge von Vor- und Nachname (Zeichen)
Config.NameMinLength = 2
Config.NameMaxLength = 20

-- Maximale Länge der Hintergrundgeschichte (0 = Feld ausblenden)
Config.BackstoryMaxLength = 1000

-- Auswahl im Formular
Config.Nationalities = {
    'Deutsch', 'Österreichisch', 'Schweizerisch', 'US-Amerikanisch', 'Kanadisch', 'Mexikanisch',
    'Britisch', 'Irisch', 'Französisch', 'Italienisch', 'Spanisch', 'Portugiesisch', 'Niederländisch',
    'Belgisch', 'Polnisch', 'Tschechisch', 'Russisch', 'Ukrainisch', 'Türkisch', 'Griechisch',
    'Schwedisch', 'Norwegisch', 'Dänisch', 'Finnisch', 'Brasilianisch', 'Argentinisch', 'Kolumbianisch',
    'Kubanisch', 'Japanisch', 'Chinesisch', 'Koreanisch', 'Vietnamesisch', 'Indisch', 'Australisch',
    'Südafrikanisch', 'Nigerianisch', 'Ägyptisch', 'Marokkanisch',
}

-- Wo der Spieler während der Charakterauswahl steht (zufällig gewählt).
-- Die Kamera richtet sich automatisch auf den Kopf aus; nur Position + Blickrichtung angeben.
Config.PreviewLocations = {
    { ped = vec4(-1004.5, -478.51, 50.03, 28.19) },
    { ped = vec4(969.25, 72.61, 116.18, 276.55) },
    { ped = vec4(-1023.45, -418.42, 67.66, 205.69) },
}

-- Fallback-Spawn, wenn ds_einreise nicht läuft und keine letzte Position bekannt ist
Config.DefaultSpawn = vec4(-540.58, -212.02, 37.65, 208.88)
