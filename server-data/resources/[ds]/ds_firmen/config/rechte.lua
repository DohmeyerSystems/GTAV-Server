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
        { key = 'finanzen.konto', label = 'Firmenkonto in der Bank (ein-/auszahlen, überweisen)' },
    } },
    { gruppe = 'Verkauf', rechte = {
        { key = 'kasse.kassieren', label = 'Kassieren' },
        { key = 'preise.setzen', label = 'Verkaufspreise festlegen' },
    } },
    { gruppe = 'Lager & Betrieb', rechte = {
        { key = 'lager.ansehen', label = 'Lagerbestand sehen' },
        { key = 'lager.verwalten', label = 'Lager und Regal öffnen' },
        { key = 'einkauf.bestellen', label = 'Ware bestellen (Firmenkonto)' },
        { key = 'produktion.herstellen', label = 'Herstellen / Kochen' },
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

-- Rollen, mit denen neue Firmen starten (rang: höher = höher gestellt). Danach frei änderbar.
Config.RollenVorlagen = {
    standard = {
        { rang = 1, name = 'Aushilfe', lohn = 60, rechte = { 'kasse.kassieren', 'produktion.herstellen', 'lager.ansehen' } },
        { rang = 2, name = 'Mitarbeiter/in', lohn = 90, rechte = { 'kasse.kassieren', 'produktion.herstellen', 'lager.ansehen', 'lager.verwalten' } },
        { rang = 3, name = 'Schichtleitung', lohn = 120, rechte = { 'kasse.kassieren', 'produktion.herstellen', 'lager.ansehen', 'lager.verwalten', 'einkauf.bestellen',
            'preise.setzen', 'firma.oeffnen', 'personal.ansehen', 'personal.einstellen', 'personal.entlassen', 'personal.rollen' } },
        { rang = 4, name = 'Geschäftsführung', lohn = 150, alles = true, rechte = {} },
    },
    dienstleister = {
        { rang = 1, name = 'Mitarbeiter/in', lohn = 80, rechte = { 'kasse.kassieren' } },
        { rang = 2, name = 'Teamleitung', lohn = 110, rechte = { 'kasse.kassieren', 'personal.ansehen', 'personal.einstellen', 'personal.entlassen', 'personal.rollen', 'finanzen.ansehen' } },
        { rang = 3, name = 'Geschäftsführung', lohn = 150, alles = true, rechte = {} },
    },
}

Config.MaxRollen = 10
