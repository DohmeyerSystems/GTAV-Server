-- Nur serverseitig geladen: Antworten sind für Clients nicht sichtbar.
ServerConfig = {}

-- Nach bestandener Befragung zusätzlich auf Freigabe durch das Team warten?
-- false = Einreise endet automatisch nach bestandener Befragung.
ServerConfig.StaffApproval = false

-- Befragung
ServerConfig.QuestionsPerAttempt = 6 -- zufällig aus der Liste unten
ServerConfig.RequiredCorrect = 5     -- so viele müssen richtig sein
ServerConfig.RetryCooldown = 120     -- Sekunden Wartezeit nach Nichtbestehen

-- Gegenstände nach der Einreise. Der Ausweis bekommt automatisch die Charakterdaten.
ServerConfig.Items = {
    { name = 'id_card', amount = 1, idCard = true },
    { name = 'phone', amount = 1 },
}

-- Fragen an euer Regelwerk anpassen! "correct" = Nummer der richtigen Antwort.
ServerConfig.Questions = {
    {
        question = 'Was bedeutet "Metagaming"?',
        answers = {
            'Wissen von außerhalb des Spiels (z. B. Discord, Stream) im RP nutzen',
            'Mit mehreren Charakteren gleichzeitig spielen',
            'Ein Fahrzeug ohne Erlaubnis benutzen',
        },
        correct = 1,
    },
    {
        question = 'Was ist "Powergaming"?',
        answers = {
            'Besonders viel Zeit auf dem Server verbringen',
            'Unrealistische Aktionen erzwingen, die dem Gegenüber keine Reaktion lassen',
            'Einen Job mit hohem Gehalt annehmen',
        },
        correct = 2,
    },
    {
        question = 'Du wirst mit einer Waffe bedroht und hast keine. Was tust du?',
        answers = {
            'Weglaufen, die Kugel trifft ja nicht immer',
            'Die Situation ausspielen und den Anweisungen folgen (Value of Life)',
            'Ausloggen',
        },
        correct = 2,
    },
    {
        question = 'Was bedeutet "Combat Logging"?',
        answers = {
            'Sich während einer laufenden RP-Situation ausloggen, um ihr zu entgehen',
            'Ein Kampfprotokoll für die Polizei schreiben',
            'Nach einem Absturz neu verbinden und das Team informieren',
        },
        correct = 1,
    },
    {
        question = 'Du wurdest bewusstlos und bist im Krankenhaus aufgewacht. Was gilt?',
        answers = {
            'Ich kann mich an alles erinnern und räche mich sofort',
            'Ich kehre direkt an den Ort zurück',
            'Ich erinnere mich nicht an die Umstände und meide den Ort vorerst (New-Life-Rule)',
        },
        correct = 3,
    },
    {
        question = 'Was ist "Fail-RP"?',
        answers = {
            'Ein RP, das schlecht ausgeht',
            'Verhalten, das in der Realität so nicht möglich oder sinnvoll wäre',
            'Ein abgebrochenes Gespräch',
        },
        correct = 2,
    },
    {
        question = 'Ein Mitspieler verstößt gegen die Regeln. Was tust du?',
        answers = {
            'Ich spiele die Situation zu Ende und melde es danach über ein Support-Ticket',
            'Ich unterbreche sofort das RP und diskutiere im Voice-Chat',
            'Ich verstoße ebenfalls gegen die Regeln',
        },
        correct = 1,
    },
    {
        question = 'Darfst du im RP Informationen aus OOC-Gesprächen verwenden?',
        answers = {
            'Ja, wenn sie wichtig sind',
            'Nein, IC und OOC werden strikt getrennt',
            'Nur bei der Polizei',
        },
        correct = 2,
    },
}
