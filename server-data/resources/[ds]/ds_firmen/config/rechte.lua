-- Rechtekatalog (serverseitig geprüft). Inhaber und Rollen mit „alles“ haben jedes Recht.
-- Neue Rechte kommen mit den jeweiligen Phasen dazu (Finanzen/Aufträge, Lager, …).
Config.RechteKatalog = {
    { gruppe = 'Firma', rechte = {
        { key = 'firma.profil', label = 'Profil bearbeiten (Beschreibung, Farbe, Öffnungszeiten)' },
        { key = 'firma.oeffnen', label = 'Öffnen / schließen' },
    } },
    { gruppe = 'Personal', rechte = {
        { key = 'personal.ansehen', label = 'Personal ansehen' },
        { key = 'personal.einstellen', label = 'Einstellen' },
        { key = 'personal.entlassen', label = 'Entlassen (nur niedrigere Rollen)' },
        { key = 'personal.rollen', label = 'Rollen zuweisen (nur niedrigere Rollen)' },
        { key = 'personal.rollenbearbeiten', label = 'Rollen anlegen und bearbeiten' },
    } },
    { gruppe = 'Finanzen', rechte = {
        { key = 'finanzen.ansehen', label = 'Kontostand und Kennzahlen sehen' },
        { key = 'finanzen.konto', label = 'Firmenkonto in der Bank (Zugang in Renewed-Banking)' },
        { key = 'finanzen.einzahlen', label = 'Privatgeld aufs Firmenkonto einzahlen' },
        { key = 'finanzen.auszahlen', label = 'Vom Firmenkonto auszahlen (Tageslimit der Rolle)' },
        { key = 'finanzen.ueberweisen', label = 'Überweisen an Personen/Firmen (Tageslimit der Rolle)' },
        { key = 'finanzen.kredit', label = 'Kredite beantragen und tilgen (Tageslimit der Rolle)' },
    } },
    { gruppe = 'Kunden & Aufträge', rechte = {
        { key = 'kunden.ansehen', label = 'Kunden und Lieferanten sehen' },
        { key = 'kunden.verwalten', label = 'Kunden und Lieferanten anlegen/bearbeiten' },
        { key = 'angebote.erstellen', label = 'Angebote erstellen und senden' },
        { key = 'angebote.freigeben', label = 'Annahme/Ablehnung von Angeboten erfassen' },
        { key = 'auftraege.ansehen', label = 'Alle Aufträge sehen (sonst nur eigene)' },
        { key = 'auftraege.erstellen', label = 'Aufträge anlegen und stornieren' },
        { key = 'auftraege.zuweisen', label = 'Aufträge zuweisen und fremde bearbeiten' },
        { key = 'auftraege.bearbeiten', label = 'Eigene Aufträge bearbeiten (Status, Notiz)' },
        { key = 'auftraege.abschliessen', label = 'Aufträge abnehmen und abschließen' },
        { key = 'npc.annehmen', label = 'Kundenanfragen aus der Stadt (NPC) annehmen und zuteilen' },
    } },
    { gruppe = 'Rechnungen', rechte = {
        { key = 'rechnungen.ansehen', label = 'Rechnungen sehen (Ausgang und Eingang)' },
        { key = 'rechnungen.erstellen', label = 'Rechnungen stellen' },
        { key = 'rechnungen.stornieren', label = 'Offene Rechnungen stornieren' },
        { key = 'rechnungen.bezahlen', label = 'Eingangsrechnungen vom Firmenkonto bezahlen (Tageslimit)' },
    } },
    { gruppe = 'Verkauf', rechte = {
        { key = 'kasse.kassieren', label = 'Kassieren' },
        { key = 'preise.setzen', label = 'Verkaufspreise festlegen' },
    } },
    { gruppe = 'Lager & Betrieb', rechte = {
        { key = 'lager.ansehen', label = 'Lagerbestand sehen' },
        { key = 'lager.verwalten', label = 'Lager und Regal öffnen, einräumen, Artikel pflegen' },
        { key = 'lager.entnehmen', label = 'Ware aus Lager und Regal entnehmen' },
        { key = 'lager.inventur', label = 'Inventur durchführen' },
        { key = 'einkauf.bestellen', label = 'Ware bestellen (Großhandel und andere Firmen, Firmenkonto)' },
        { key = 'bestellungen.bearbeiten', label = 'Bestellungen anderer Firmen annehmen und liefern' },
        { key = 'vertraege.verwalten', label = 'Lieferverträge anbieten, annehmen und kündigen' },
        { key = 'produktion.herstellen', label = 'Herstellen / Kochen' },
    } },
    { gruppe = 'Gastronomie', rechte = {
        { key = 'gastro.bedienen', label = 'Gäste bedienen: Bestellung aufnehmen, servieren, abrechnen' },
        { key = 'gastro.kueche', label = 'Küche: Bons zubereiten und fertig melden' },
    } },
    { gruppe = 'Logistik', rechte = {
        { key = 'logistik.disponieren', label = 'Frachtaufträge annehmen, ablehnen und Fahrern zuweisen' },
        { key = 'logistik.fahren', label = 'Fracht abholen und zustellen' },
    } },
    { gruppe = 'Immobilien', rechte = {
        { key = 'immobilien.arbeiten', label = 'In der übernommenen Immobilienagentur als Makler arbeiten (Dienst an der Stempeluhr)' },
    } },
    { gruppe = 'Werkstatt', rechte = {
        { key = 'werkstatt.arbeiten', label = 'In übernommenen Werkstätten arbeiten (Dienst an der Stempeluhr)' },
    } },
    { gruppe = 'Betrieb', rechte = {
        { key = 'standorte.verwalten', label = 'Filialen kaufen und zurückgeben' },
        { key = 'betriebe.verwalten', label = 'Betriebe der Stadt übernehmen und zurückgeben (z. B. LS Customs)' },
        { key = 'fuhrpark.nutzen', label = 'Firmenfahrzeuge nutzen (Schlüssel beim Ausparken)' },
        { key = 'fuhrpark.verwalten', label = 'Fuhrpark verwalten (kaufen, zuweisen, Schlüssel)' },
    } },
}

