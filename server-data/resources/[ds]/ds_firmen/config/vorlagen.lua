-- Inbetriebnahme (Phase 10): Vorschläge für Gewerbeflächen. /firmenadmin → „Vorlagen importieren“ legt fehlende als Entwurf an
-- (nicht kaufbar). Das Team fährt hin, setzt Theke, Lager, Büro (und Arbeitsplatz/Parkplatz) und gibt den Standort frei.
--
-- anker = ungefähre Lage zum Hinfahren, KEIN fertiger Punkt. genau: 'mittel' = vom Vanilla-Gebäude bekannt (auf ±30 m),
-- 'grob' = Gegend stimmt, Gebäude selbst suchen, nil = keine Koordinate (Lage des MLOs beim Hersteller nachsehen).
-- Preis/Pacht leer = Standard der Art (Config.Typen). Vorlagen werden nie doppelt angelegt (Schlüssel `key`).
Config.StandortVorlagen = {
    -- Gastronomie (Interiors aus [fmfranco] und Vanilla-Gebäude). [forge] wird nicht gestartet (server.cfg) – keine Vorlagen dafür.
    { key = 'imbiss_burgershot_delperro', name = 'Burger Shot Del Perro', typ = 'imbiss', anker = vec3(-1183.0, -884.0, 13.8), genau = 'mittel',
        notiz = 'Vanilla-Burger-Shot am Del Perro Fwy' },
    { key = 'imbiss_lucky_plucker', name = 'Lucky Plucker', typ = 'imbiss', notiz = 'Interior cfx-fm-lucky-plucker ([fmfranco])' },
    { key = 'imbiss_aldente', name = "Al Dente's", typ = 'imbiss', notiz = 'Interior cfx-fm-aldente ([fmfranco]), Italiener' },
    { key = 'cafe_bean_machine', name = 'Bean Machine', typ = 'cafe', notiz = 'Interior cfx-fm-bean-machine ([fmfranco])' },
    { key = 'bar_yellow_jack', name = 'Yellow Jack Inn', typ = 'bar', anker = vec3(1986.0, 3054.0, 47.2), genau = 'mittel', notiz = 'Vanilla-Bar in Sandy Shores' },
    { key = 'bar_tequilala', name = 'Tequi-la-la', typ = 'bar', anker = vec3(-565.0, 276.0, 83.1), genau = 'mittel', notiz = 'Vanilla-Club West Vinewood' },
    { key = 'bar_bahama_mamas', name = 'Bahama Mamas', typ = 'bar', anker = vec3(-1388.0, -618.0, 30.8), genau = 'grob', notiz = 'Club in Del Perro' },
    { key = 'bar_beach_club', name = 'Beach Club', typ = 'bar', notiz = 'Interior cfx-fm-beach-club ([fmfranco])' },
    { key = 'bar_malibu', name = 'Malibu Club', typ = 'bar', notiz = 'Interior cfx-fm-malibu-club ([fmfranco])' },
    { key = 'imbiss_taco_farmer', name = 'Taco Farmer', typ = 'imbiss', notiz = 'Interior cfx-fm-taco-farmer ([fmfranco]), mexikanisch – Lage beim Hersteller nachsehen' },
    { key = 'bar_moore_club', name = 'Moore Club', typ = 'bar', notiz = 'Interior cfx-fm-moore-club ([fmfranco]) – Lage beim Hersteller nachsehen' },
    -- Lieferkette: Hof → Mühle → Bäckerei/Brauerei, Weingut
    { key = 'farm_oneil', name = "Hof O'Neil (Grapeseed)", typ = 'farm', anker = vec3(2441.0, 4976.0, 46.8), genau = 'grob', notiz = 'Farmhaus mit Scheunen, Felder ringsum' },
    { key = 'farm_grapeseed_ost', name = 'Hof Grapeseed Ost', typ = 'farm', notiz = 'Zweiter Hof, damit es Wettbewerb gibt – Felder östlich von Grapeseed' },
    { key = 'muehle_grapeseed', name = 'Mühle Grapeseed (Silos)', typ = 'muehle', anker = vec3(2905.0, 4380.0, 50.3), genau = 'grob', notiz = 'Getreidesilos am Ostrand von Grapeseed' },
    { key = 'weingut_marlowe', name = 'Weingut Marlowe', typ = 'weingut', anker = vec3(-1888.0, 2050.0, 140.9), genau = 'mittel', notiz = 'Marlowe Vineyards, Tongva Hills' },
    { key = 'brauerei_stadt', name = 'Brauerei', typ = 'brauerei', notiz = 'Halle in La Mesa, Murrieta Heights oder Elysian Island suchen' },
    { key = 'baeckerei_stadt', name = 'Bäckerei', typ = 'baeckerei', notiz = 'Kleines Ladenlokal in der Innenstadt (z. B. Little Seoul)' },
    -- Handel und Dienstleistung
    { key = 'dienst_hafen', name = 'Hafenbüro Elysian Island', typ = 'dienstleister', notiz = 'Für Spedition/Kurier: Büro + großer Parkplatz am Hafen' },
    { key = 'dienst_innenstadt', name = 'Büro Innenstadt', typ = 'dienstleister', notiz = 'Für Sicherheit, Werbung, IT, Event: Büro mit Parkplatz' },
}
