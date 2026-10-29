Config = {}

-- Team-Recht für /startklar und /startbericht
Config.Recht = 'group.admin'

-- Resources, deren Config-Koordinaten im Rundgang erscheinen (Reihenfolge = Menü)
Config.Resources = {
    'ds_multichar', 'ds_einreise', 'ds_medical', 'ds_koerper', 'ds_karriere', 'ds_police', 'ds_vehicleshop', 'ds_zulassung',
    'ds_dokumente', 'ds_interaktion', 'ds_arbeitsamt', 'ds_mietwagen', 'ds_nahverkehr', 'ds_mechaniker', 'ds_firmen',
    'ds_handy', 'ds_immobilien', 'ds_krimi', 'ds_gangs', 'ds_alltag',
}

-- Lesbare Namen im Menü (sonst die Beschreibung aus dem Manifest)
Config.Titel = {
    ds_multichar = 'Charakterwahl (Vorschau, Standard-Spawn)',
    ds_einreise = 'Einreise (Schalter, Spawn)',
    ds_medical = 'Rettungsdienst und Krankenhäuser',
    ds_koerper = 'Krankenhaus-Empfang (Behandlung)',
    ds_karriere = 'Karriere: Empfänge',
    ds_police = 'Polizei: Reviere (Standardwerte)',
    ds_vehicleshop = 'Autohaus',
    ds_zulassung = 'Zulassungsstelle',
    ds_dokumente = 'Bürgerbüro und Fahrschule',
    ds_interaktion = 'Bankschalter',
    ds_arbeitsamt = 'Arbeitsamt: Bezirke und Depots',
    ds_mietwagen = 'Mietstationen',
    ds_nahverkehr = 'Nahverkehr: Taxi, Bus, Haltestellen',
    ds_mechaniker = 'Werkstätten, Großhandel, Notdienst',
    ds_firmen = 'Firmen: Gewerbeamt, Betriebe, Banken',
    ds_handy = 'Mobilfunkladen',
    ds_immobilien = 'Immobilien: Möbelhaus und Innenräume',
    ds_krimi = 'Kriminalität',
    ds_gangs = 'Gangs',
    ds_alltag = 'Alltag',
}

-- Ingame gesetzte Punkte (GlobalState der jeweiligen Resource). leer = noch nie gesetzt;
-- standard = Config-Pfad des Ausgangsorts (steht der Punkt noch dort, gilt er als nicht gesetzt)
Config.Ingame = {
    { state = 'ds_pd_punkte', titel = 'Polizeirevier', res = 'ds_police', befehl = 'pdpunkt' },
    { state = 'ds_zellen', titel = 'Zellen', res = 'ds_zellen', befehl = 'zellen' },
    { state = 'ds_firmen_gewerbeamt', titel = 'Gewerbeamt', res = 'ds_firmen', befehl = 'gewerbeamtsetzen', standard = 'Config.Gewerbeamt.npc.coords' },
    { state = 'ds_arbeitsamt_ort', titel = 'Arbeitsamt', res = 'ds_arbeitsamt', befehl = 'arbeitsamtsetzen', standard = 'Config.Office.npc.coords' },
    { state = 'ds_werkstatt_punkte', titel = 'Werkstätten', res = 'ds_mechaniker', befehl = 'werkstattpunkt' },
    { state = 'ds_handy_laden', titel = 'Mobilfunkladen', res = 'ds_handy', befehl = 'handyladen', standard = 'Config.Laden.npc.coords' },
    { state = 'ds_moebelhaus', titel = 'Möbelhaus', res = 'ds_immobilien', befehl = 'moebelhaus' },
    { state = 'ds_alltag_orte', titel = 'Toiletten und Duschen', res = 'ds_alltag', befehl = 'alltag' },
    { state = 'ds_krimi_orte', titel = 'Kriminalität (Geldwäscher, Hehler, Banken)', res = 'ds_krimi', befehl = 'krimi' },
    { state = 'ds_aufzuege', titel = 'Aufzüge', res = 'ds_aufzug', befehl = 'aufzug' },
    { state = 'ds_poller', titel = 'Poller', res = 'ds_poller', befehl = 'poller' },
    { state = 'ds_buehnen', titel = 'Bühnen-Mikrofone', res = 'ds_sprache', befehl = 'buehne' },
}

-- Diese Resources müssen laufen (zusätzlich zu allen in [ds])
Config.Pflicht = { 'oxmysql', 'ox_lib', 'ox_target', 'ox_inventory', 'ox_doorlock', 'qbx_core', 'pma-voice', 'Renewed-Banking', 'qbx_customs' }

---------------------------------------------------------------------------
-- Aufgaben. auto = automatische Prüfung (server/pruefungen.lua), rundgang = Punkte-Gruppen (Resource oder 'gs:<state>'),
-- befehl = Werkzeug, das der Knopf öffnet. Text kurz und als Anleitung.
---------------------------------------------------------------------------
Config.Bloecke = {
    { id = 'A', titel = 'Pflicht vor dem ersten Spieler' },
    { id = 'B', titel = 'Stadt einrichten' },
    { id = 'C', titel = 'Große Testrunde' },
}

