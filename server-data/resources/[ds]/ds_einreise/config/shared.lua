Config = {}

-- Einreisebereich: Flughafen LSIA, Ankunftsebene.
-- Koordinaten bitte einmal ingame prüfen und ggf. anpassen (z. B. mit /coords aus qbx_adminmenu).
Config.Spawn = vec4(-1037.74, -2738.04, 20.17, 329.39)

-- Schalter, an dem die Befragung startet ([E] drücken)
Config.Counter = vec3(-1037.74, -2738.04, 20.17)

-- Radius (Meter) um den Spawn, den man während der Einreise nicht verlassen kann
Config.Radius = 40.0

-- Wo der Spieler nach erfolgreicher Einreise steht
Config.ReleaseSpawn = vec4(-1037.74, -2738.04, 20.17, 329.39)

-- Eigene Routing-Bucket-Nummer für alle Einreisenden (getrennt von der Stadt).
-- Einreisende sehen sich gegenseitig und das Team (/einreise bereich).
Config.Bucket = 7700

-- Texte
Config.Text = {
    welcomeTitle = 'Willkommen in Los Santos',
    welcome = 'Bevor du die Stadt betrittst, durchläufst du die Einreise:\n\n'
        .. '1. **Aussehen** deines Charakters festlegen\n'
        .. '2. **Befragung** zu unserem Regelwerk\n'
        .. '3. **Freigabe** und Ausgabe deiner Papiere\n\n'
        .. 'Das Regelwerk findest du auf aurelia-life.de, Fragen gern im Discord: dsc.gg/aurelia-life.',
    counter = '[E] Einreisebefragung starten',
    waitingForStaff = 'Warte auf einen Einreisebeamten …',
    outOfArea = 'Du kannst den Einreisebereich erst nach Abschluss der Einreise verlassen.',
    finished = 'Einreise abgeschlossen. Willkommen in Los Santos! Ausweis und Handy sind in deinem Inventar. '
        .. 'Ohne Führerschein: Taxi (/taxi oder Taxistand), Bus oder einen Roller bei der Mietwagen-Station nebenan.',
}
