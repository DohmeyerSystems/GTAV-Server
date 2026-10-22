Config = {}

-- Laufbahnen wie im echten Leben, auf Spielstunden verdichtet ("kompakt"):
-- Bewerbung → Einstellung als Azubi/Anwärter (Rang 0) → Prüfungen/Erfahrung → Beförderung.
--
-- Je Rang (Ziel-Rang):
--   stunden   = Dienststunden in diesem Beruf insgesamt (nur im Dienst gezählt)
--   aufgaben  = erledigte Arbeiten, z. B. { reparatur = 20 } (werden von den Job-Scripts gezählt)
--   theorie   = Name der Theorieprüfung (Config.Pruefungen), im Karriere-Tablet
--   praxis    = praktische Prüfung, abgenommen von einem Prüfer ab Rang `prueferRang` (oder Chef)
--   Mit Prüfung: Beförderung automatisch nach Bestehen. Ohne Prüfung: Chef/Personal befördert,
--   sobald die Anforderungen erfüllt sind. `nurChef` = Rang vergibt nur der Inhaber/Admin.
-- dienstImTablet = Firma ohne eigene Stempeluhr: Dienst im Karriere-Tablet an/aus
-- personalRang = ab diesem Rang darf man Bewerbungen bearbeiten und Mitarbeiter befördern (Chef immer)

local polizei = {
    personalRang = 3,
    aufgabenLabel = { festnahme = 'Festnahmen', bussgeld = 'Bußgelder/Anzeigen' },
    raenge = {
        [1] = { stunden = 10, aufgaben = { bussgeld = 5 }, theorie = 'polizeimeister', praxis = true, prueferRang = 2 },
        [2] = { stunden = 30, aufgaben = { bussgeld = 20, festnahme = 5 } },
        [3] = { stunden = 60, aufgaben = { festnahme = 15 }, theorie = 'kommissar', praxis = true, prueferRang = 3 },
        [4] = { nurChef = true },
    },
}

Config.Laufbahnen = {
    mechanic = {
        label = 'Los Santos Customs', beruf = 'Kfz-Mechatroniker/in', personalRang = 3,
        empfang = vec3(-334.3, -134.9, 38.6), -- Halle LS Customs (Stempeluhr hat eigenes [E])
        aufgabenLabel = { reparatur = 'Reparaturen', hu = 'Hauptuntersuchungen' },
        raenge = {
            [1] = { stunden = 10, aufgaben = { reparatur = 20 }, theorie = 'geselle', praxis = true, prueferRang = 3 },
            [2] = { stunden = 30, aufgaben = { reparatur = 60 } },
            [3] = { stunden = 60, aufgaben = { reparatur = 120, hu = 10 }, theorie = 'meister', praxis = true, prueferRang = 3 },
            [4] = { nurChef = true },
        },
    },
    -- empfangRevier: Empfang-Punkt aus ds_police (/pdpunkt) statt empfang
    police = { label = 'Los Santos Police Department', beruf = 'Polizeivollzugsbeamter/in', empfang = vec3(440.2, -976.0, 30.69), empfangRevier = 'empfang', personalRang = polizei.personalRang, aufgabenLabel = polizei.aufgabenLabel, raenge = polizei.raenge },
    bcso = { label = 'Blaine County Sheriff', beruf = 'Polizeivollzugsbeamter/in', personalRang = polizei.personalRang, aufgabenLabel = polizei.aufgabenLabel, raenge = polizei.raenge },
    sasp = { label = 'San Andreas State Police', beruf = 'Polizeivollzugsbeamter/in', personalRang = polizei.personalRang, aufgabenLabel = polizei.aufgabenLabel, raenge = polizei.raenge },
    ambulance = {
        label = 'Rettungsdienst Los Santos', beruf = 'Rettungsdienst / Notarzt', personalRang = 3,
        empfang = vec3(308.5, -595.3, 43.28),
        aufgabenLabel = { einsatz = 'Wiederbelebungen/Einsätze', behandlung = 'Behandlungen' },
        raenge = {
            [1] = { stunden = 10, aufgaben = { einsatz = 5 }, theorie = 'rettungssanitaeter', praxis = true, prueferRang = 2 },
            [2] = { stunden = 30, aufgaben = { einsatz = 20 }, theorie = 'notfallsanitaeter', praxis = true, prueferRang = 3 },
            [3] = { stunden = 60, aufgaben = { einsatz = 40 }, theorie = 'notarzt', praxis = true, prueferRang = 3 },
            [4] = { nurChef = true },
        },
    },
    krankenhaus = {
        label = 'Pillbox Hill Medical Center', beruf = 'MFA / Ärztin / Arzt', personalRang = 3,
        empfang = vec3(314.5, -591.5, 43.28), -- neben der Notaufnahme (ds_koerper)
        aufgabenLabel = { behandlung = 'Behandlungen', einsatz = 'Wiederbelebungen' },
        raenge = {
            [1] = { stunden = 10, aufgaben = { behandlung = 15 }, theorie = 'mfa', praxis = true, prueferRang = 2 },
            [2] = { stunden = 30, aufgaben = { behandlung = 50 }, theorie = 'approbation', praxis = true, prueferRang = 3 },
            [3] = { stunden = 60, aufgaben = { behandlung = 120 }, theorie = 'facharzt', praxis = true, prueferRang = 3 },
            [4] = { nurChef = true },
        },
    },
    taxi = { label = 'Downtown Cab Co.', beruf = 'Taxifahrer/in', personalRang = 3, aufgabenLabel = {}, dienstImTablet = true,
        raenge = { [1] = { stunden = 5 }, [2] = { stunden = 20 }, [3] = { stunden = 40 }, [4] = { nurChef = true } } },
    cardealer = { label = 'Premium Deluxe Motorsport', beruf = 'Automobilkaufmann/-frau', personalRang = 3, aufgabenLabel = {}, dienstImTablet = true,
        raenge = { [1] = { stunden = 10 }, [2] = { stunden = 25 }, [3] = { stunden = 50 }, [4] = { nurChef = true } } },
    realestate = { label = 'Dynasty 8 Immobilien', beruf = 'Immobilienkaufmann/-frau', personalRang = 3, aufgabenLabel = {}, dienstImTablet = true,
        raenge = { [1] = { stunden = 10 }, [2] = { stunden = 25 }, [3] = { stunden = 50 }, [4] = { nurChef = true } } },
}