Config.Aufgaben = {
    -- A: Pflicht
    { id = 'A1', block = 'A', titel = 'Alle Resources laufen', auto = 'resources',
        text = 'Automatisch: Jede Resource in [ds] und die Pflicht-Resources sind gestartet. Gestoppte stehen im Ergebnis; Server-Konsole beim Start nach roten Fehlern durchsehen.' },
    { id = 'A2', block = 'A', titel = 'Testmodus aus, OneSync an', auto = 'convars',
        text = 'Automatisch: ds_firmen_testmodus ist 0 (Live), OneSync ist an, Servername gesetzt.' },
    { id = 'A3', block = 'A', titel = 'Discord-Webhook eingetragen', auto = 'webhook',
        text = 'In server-data/secrets.cfg selbst eintragen (set ds_logs:webhook "…"). Die Prüfung sieht nur, ob er gesetzt ist, nie den Wert.' },
    { id = 'A4', block = 'A', titel = 'Teamränge vergeben',
        text = 'permissions.cfg: add_principal identifier.license:… group.admin (bzw. group.mod, group.support). Danach Stufen in ds_admin/config.lua (Config.Actions) prüfen. Test: Teammitglied öffnet /startklar bzw. nur die erlaubten Admin-Aktionen.' },
    { id = 'A5', block = 'A', titel = 'Erster Spawn und Charakterwahl', rundgang = { 'ds_multichar', 'ds_einreise' },
        text = 'Jeden Punkt anspringen: Steht man auf festem Boden, nicht in einer Wand? Einreise-Schalter erreichbar? Falsche Punkte mit „Problem: richtige Stelle ist hier“ melden.' },
    { id = 'A6', block = 'A', titel = 'Krankenhäuser und Rettungswache', rundgang = { 'ds_medical', 'ds_koerper' }, befehl = 'orte',
        text = 'Aufwachpunkt, Dienst, Umkleide, Lager, Material, Fuhrpark, Hubschrauber, Empfang. Verschieben geht direkt mit /orte (Knopf unten), danach Resource neu starten.' },
    { id = 'A7', block = 'A', titel = 'Polizeirevier und Zellen', rundgang = { 'gs:ds_pd_punkte', 'ds_police', 'gs:ds_zellen' }, auto = 'polizei', befehl = 'pdpunkt',
        text = 'Mit /pdpunkt Dienst, Umkleide, Waffenkammer, MDT, Empfang, Fuhrpark setzen; mit /zellen die Zellen. Automatisch: Ränge der Polizei vorhanden, Revier- und Zellenpunkte gesetzt.' },
    { id = 'A8', block = 'A', titel = 'Rangstruktur der Polizei festlegen',
        text = 'Ränge, Gehälter und Rechte in qbx_core (shared/jobs.lua, Job police) und ds_karriere (Laufbahn Polizei) gegen euer Konzept prüfen. Was ändern soll, als Problem mit Notiz melden – ich passe es an.' },
    { id = 'A9', block = 'A', titel = 'Autohaus und Zulassungsstelle', rundgang = { 'ds_vehicleshop', 'ds_zulassung' }, befehl = 'orte',
        text = 'Verkäufer, Vorschau, Auslieferung, Probefahrt, Schalter. Fahrzeug kaufen und zulassen einmal komplett durchspielen.' },
    { id = 'A10', block = 'A', titel = 'Preise ans Regelwerk anpassen',
        text = 'Rettungsdienst/Krankenhaus (ds_billing/config/shared.lua), Fahrzeugpreise (ds_vehicleshop). Gewünschte Werte als Notiz eintragen.' },
    { id = 'A11', block = 'A', titel = 'Server von außen erreichbar',
        text = 'Port 30120 TCP/UDP beim Hoster freigeben. Test: Von einem anderen Internetanschluss (z. B. Handy-Hotspot) über die Server-IP verbinden.' },

    -- B: Stadt
    { id = 'B1', block = 'B', titel = 'Kartenscan', auto = 'karte', befehl = 'kartescan',
        text = '/kartescan ausführen (dauert einige Minuten, nicht bewegen). Automatisch: ds_karte/data/karte.json ist da. Danach mit sync.sh hochladen.' },
    { id = 'B2', block = 'B', titel = 'Gewerbeamt und Firmenflächen', rundgang = { 'gs:ds_firmen_gewerbeamt', 'ds_firmen' }, auto = 'firmen', befehl = 'firmenadmin',
        text = '/gewerbeamtsetzen an einem erreichbaren Ort. /firmenadmin: Vorlagen importieren, Punkte setzen, Flächen freigeben. Automatisch: Gewerbeamt gesetzt, freigegebene Flächen gezählt.' },
    { id = 'B3', block = 'B', titel = 'Arbeitsamt und Depots', rundgang = { 'gs:ds_arbeitsamt_ort', 'ds_arbeitsamt' }, auto = 'arbeitsamt', befehl = 'arbeitsamtsetzen',
        text = '/arbeitsamtsetzen, dann jedes Depot anspringen: Ausparkplatz frei, Fahrzeug passt hin.' },
    { id = 'B4', block = 'B', titel = 'Bürgerbüro und Fahrschule', rundgang = { 'ds_dokumente' },
        text = 'Fahrschul-Strecke einmal abfahren, Startplätze für Lkw/Bus/Sattelzug: Fahrzeug passt, keine Kollision. Prüfungsfragen ans Regelwerk anpassen (Notiz).' },
    { id = 'B5', block = 'B', titel = 'Mietstationen, Taxi, Bus, Haltestellen', rundgang = { 'ds_mietwagen', 'ds_nahverkehr' },
        text = 'Jede Station anspringen: Ped steht richtig, Ausparkplätze frei, Haltestellen am Straßenrand.' },
    { id = 'B6', block = 'B', titel = 'Werkstätten und Großhandel', rundgang = { 'gs:ds_werkstatt_punkte', 'ds_mechaniker' }, auto = 'werkstatt', befehl = 'werkstattpunkt',
        text = 'Mit /werkstattpunkt Halle, Stempeluhr, Lager, Spind, Fahrzeuge, Büro-PC und Tore setzen. Großhandel-Verkäufer und Notdienst-Orte prüfen.' },
    { id = 'B7', block = 'B', titel = 'Banken, Bürgerdienste, Empfänge', rundgang = { 'ds_interaktion', 'ds_karriere' }, befehl = 'orte',
        text = 'Bankschalter (mit /orte verschiebbar) und Empfänge von Polizei, Krankenhaus, Werkstatt.' },
    { id = 'B8', block = 'B', titel = 'Mobilfunkladen und Funkmasten', rundgang = { 'gs:ds_handy_laden', 'ds_handy' }, auto = 'handy', befehl = 'handyladen',
        text = '/handyladen dort, wo der Verkäufer stehen soll. Funkmasten: auf dem Land und in Tunneln die Balken im Handy beobachten.' },
    { id = 'B9', block = 'B', titel = 'Immobilien', rundgang = { 'gs:ds_moebelhaus', 'ds_immobilien' }, auto = 'immobilien', befehl = 'immo',
        text = '/moebelhaus setzen, mit /immo erste Objekte anlegen, Ausgänge mit /immo_ausgang. Automatisch: Möbelhaus gesetzt, Objekte gezählt.' },
    { id = 'B10', block = 'B', titel = 'Alltag: Toiletten und Duschen', rundgang = { 'gs:ds_alltag_orte' }, auto = 'alltag', befehl = 'alltag',
        text = 'Mit /alltag an Stränden, Tankstellen, Parks setzen.' },
    { id = 'B11', block = 'B', titel = 'Kriminalität und Gangs (Stufe 3)', rundgang = { 'gs:ds_krimi_orte', 'ds_krimi', 'ds_gangs' }, auto = 'krimi', befehl = 'krimi',
        text = 'Erst, wenn Polizei und Rettungsdienst stehen: /krimi (Geldwäscher, Hehler, Banken, Juweliere), /gangs (Verstecke).' },

    -- C: Testrunde
    { id = 'C1', block = 'C', titel = 'Testcheckliste allgemein',
        text = 'docs/TESTCHECKLISTE.md Abschnitt für Abschnitt. Gefundene Fehler hier oder dort als Notiz.' },
    { id = 'C2', block = 'C', titel = 'Firmen O–W mit /testprotokoll', befehl = 'testprotokoll',
        text = 'Am besten auf einem Testserver (setr ds_firmen_testmodus 1). Ergebnis mit /testbericht speichern.' },
    { id = 'C3', block = 'C', titel = 'Telefon TEL1–TEL12',
        text = 'Mit 2–4 Personen: Anruf, Stumm, Lautsprecher, Halten, Anklopfen, Konferenz, Video, Funkloch.' },
    { id = 'C5', block = 'C', titel = 'Aufzüge AUF1–AUF8', befehl = 'aufzug', rundgang = { 'gs:ds_aufzuege' },
        text = 'Erst die Aufzüge der wichtigen Gebäude mit /aufzug anlegen (Rathaus, Krankenhaus, Revier, Hotels). Dann rufen, einsteigen, zu zweit fahren, Karte und Firmen-Etage testen.' },
    { id = 'C4', block = 'C', titel = 'Bericht hochladen', befehl = 'startbericht',
        text = '/startbericht schreibt ds_startklar/data/bericht.md. Dann auf dem Server: sudo ./scripts/sync.sh "Startklar-Bericht" – ich lese ihn und behebe die Fehler.' },
}