-- Alte Rechte (bis Phase 2) → neue Rechte (Migration der Ränge)
Config.RechteAlt = {
    kasse = { 'kasse.kassieren' },
    lager = { 'lager.ansehen', 'lager.verwalten' },
    produktion = { 'produktion.herstellen' },
    einkauf = { 'einkauf.bestellen' },
    preise = { 'preise.setzen', 'firma.oeffnen' },
    personal = { 'personal.ansehen', 'personal.einstellen', 'personal.entlassen', 'personal.rollen' },
    finanzen = { 'finanzen.ansehen', 'finanzen.konto' },
}

-- Neue Rechte für bestehende Rollen, je Migration (wer links hat, bekommt rechts dazu).
-- Einmalig beim Datenbank-Update; danach im Büro-PC frei änderbar.
Config.RechteErgaenzung = {
    -- Migration 4 (Phase 4)
    [4] = {
        ['finanzen.ansehen'] = { 'rechnungen.ansehen' },
        ['finanzen.konto'] = { 'finanzen.einzahlen', 'finanzen.auszahlen', 'finanzen.ueberweisen', 'rechnungen.bezahlen', 'rechnungen.stornieren' },
        ['kasse.kassieren'] = { 'finanzen.einzahlen', 'kunden.ansehen', 'auftraege.bearbeiten', 'rechnungen.erstellen' },
        ['personal.einstellen'] = { 'kunden.verwalten', 'angebote.erstellen', 'angebote.freigeben', 'auftraege.ansehen', 'auftraege.erstellen',
            'auftraege.zuweisen', 'auftraege.abschliessen', 'rechnungen.ansehen' },
    },
    -- Migration 9 (Phase 5): wer heute Lager öffnen darf, darf weiter entnehmen
    [9] = {
        ['lager.verwalten'] = { 'lager.entnehmen', 'lager.inventur', 'bestellungen.bearbeiten' },
        ['kasse.kassieren'] = { 'fuhrpark.nutzen' },
        ['personal.einstellen'] = { 'fuhrpark.nutzen', 'fuhrpark.verwalten' },
    },
    -- Migration 12 (Phase 6): Gastronomie und Logistik
    [12] = {
        ['kasse.kassieren'] = { 'gastro.bedienen' },
        ['produktion.herstellen'] = { 'gastro.kueche' },
        ['fuhrpark.nutzen'] = { 'logistik.fahren' },
        ['personal.einstellen'] = { 'logistik.disponieren' },
    },
    -- Migration 15 (Phase 8): Lieferverträge
    [15] = {
        ['einkauf.bestellen'] = { 'vertraege.verwalten' },
        ['bestellungen.bearbeiten'] = { 'vertraege.verwalten' },
    },
    -- Migration 14 (Phase 7): Kundenanfragen (NPC)
    [14] = {
        ['auftraege.zuweisen'] = { 'npc.annehmen' },
        ['logistik.disponieren'] = { 'npc.annehmen' },
    },
    -- Migration 13 (Phase 6b): Betriebsübernahme
    [13] = {
        ['standorte.verwalten'] = { 'betriebe.verwalten' },
        ['produktion.herstellen'] = { 'werkstatt.arbeiten' },
    },
}

