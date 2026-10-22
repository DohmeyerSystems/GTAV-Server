ServerConfig = {}

-- Prüfungen: Antworten nur serverseitig. "correct" = Nummer der richtigen Antwort.
ServerConfig.Exams = {
    -- Grundstoff (nur beim ersten Führerschein); dazu kommen die Fragen der Klasse (ServerConfig.KlassenFragen)
    theory = {
        label = 'Theorieprüfung Führerschein',
        questions = 6, required = 5, cooldown = 120,
        pool = {
            { question = 'Wie schnell darf man innerorts fahren (sofern nicht anders angegeben)?', answers = { '50 km/h', '80 km/h', '120 km/h' }, correct = 2 },
            { question = 'Ein Einsatzfahrzeug mit Blaulicht nähert sich. Was tust du?', answers = { 'Weiterfahren', 'Rechts ranfahren und Platz machen', 'Beschleunigen' }, correct = 2 },
            { question = 'Die Ampel zeigt Gelb. Was gilt?', answers = { 'Gas geben', 'Anhalten, wenn es gefahrlos möglich ist', 'Hupen' }, correct = 2 },
            { question = 'Wer hat an einer Kreuzung ohne Schilder Vorfahrt?', answers = { 'Wer von rechts kommt', 'Das größere Fahrzeug', 'Wer schneller ist' }, correct = 1 },
            { question = 'Darfst du nach Alkoholkonsum fahren?', answers = { 'Ja, wenn ich mich fit fühle', 'Nein', 'Nur nachts' }, correct = 2 },
            { question = 'Was tust du nach einem Unfall?', answers = { 'Weiterfahren', 'Unfallstelle sichern, Hilfe leisten, Polizei rufen', 'Den anderen beschimpfen' }, correct = 2 },
            { question = 'Wo darfst du nicht parken?', answers = { 'Auf ausgewiesenen Parkplätzen', 'Vor Feuerwehrzufahrten und auf Gehwegen', 'In Parkhäusern' }, correct = 2 },
            { question = 'Die Polizei gibt dir ein Haltesignal. Was tust du?', answers = { 'Flüchten', 'Anhalten und Anweisungen folgen', 'Ignorieren' }, correct = 2 },
        },
    },
    weapon = {
        label = 'Sachkundeprüfung Waffenschein',
        questions = 5, required = 5, cooldown = 300,
        pool = {
            { question = 'Wie transportierst du eine Waffe in der Öffentlichkeit?', answers = { 'Offen in der Hand', 'Verdeckt und nicht zugriffsbereit', 'Geladen im Hosenbund' }, correct = 2 },
            { question = 'Wann darfst du deine Waffe einsetzen?', answers = { 'Bei jeder Beleidigung', 'Nur in Notwehr bei unmittelbarer Lebensgefahr', 'Zum Einschüchtern' }, correct = 2 },
            { question = 'Die Polizei kontrolliert dich. Was tust du?', answers = { 'Waffe ziehen', 'Hände sichtbar halten und die Waffe melden', 'Weglaufen' }, correct = 2 },
            { question = 'Darfst du deine Waffe an andere verleihen oder verkaufen?', answers = { 'Ja, an Freunde', 'Nein, nur über einen Händler mit Registrierung', 'Ja, gegen Bargeld' }, correct = 2 },
            { question = 'Was passiert mit dem Waffenschein bei einer Verurteilung wegen Gewalt?', answers = { 'Nichts', 'Er kann eingezogen werden', 'Er wird verlängert' }, correct = 2 },
            { question = 'Darfst du unter Alkoholeinfluss eine Waffe führen?', answers = { 'Ja', 'Nein', 'Nur am Wochenende' }, correct = 2 },
        },
    },
}

