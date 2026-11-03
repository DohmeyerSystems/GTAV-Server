-- Branchen (Registry). Eine neue Branche = neuer Eintrag hier (später je Datei). Der Core prüft nur die Felder.
--   sitz          erlaubte Sitzarten: 'standort' (Gewerbefläche), 'immobilie' (ds_immobilien), 'keiner' (Business-Center)
--   standortTyp   welche Gewerbeflächen (Config.Typen) passen, wenn sitz 'standort' erlaubt ist
--   gruendung     kosten = Gründungsgebühr (Staatskasse), startkapital = mind. Einzahlung aufs Firmenkonto bei Gründung
--   rollen        Rollen-Vorlage (Config.RollenVorlagen)
--   limits        mitarbeiter (ohne Inhaber), standorte (Gewerbeflächen insgesamt inkl. Hauptsitz)
--   module        Zusatzbereiche: 'gastro' (Speisekarte, Bons, Küche), 'logistik' (Frachtaufträge zwischen Firmen),
--                 'werkstatt' (Betriebe der Stadt übernehmen: LS Customs, config/betriebe.lua)
Config.Branchen = {}

local function B(def)
    def.gruendung = def.gruendung or { kosten = 250, startkapital = 0 }
    def.limits = def.limits or {}
    def.limits.mitarbeiter = def.limits.mitarbeiter or 25
    def.limits.standorte = def.limits.standorte or 3
    def.rollen = def.rollen or 'standard'
    def.module = def.module or {}
    Config.Branchen[def.key] = def
end

-- Gastronomie & Handel (brauchen eine Gewerbefläche)
B({ key = 'laden', label = 'Laden / Supermarkt', gruppe = 'Gastronomie & Handel', sitz = { 'standort' }, standortTyp = 'laden', beschreibung = 'Verkauf aus dem Regal, Großhandel, Kasse.' })
B({ key = 'imbiss', label = 'Imbiss / Restaurant', gruppe = 'Gastronomie & Handel', sitz = { 'standort' }, standortTyp = 'imbiss', module = { 'gastro' },
    beschreibung = 'Speisekarte, Kellner und Küche, Koch-Minispiel, Selbstbedienung, Kasse.' })
B({ key = 'cafe', label = 'Café', gruppe = 'Gastronomie & Handel', sitz = { 'standort' }, standortTyp = 'cafe', module = { 'gastro' } })
B({ key = 'bar', label = 'Bar / Club', gruppe = 'Gastronomie & Handel', sitz = { 'standort' }, standortTyp = 'bar', module = { 'gastro' } })
B({ key = 'baeckerei', label = 'Bäckerei', gruppe = 'Gastronomie & Handel', sitz = { 'standort' }, standortTyp = 'baeckerei' })
B({ key = 'elektronik', label = 'Elektronik / Handyladen', gruppe = 'Gastronomie & Handel', sitz = { 'standort' }, standortTyp = 'elektronik' })

-- Produktion
B({ key = 'brauerei', label = 'Brauerei', gruppe = 'Industrie & Produktion', sitz = { 'standort' }, standortTyp = 'brauerei' })
B({ key = 'weingut', label = 'Weingut', gruppe = 'Industrie & Produktion', sitz = { 'standort' }, standortTyp = 'weingut' })
-- Phase 8: Rohstoffe (Anfang der Lieferkette)
B({ key = 'farm', label = 'Landwirtschaft / Hof', gruppe = 'Industrie & Produktion', sitz = { 'standort' }, standortTyp = 'farm',
    beschreibung = 'Baut Getreide, Hopfen, Trauben, Gemüse an und hält Kühe und Hühner – Rohstoffe für Mühlen, Brauereien, Weingüter und Gastronomie.' })
B({ key = 'muehle', label = 'Mühle / Mälzerei', gruppe = 'Industrie & Produktion', sitz = { 'standort' }, standortTyp = 'muehle',
    beschreibung = 'Macht aus Getreide Mehl und Malz für Bäckereien und Brauereien.' })