-- Rollen, mit denen neue Firmen starten (rang: höher = höher gestellt). Danach frei änderbar.
-- Löhne je 10 Min. im Dienst vom Firmenkonto (Phase 10 kalibriert: Mitarbeiter/in 180 = 1.080 $/h, tests/wirtschaft.py).
-- Gilt nur für neu gegründete Firmen – bestehende behalten ihre Rollen, die Inhaber passen Löhne selbst an.
Config.RollenVorlagen = {
    standard = {
        { rang = 1, name = 'Aushilfe', lohn = 120, rechte = { 'kasse.kassieren', 'produktion.herstellen', 'lager.ansehen', 'gastro.bedienen', 'gastro.kueche' } },
        { rang = 2, name = 'Mitarbeiter/in', lohn = 180, rechte = { 'kasse.kassieren', 'produktion.herstellen', 'lager.ansehen', 'lager.verwalten', 'lager.entnehmen',
            'kunden.ansehen', 'auftraege.bearbeiten', 'rechnungen.erstellen', 'fuhrpark.nutzen', 'gastro.bedienen', 'gastro.kueche', 'logistik.fahren' } },
        { rang = 3, name = 'Schichtleitung', lohn = 240, limit = 2000, rechte = { 'kasse.kassieren', 'produktion.herstellen', 'lager.ansehen', 'lager.verwalten', 'einkauf.bestellen',
            'preise.setzen', 'firma.oeffnen', 'personal.ansehen', 'personal.einstellen', 'personal.entlassen', 'personal.rollen',
            'finanzen.ansehen', 'finanzen.einzahlen', 'kunden.ansehen', 'kunden.verwalten', 'angebote.erstellen', 'auftraege.ansehen', 'auftraege.erstellen',
            'auftraege.zuweisen', 'auftraege.bearbeiten', 'auftraege.abschliessen', 'rechnungen.ansehen', 'rechnungen.erstellen',
            'lager.entnehmen', 'lager.inventur', 'bestellungen.bearbeiten', 'fuhrpark.nutzen', 'fuhrpark.verwalten',
            'gastro.bedienen', 'gastro.kueche', 'logistik.fahren', 'logistik.disponieren', 'npc.annehmen' } },
        { rang = 4, name = 'Geschäftsführung', lohn = 300, alles = true, rechte = {} },
    },
    dienstleister = {
        { rang = 1, name = 'Mitarbeiter/in', lohn = 180, rechte = { 'kasse.kassieren', 'kunden.ansehen', 'auftraege.bearbeiten', 'rechnungen.erstellen', 'fuhrpark.nutzen', 'logistik.fahren' } },
        { rang = 2, name = 'Teamleitung', lohn = 240, limit = 2000, rechte = { 'kasse.kassieren', 'personal.ansehen', 'personal.einstellen', 'personal.entlassen', 'personal.rollen', 'finanzen.ansehen',
            'finanzen.einzahlen', 'kunden.ansehen', 'kunden.verwalten', 'angebote.erstellen', 'angebote.freigeben', 'auftraege.ansehen', 'auftraege.erstellen',
            'auftraege.zuweisen', 'auftraege.bearbeiten', 'auftraege.abschliessen', 'rechnungen.ansehen', 'rechnungen.erstellen',
            'lager.ansehen', 'lager.verwalten', 'lager.entnehmen', 'fuhrpark.nutzen', 'fuhrpark.verwalten', 'logistik.fahren', 'logistik.disponieren', 'npc.annehmen' } },
        { rang = 3, name = 'Geschäftsführung', lohn = 300, alles = true, rechte = {} },
    },
    -- Immobilienmakler: grad = Qbox-Rang im Job realestate (höchstens Teamleitung)
    makler = {
        { rang = 1, name = 'Auszubildende/r', lohn = 120, grad = 0, rechte = { 'immobilien.arbeiten', 'kunden.ansehen' } },
        { rang = 2, name = 'Makler/in', lohn = 160, grad = 1, rechte = { 'immobilien.arbeiten', 'kunden.ansehen', 'kunden.verwalten', 'angebote.erstellen', 'rechnungen.erstellen', 'fuhrpark.nutzen' } },
        { rang = 3, name = 'Senior-Makler/in', lohn = 200, grad = 2, limit = 2000, rechte = { 'immobilien.arbeiten', 'kunden.ansehen', 'kunden.verwalten', 'angebote.erstellen', 'angebote.freigeben',
            'rechnungen.ansehen', 'rechnungen.erstellen', 'fuhrpark.nutzen', 'finanzen.ansehen' } },
        { rang = 4, name = 'Teamleitung', lohn = 240, grad = 3, limit = 5000, rechte = { 'immobilien.arbeiten', 'kunden.ansehen', 'kunden.verwalten', 'angebote.erstellen', 'angebote.freigeben',
            'rechnungen.ansehen', 'rechnungen.erstellen', 'fuhrpark.nutzen', 'fuhrpark.verwalten', 'finanzen.ansehen', 'finanzen.einzahlen',
            'personal.ansehen', 'personal.einstellen', 'personal.entlassen', 'personal.rollen' } },
        { rang = 5, name = 'Geschäftsführung', lohn = 300, alles = true, rechte = {} },
    },
    -- Kfz-Werkstatt: grad = Qbox-Rang im übernommenen Betrieb (config/betriebe.lua, höchstens Meister/in)
    werkstatt = {
        { rang = 1, name = 'Auszubildende/r', lohn = 110, grad = 0, rechte = { 'werkstatt.arbeiten', 'lager.ansehen', 'kunden.ansehen', 'auftraege.bearbeiten' } },
        { rang = 2, name = 'Mechaniker/in', lohn = 150, grad = 1, rechte = { 'werkstatt.arbeiten', 'lager.ansehen', 'lager.verwalten', 'lager.entnehmen', 'kunden.ansehen',
            'auftraege.bearbeiten', 'rechnungen.erstellen', 'fuhrpark.nutzen', 'kasse.kassieren' } },
        { rang = 3, name = 'Meister/in', lohn = 190, grad = 3, limit = 3000, rechte = { 'werkstatt.arbeiten', 'lager.ansehen', 'lager.verwalten', 'lager.entnehmen', 'lager.inventur',
            'einkauf.bestellen', 'kunden.ansehen', 'kunden.verwalten', 'angebote.erstellen', 'auftraege.ansehen', 'auftraege.erstellen', 'auftraege.zuweisen',
            'auftraege.bearbeiten', 'auftraege.abschliessen', 'rechnungen.ansehen', 'rechnungen.erstellen', 'fuhrpark.nutzen', 'fuhrpark.verwalten',
            'personal.ansehen', 'personal.einstellen', 'personal.entlassen', 'personal.rollen', 'finanzen.ansehen', 'finanzen.einzahlen', 'kasse.kassieren', 'npc.annehmen' } },
        { rang = 4, name = 'Werkstattleitung', lohn = 220, alles = true, rechte = {} },
    },
}

Config.MaxRollen = 10
Config.LimitStandard = 5000   -- Tageslimit für Auszahlung/Überweisung/Eingangsrechnungen je Rolle (Inhaber: unbegrenzt)
Config.LimitMax = 1000000