-- Theorieprüfungen (Antworten nur serverseitig). required = so viele richtig nötig.
Config.Pruefungen = {
    geselle = { label = 'Gesellenprüfung Kfz-Mechatronik (Theorie)', required = 4, fragen = {
        { 'Woran erkennst du abgefahrene Reifen?', { 'Profiltiefe unter 1,6 mm', 'Der Reifen ist schwarz', 'Am Luftdruck' }, 1 },
        { 'Wofür ist das Motoröl da?', { 'Schmieren und Kühlen der beweglichen Teile', 'Für die Scheibenwaschanlage', 'Als Kraftstoff' }, 1 },
        { 'Was prüfst du bei quietschenden Bremsen zuerst?', { 'Belagstärke und Bremsscheiben', 'Die Hupe', 'Den Kühler' }, 1 },
        { 'Was passiert bei zu wenig Kühlmittel?', { 'Der Motor überhitzt', 'Das Auto wird schneller', 'Nichts' }, 1 },
        { 'Warum gehört ein Fahrzeug nach Reparatur zur Probefahrt?', { 'Um die Reparatur zu kontrollieren', 'Zum Spaß', 'Um Sprit zu verbrauchen' }, 1 },
    } },
    meister = { label = 'Meisterprüfung Kfz-Technik (Theorie)', required = 4, fragen = {
        { 'Welche Bauteile prüft die Hauptuntersuchung (HU)?', { 'Bremsen, Reifen, Licht, Fahrwerk, Motor, Karosserie', 'Nur den Lack', 'Nur das Radio' }, 1 },
        { 'Was gehört auf eine ordentliche Werkstattrechnung?', { 'Teile, Arbeitszeit und Preis je Position', 'Nur die Summe', 'Nichts, bar auf die Hand' }, 1 },
        { 'Wer haftet für Fehler eines Azubis in der Werkstatt?', { 'Der Betrieb bzw. der ausbildende Meister', 'Der Kunde', 'Niemand' }, 1 },
        { 'Was tust du bei einer Fehlbetankung?', { 'Motor nicht starten, Tank abpumpen', 'Einfach weiterfahren', 'Mehr vom richtigen Kraftstoff nachtanken' }, 1 },
        { 'Wie kalkulierst du einen fairen Preis?', { 'Teilepreis plus Aufschlag plus Arbeitslohn', 'So hoch wie möglich', 'Zufällig' }, 1 },
    } },
    polizeimeister = { label = 'Laufbahnprüfung mittlerer Polizeivollzugsdienst', required = 4, fragen = {
        { 'Wann darfst du eine Person festnehmen?', { 'Bei Verdacht einer Straftat oder auf frischer Tat', 'Wenn sie unfreundlich ist', 'Jederzeit' }, 1 },
        { 'Was musst du einer festgenommenen Person mitteilen?', { 'Grund der Festnahme und ihre Rechte', 'Nichts', 'Deinen Lieblingsfilm' }, 1 },
        { 'Wann ist Schusswaffengebrauch erlaubt?', { 'Nur als letztes Mittel bei Gefahr für Leib und Leben', 'Bei jeder Flucht', 'Zur Abschreckung' }, 1 },
        { 'Was gehört zu einer Verkehrskontrolle?', { 'Führerschein, Fahrzeugpapiere, Zustand von Fahrer und Fahrzeug', 'Nur das Kennzeichen', 'Nichts' }, 1 },
        { 'Was tust du an einer Unfallstelle zuerst?', { 'Absichern, Erste Hilfe, Rettungsdienst rufen', 'Bußgeld schreiben', 'Weiterfahren' }, 1 },
    } },
    kommissar = { label = 'Aufstiegsprüfung gehobener Polizeivollzugsdienst', required = 4, fragen = {
        { 'Was ist bei einer Durchsuchung zu beachten?', { 'Verhältnismäßigkeit und Protokoll', 'Alles mitnehmen', 'Keine Zeugen' }, 1 },
        { 'Wer leitet einen Einsatz mit mehreren Streifen?', { 'Der ranghöchste bzw. eingeteilte Einsatzleiter', 'Wer zuerst da ist, egal welcher Rang', 'Niemand' }, 1 },
        { 'Wozu dient ein Einsatzbericht?', { 'Nachvollziehbare Dokumentation für Akte und Gericht', 'Er ist unwichtig', 'Für die Presse' }, 1 },
        { 'Wie führst du neue Kollegen an?', { 'Erklären, vormachen, kontrollieren, Feedback geben', 'Allein losschicken', 'Gar nicht' }, 1 },
        { 'Was tust du bei Fehlverhalten eines Kollegen?', { 'Ansprechen und der Leitung melden', 'Decken', 'Ignorieren' }, 1 },
    } },
    rettungssanitaeter = { label = 'Prüfung Rettungssanitäter/in', required = 4, fragen = {
        { 'Was ist das ABCDE-Schema?', { 'Strukturierte Erstuntersuchung eines Patienten', 'Ein Funkcode', 'Ein Fahrzeugtyp' }, 1 },
        { 'Wie lautet das Verhältnis bei der Herzdruckmassage?', { '30 Kompressionen zu 2 Beatmungen', '5 zu 5', '100 zu 1' }, 1 },
        { 'Was tust du zuerst an einer Einsatzstelle?', { 'Eigenschutz und Lage erkunden', 'Sofort losrennen', 'Fotos machen' }, 1 },
        { 'Wann wird ein Notarzt nachgefordert?', { 'Bei lebensbedrohlichen Zuständen', 'Bei jedem Schnupfen', 'Nie' }, 1 },
        { 'Was gehört in ein Einsatzprotokoll?', { 'Befund, Maßnahmen, Zeiten, Übergabe', 'Nur der Name', 'Nichts' }, 1 },
    } },
    notfallsanitaeter = { label = 'Staatsexamen Notfallsanitäter/in', required = 4, fragen = {
        { 'Woran erkennst du einen Schock?', { 'Blässe, kalter Schweiß, schneller Puls', 'Rote Wangen und Hunger', 'Gute Laune' }, 1 },
        { 'Wie lagerst du einen Patienten im Schock?', { 'Flach, Beine hoch (wenn keine Verletzung dagegen spricht)', 'Sitzend', 'Kopf nach unten' }, 1 },
        { 'Was ist bei Schusswunden wichtig?', { 'Blutung stoppen, schnell transportieren', 'Abwarten', 'Kugel selbst entfernen' }, 1 },
        { 'Was tust du bei Bewusstlosigkeit mit Atmung?', { 'Stabile Seitenlage, überwachen', 'Wiederbeleben', 'Wasser ins Gesicht' }, 1 },
        { 'Wann übergibst du an den Notarzt?', { 'Bei dessen Eintreffen mit strukturierter Übergabe', 'Nie', 'Erst im Krankenhaus' }, 1 },
    } },
    notarzt = { label = 'Prüfung Zusatzbezeichnung Notfallmedizin', required = 4, fragen = {
        { 'Wer trägt am Einsatzort die medizinische Verantwortung?', { 'Der Notarzt', 'Der Fahrer', 'Die Polizei' }, 1 },
        { 'Was ist eine Triage?', { 'Einteilung vieler Verletzter nach Dringlichkeit', 'Ein Medikament', 'Ein Funkgerät' }, 1 },
        { 'Wann darf ein Patient die Behandlung ablehnen?', { 'Wenn er einwilligungsfähig ist', 'Nie', 'Immer, auch bewusstlos' }, 1 },
        { 'Was gehört zur Übergabe im Krankenhaus?', { 'Befund, Maßnahmen, Medikamente, Verlauf', 'Nur der Name', 'Nichts' }, 1 },
        { 'Wie gehst du mit Angehörigen um?', { 'Ruhig informieren, Datenschutz beachten', 'Ignorieren', 'Alles laut erzählen' }, 1 },
    } },
}