-- Zusatzstoff je Führerscheinklasse (alle Fragen werden gestellt, höchstens `fehler` falsche Antworten)
ServerConfig.KlassenFragen = {
    AM = { fehler = 0, pool = {
        { question = 'Wie schnell darf ein Fahrzeug der Klasse AM bauartbedingt höchstens fahren?', answers = { '25 km/h', '45 km/h', '80 km/h' }, correct = 2 },
        { question = 'Wann musst du auf dem Roller einen Helm tragen?', answers = { 'Nur außerorts', 'Immer', 'Nie' }, correct = 2 },
        { question = 'Darfst du mit dem Roller auf die Autobahn?', answers = { 'Ja', 'Nein', 'Nur auf dem Standstreifen' }, correct = 2 },
    } },
    A = { fehler = 1, pool = {
        { question = 'Warum fährst du mit dem Motorrad auch tagsüber mit Licht?', answers = { 'Um besser gesehen zu werden', 'Um Benzin zu sparen', 'Das ist nur Dekoration' }, correct = 1 },
        { question = 'Wie bremst du richtig vor einer Kurve?', answers = { 'Vor der Kurve bremsen, in der Kurve gleichmäßig fahren', 'Erst in der Kurve voll bremsen', 'Kupplung ziehen und rollen lassen' }, correct = 1 },
        { question = 'Was gehört zur Schutzkleidung?', answers = { 'Helm, Handschuhe, Jacke, Stiefel', 'Nur ein Helm', 'Eine Sonnenbrille' }, correct = 1 },
        { question = 'Darfst du dich im Stau zwischen den Autos durchschlängeln?', answers = { 'Ja, immer', 'Nein', 'Nur mit Hupe' }, correct = 2 },
    } },
    B = { fehler = 0, pool = {
        { question = 'Wie viele Personen darfst du im Pkw befördern?', answers = { 'So viele, wie Sitzplätze mit Gurt vorhanden sind', 'So viele, wie hineinpassen', 'Höchstens zwei' }, correct = 1 },
        { question = 'Bis zu welchem Gesamtgewicht darfst du mit Klasse B fahren?', answers = { '3,5 t', '7,5 t', 'Unbegrenzt' }, correct = 1 },
    } },
    C = { fehler = 1, pool = {
        { question = 'Was ist beim Rechtsabbiegen mit dem Lkw besonders gefährlich?', answers = { 'Der tote Winkel (Radfahrer, Fußgänger)', 'Die Ampel', 'Der Gegenverkehr' }, correct = 1 },
        { question = 'Wie schnell darf ein Lkw über 7,5 t außerorts fahren?', answers = { '60 km/h', '100 km/h', '130 km/h' }, correct = 1 },
        { question = 'Wozu dient die Ladungssicherung?', answers = { 'Damit die Ladung beim Bremsen und in Kurven nicht verrutscht', 'Nur für die Optik', 'Gegen Diebstahl' }, correct = 1 },
        { question = 'Was musst du vor Brücken und Unterführungen beachten?', answers = { 'Die Durchfahrtshöhe', 'Die Farbe des Schildes', 'Nichts' }, correct = 1 },
    } },
    CE = { fehler = 0, pool = {
        { question = 'Was prüfst du nach dem Ankuppeln des Aufliegers?', answers = { 'Kupplung verriegelt, Leitungen angeschlossen, Beleuchtung geht', 'Nur die Reifen', 'Nichts' }, correct = 1 },
        { question = 'Du fährst rückwärts und lenkst nach links. Wohin schwenkt der Auflieger?', answers = { 'Nach rechts', 'Nach links', 'Er bleibt gerade' }, correct = 1 },
        { question = 'Wie verhältst du dich bei Seitenwind mit leerem Auflieger?', answers = { 'Langsamer fahren und das Lenkrad fest halten', 'Schneller fahren', 'Auf der Fahrbahn anhalten' }, correct = 1 },
    } },
    D = { fehler = 1, pool = {
        { question = 'Wann darfst du an der Haltestelle wieder abfahren?', answers = { 'Wenn die Türen geschlossen sind und der Verkehr es zulässt', 'Sobald alle drin sind, auch mit offener Tür', 'Jederzeit' }, correct = 1 },
        { question = 'Wer ist für die Sicherheit der Fahrgäste verantwortlich?', answers = { 'Der Busfahrer', 'Jeder Fahrgast selbst', 'Die Polizei' }, correct = 1 },
        { question = 'Ein Fahrgast stürzt im Bus. Was tust du?', answers = { 'Sicher anhalten, helfen, ggf. Rettungsdienst rufen', 'Weiterfahren', 'Schneller fahren, um anzukommen' }, correct = 1 },
        { question = 'Wie fährst du mit stehenden Fahrgästen an?', answers = { 'Sanft anfahren und bremsen', 'Mit Vollgas', 'Ruckartig, damit sich alle festhalten' }, correct = 1 },
    } },
}
