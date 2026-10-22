ServerConfig = {}

-- Prüfungen: Antworten nur serverseitig. "correct" = Nummer der richtigen Antwort.
ServerConfig.Exams = {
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