Config.Pruefungen.mfa = { label = 'Abschlussprüfung Medizinische/r Fachangestellte/r', required = 4, fragen = {
    { 'Wie versorgst du eine blutende Schnittwunde?', { 'Druck ausüben, Verband anlegen', 'Abwarten', 'Mit Wasser ausspülen und offen lassen' }, 1 },
    { 'Was machst du mit einer Prellung?', { 'Kühlen und hochlagern', 'Wärmen und massieren', 'Nichts' }, 1 },
    { 'Wann rufst du sofort den Arzt dazu?', { 'Bei Schussverletzung, Bruch, starker Blutung', 'Bei jedem Kratzer', 'Nie' }, 1 },
    { 'Was ist bei Medikamenten wichtig?', { 'Nur nach ärztlicher Anordnung, dokumentieren', 'Je mehr, desto besser', 'Einfach ausgeben' }, 1 },
    { 'Was gehört zur Hygiene?', { 'Handschuhe, Desinfektion, saubere Instrumente', 'Nichts besonderes', 'Nur Händewaschen nach Feierabend' }, 1 },
} }
Config.Pruefungen.approbation = { label = 'Staatsexamen Medizin (Approbation)', required = 4, fragen = {
    { 'Wie behandelst du einen Knochenbruch?', { 'Röntgen, reponieren, Gips', 'Massieren', 'Nichts, heilt von selbst' }, 1 },
    { 'Was ist bei einer Schussverletzung vorrangig?', { 'Blutung stillen, Kreislauf stabilisieren, OP', 'Röntgen des Kopfes', 'Pflaster drauf' }, 1 },
    { 'Ab welchem Blutverlust droht ein Schock?', { 'Ab etwa einem Drittel des Blutvolumens', 'Nie', 'Ab einem Tropfen' }, 1 },
    { 'Was gehört zur Aufklärung vor einer OP?', { 'Risiken, Ablauf, Einwilligung des Patienten', 'Nichts', 'Nur der Preis' }, 1 },
    { 'Was ist die ärztliche Schweigepflicht?', { 'Patientendaten nicht an Unbefugte weitergeben', 'Nicht reden während der OP', 'Gibt es nicht' }, 1 },
} }
Config.Pruefungen.facharzt = { label = 'Facharztprüfung', required = 4, fragen = {
    { 'Wie organisierst du einen Massenanfall von Verletzten?', { 'Triage, Kräfte einteilen, dokumentieren', 'Wer zuerst kommt', 'Alle gleichzeitig operieren' }, 1 },
    { 'Wie leitest du Assistenzärzte an?', { 'Erklären, überwachen, Verantwortung tragen', 'Allein lassen', 'Gar nicht' }, 1 },
    { 'Wann ist eine stationäre Aufnahme nötig?', { 'Bei Überwachungsbedarf nach schwerer Verletzung/OP', 'Nie', 'Bei jedem Pflaster' }, 1 },
    { 'Was tust du bei einem Behandlungsfehler?', { 'Offen ansprechen, dokumentieren, melden', 'Vertuschen', 'Patient wegschicken' }, 1 },
    { 'Was zählt bei der Übergabe an die nächste Schicht?', { 'Befunde, Therapie, offene Punkte', 'Nur Namen', 'Nichts' }, 1 },
} }

Config.Pruefung = { cooldown = 600 } -- Sekunden bis zum nächsten Versuch
Config.Bewerbung = { maxOffen = 3, minLaenge = 40, maxLaenge = 1500 }
Config.Befehl = 'karriere'
