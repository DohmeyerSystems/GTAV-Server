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

-- Fragen zum Regelwerk (docs/REGELWERK.md, aurelia-life.de). "correct" = Nummer der richtigen Antwort.
ServerConfig.Questions = {
    {
        question = 'Was bedeutet „Metagaming“?',
        answers = {
            'Wissen von außerhalb des Spiels (z. B. Discord, Stream) im RP nutzen',
            'Mit mehreren Charakteren gleichzeitig spielen',
            'Ein Fahrzeug ohne Erlaubnis benutzen',
        },
        correct = 1,
    },
    {
        question = 'Was ist „Powergaming“?',
        answers = {
            'Besonders viel Zeit auf dem Server verbringen',
            'Aktionen erzwingen, die dem Gegenüber keine Reaktion lassen oder unrealistisch sind',
            'Einen Job mit hohem Gehalt annehmen',
        },
        correct = 2,
    },
    {
        question = 'Du wirst mit einer Waffe bedroht und bist unbewaffnet. Was tust du?',
        answers = {
            'Weglaufen – die Kugel trifft ja nicht immer',
            'Die Situation ausspielen und den Anweisungen folgen (Value of Life)',
            'Ausloggen',
        },
        correct = 2,
    },
    {
        question = 'Was bedeutet „Combat Logging“?',
        answers = {
            'Sich während einer laufenden Situation ausloggen, um ihr zu entgehen',
            'Ein Kampfprotokoll für die Polizei schreiben',
            'Nach einem Absturz neu verbinden und das Team informieren',
        },
        correct = 1,
    },
    {
        question = 'Du wachst nach Bewusstlosigkeit im Krankenhaus auf. Was gilt?',
        answers = {
            'Ich erinnere mich an alles und räche mich sofort',
            'Ich kehre direkt an den Ort zurück',
            'Ich erinnere mich nicht an die Umstände und meide den Ort mindestens 30 Minuten',
        },
        correct = 3,
    },
    {
        question = 'Was ist „Fail-RP“?',
        answers = {
            'Ein RP, das schlecht für meinen Charakter ausgeht',
            'Verhalten, das in der Realität so nicht möglich oder völlig unsinnig wäre',
            'Ein abgebrochenes Gespräch',
        },
        correct = 2,
    },
    {
        question = 'Ein Mitspieler verstößt gegen die Regeln. Was tust du?',
        answers = {
            'Ich spiele die Situation zu Ende und melde es danach per Support-Ticket (F6)',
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
            'Nur als Polizist',
        },
        correct = 2,
    },
    {
        question = 'Du bist bewusstlos und wartest auf den Rettungsdienst. Was ist erlaubt?',
        answers = {
            'Funken und telefonieren, um Hilfe zu holen',
            'Liegen bleiben und nicht sprechen, bis jemand hilft oder ich aufwache',
            'Meinen Freunden per Discord sagen, wo ich liege',
        },
        correct = 2,
    },
    {
        question = 'Darfst du Sanitäter im Dienst überfallen oder als Geisel nehmen?',
        answers = {
            'Ja, jederzeit',
            'Nein – der Rettungsdienst ist neutral, außer er greift selbst in eine Situation ein',
            'Nur nachts',
        },
        correct = 2,
    },
    {
        question = 'Wo ist Gewalt grundsätzlich verboten (Safe Zone)?',
        answers = {
            'In Krankenhäusern, im Einreisebereich, im Rathaus und in Wachen-Lobbys',
            'Nur auf der Autobahn',
            'Nirgends',
        },
        correct = 1,
    },
    {
        question = 'Du willst einen Laden überfallen, aber das System sagt „zu wenig Polizei“. Was tust du?',
        answers = {
            'Ich warte im Laden, bis Polizei einloggt, und überfalle sofort',
            'Ich spiele etwas anderes – die Straftat ist gerade nicht möglich',
            'Ich bitte einen Freund, sich als Polizist einzuloggen',
        },
        correct = 2,
    },
    {
        question = 'Wie viele Personen dürfen höchstens an einem Bankraub beteiligt sein?',
        answers = {
            '6 inklusive Fahrer und Wache',
            'Beliebig viele',
            '2',
        },
        correct = 1,
    },
    {
        question = 'Darfst du Geld von deinem einen Charakter an deinen anderen Charakter geben?',
        answers = {
            'Ja, über einen Freund als Mittelsmann',
            'Nein, Charaktere sind strikt getrennt – auch über Umwege',
            'Ja, wenn es weniger als $1.000 sind',
        },
        correct = 2,
    },
    {
        question = 'Du findest einen Fehler, mit dem man Gegenstände verdoppeln kann. Was tust du?',
        answers = {
            'Ihn sofort per Ticket melden und nicht nutzen',
            'Ihn ein paar Mal testen und dann melden',
            'Ihn nur für mich nutzen',
        },
        correct = 1,
    },
    {
        question = 'Wie gründest du eine Gang?',
        answers = {
            'Ich kaufe Kleidung in einer Farbe und lege los',
            'Per Antrag mit Konzept in der Crew-App – das Team muss zustimmen',
            'Gar nicht, Gangs gibt es nicht',
        },
        correct = 2,
    },
    {
        question = 'Was ist „Cop-Baiting“ – und ist es erlaubt?',
        answers = {
            'Polizei ohne Grund provozieren, um eine Verfolgung auszulösen – verboten',
            'Mit der Polizei angeln gehen – erlaubt',
            'Die Polizei rufen – Pflicht',
        },
        correct = 1,
    },
    {
        question = 'Du hast keinen Führerschein der passenden Klasse und fährst trotzdem. Was gilt?',
        answers = {
            'Das ist egal, solange niemand zusieht',
            'Es ist eine Straftat, die im RP Folgen haben kann',
            'Ich bekomme automatisch einen Führerschein',
        },
        correct = 2,
    },
    {
        question = 'Du hast eine Schussverletzung am Bein. Wie verhältst du dich?',
        answers = {
            'Ich sprinte weiter, als wäre nichts',
            'Ich humpele und spiele die Verletzung aus, bis sie versorgt ist',
            'Ich logge aus und wieder ein',
        },
        correct = 2,
    },
    {
        question = 'Ein Teammitglied entscheidet in einer Situation gegen dich. Was tust du?',
        answers = {
            'Ich befolge die Anweisung und kläre es danach per Ticket',
            'Ich diskutiere sofort im Voice-Chat',
            'Ich verlasse den Server',
        },
        correct = 1,
    },
}