-- Dienstleistungen (auch ohne Gewerbefläche möglich)
local DL = { 'standort', 'immobilie', 'keiner' }
B({ key = 'dienstleister', label = 'Dienstleister (allgemein)', gruppe = 'Dienstleistungen', sitz = DL, standortTyp = 'dienstleister', rollen = 'dienstleister' })
B({ key = 'kurier', label = 'Kurierdienst', gruppe = 'Dienstleistungen', sitz = DL, standortTyp = 'dienstleister', rollen = 'dienstleister', module = { 'logistik' },
    beschreibung = 'Frachtaufträge anderer Firmen: Kisten abholen und zustellen.' })
B({ key = 'spedition', label = 'Spedition / Logistik', gruppe = 'Dienstleistungen', sitz = DL, standortTyp = 'dienstleister', rollen = 'dienstleister', module = { 'logistik' },
    beschreibung = 'Warentransport zwischen Firmen mit dem eigenen Fuhrpark.' })
B({ key = 'werkstatt', label = 'Kfz-Werkstatt', gruppe = 'Dienstleistungen', sitz = DL, standortTyp = 'dienstleister', rollen = 'werkstatt', module = { 'werkstatt' },
    beschreibung = 'Übernimmt eine Werkstatt der Stadt (LS Customs): Reparaturen, Tuning, Pannenhilfe, Teilelager – über das Firmenkonto.' })
B({ key = 'immobilien', label = 'Immobilienmakler', gruppe = 'Dienstleistungen', sitz = DL, standortTyp = 'dienstleister', rollen = 'makler', module = { 'immobilien' },
    beschreibung = 'Übernimmt die Immobilienagentur der Stadt: Courtage und Vermittlungsgebühren aufs Firmenkonto, Provision für die Makler (ds_immobilien).' })
B({ key = 'sicherheit', label = 'Sicherheitsunternehmen', gruppe = 'Dienstleistungen', sitz = DL, standortTyp = 'dienstleister', rollen = 'dienstleister' })
B({ key = 'event', label = 'Eventmanagement', gruppe = 'Dienstleistungen', sitz = DL, standortTyp = 'dienstleister', rollen = 'dienstleister' })
B({ key = 'werbung', label = 'Werbe- und Medienagentur', gruppe = 'Dienstleistungen', sitz = DL, standortTyp = 'dienstleister', rollen = 'dienstleister' })
B({ key = 'foto', label = 'Fotograf / Fotostudio', gruppe = 'Dienstleistungen', sitz = DL, standortTyp = 'dienstleister', rollen = 'dienstleister' })
B({ key = 'reinigung', label = 'Gebäudereinigung / Hausmeisterservice', gruppe = 'Dienstleistungen', sitz = DL, standortTyp = 'dienstleister', rollen = 'dienstleister' })
B({ key = 'it', label = 'IT-Dienstleister', gruppe = 'Dienstleistungen', sitz = DL, standortTyp = 'dienstleister', rollen = 'dienstleister' })

-- Firmen ohne Gewerbefläche nutzen den Büro-PC im Business-Center (Gewerbeamt): Tagespass vom Firmenkonto
Config.BusinessCenter = { gebuehr = 50, stunden = 24 }

-- Mitgliedschaften je Charakter (Inhaber + Mitarbeiter zusammen) und eigene Firmen je Charakter
Config.MaxMitgliedschaften = 3
Config.MaxFirmenProInhaber = 2

-- Profil: auswählbare Farben und Symbole (Symbolnamen = Font-Awesome-Namen ohne „fa-“; die NUI zeichnet eigene SVGs dazu)
Config.Profil = {
    farben = { '#ff7a45', '#3ddc97', '#6aa8ff', '#ffc145', '#ff6b78', '#b48cff', '#2fd3c6', '#eef1f6' },
    icons = { 'gebaeude', 'laden', 'essen', 'kaffee', 'werkzeug', 'lkw', 'schild', 'kamera', 'stern', 'blatt' },
}
