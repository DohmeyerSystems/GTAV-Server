Config = {}

-- Allgemein
Config.AdminAce = 'ds.admin.admin'      -- Standorte anlegen/bearbeiten, Firmen entziehen
Config.Gewerbeanmeldung = 250           -- Gebühr beim Kauf (Staatskasse)
Config.Staatskonto = 'staat'
Config.Umsatzsteuer = 0.10              -- Anteil jedes Verkaufs (Regal, Kasse) an die Staatskasse
Config.PachtIntervallTage = 7           -- Wochenpacht/Gewerbesteuer vom Firmenkonto
Config.Insolvenz = 4                    -- so viele offene Wochen → Firma geht an die Stadt zurück
Config.RueckkaufStadt = 0.5             -- Verkauf an die Stadt: Anteil vom Kaufpreis
Config.Lohn = { intervallMin = 10, dienstradius = 150.0, -- Lohn je Rolle alle X Min. im Dienst (vom Firmenkonto)
    inhaberMax = 650 }                                        -- Geschäftsführergehalt des Inhabers (selbst festgelegt, nur im Dienst, auch während des Gründungskredits)
Config.Wartung = {                      -- Aufräumen (Phase 9), läuft alle X Stunden und beim Start
    intervallStunden = 6,
    npcTage = 30,                       -- erledigte/abgelaufene Kundenaufträge so lange behalten (Verlauf im Tablet: 3 Tage)
    topfWochen = 8,                     -- Wochen-Topf der Kundenaufträge (Obergrenze neues Geld) so lange behalten
}
Config.MaxLohn = 1000                   -- höchster Lohn je Intervall, den eine Rolle haben kann
Config.Lager = { slots = 80, gewicht = 1000000 }
Config.Regal = { slots = 40, gewicht = 400000 }
Config.GarageStellplaetze = 4
Config.LieferungAufschlag = 0.05        -- Großhandel: Liefergebühr (Anteil), mind. $25
Config.LieferungMin = 25

-- Gewerbeamt (Rathaus Rockford Hills, neben dem Arbeitsamt). Koordinaten ingame prüfen.
Config.Gewerbeamt = {
    label = 'Gewerbeamt',
    npc = { model = 'a_m_y_business_03', coords = vec4(-547.6, -202.6, 38.22, 210.0) },
    blip = { sprite = 498, color = 5 },
}

-- Bis Version 1: Rechte je Rang. Nur noch für die Migration (alte Ränge → Rollen, config/rechte.lua: RechteAlt).
Config.Rechte = {
    { key = 'kasse', label = 'Kassieren' },
    { key = 'lager', label = 'Lager & Regal' },
    { key = 'produktion', label = 'Herstellen' },
    { key = 'einkauf', label = 'Ware bestellen (Firmenkonto)' },
    { key = 'preise', label = 'Preise festlegen, öffnen/schließen' },
    { key = 'personal', label = 'Personal einstellen/entlassen' },
    { key = 'finanzen', label = 'Firmenkonto (Bank)' },
}

-- Bis Version 1: Start-Ränge. Nur noch für die Migration von Firmen ohne gespeicherte Ränge (neue Firmen: Config.RollenVorlagen).
Config.StandardRaenge = {
    { name = 'Aushilfe', lohn = 60, rechte = { kasse = true, produktion = true } },
    { name = 'Mitarbeiter/in', lohn = 90, rechte = { kasse = true, lager = true, produktion = true } },
    { name = 'Schichtleitung', lohn = 120, rechte = { kasse = true, lager = true, produktion = true, einkauf = true, preise = true, personal = true } },
}

---------------------------------------------------------------------------
-- Firmentypen
-- regal = Selbstbedienung/Verkauf am Tresen; station = Herstellungsplatz; garage = Firmenparkplatz
-- preis/pacht = Standardwerte für neue Standorte
---------------------------------------------------------------------------
Config.Typen = {
    laden = { label = 'Laden', regal = true, katalog = 'laden', preis = 60000, pacht = 750, blip = { sprite = 52, color = 2 } },
    imbiss = { label = 'Imbiss / Restaurant', regal = true, station = 'Küche', rezepte = 'imbiss', katalog = 'imbiss', preis = 90000, pacht = 1200, blip = { sprite = 106, color = 47 } },
    cafe = { label = 'Café', regal = true, station = 'Theke', rezepte = 'cafe', katalog = 'cafe', preis = 70000, pacht = 900, blip = { sprite = 214, color = 21 } },
    bar = { label = 'Bar / Club', regal = true, station = 'Zapfanlage', rezepte = 'bar', katalog = 'bar', preis = 120000, pacht = 1500, blip = { sprite = 93, color = 27 } },
    baeckerei = { label = 'Bäckerei', regal = true, station = 'Backstube', rezepte = 'baeckerei', katalog = 'baeckerei', preis = 80000, pacht = 1000, blip = { sprite = 106, color = 44 } },
    brauerei = { label = 'Brauerei', regal = true, station = 'Sudhaus', rezepte = 'brauerei', katalog = 'brauerei', preis = 110000, pacht = 1300, blip = { sprite = 93, color = 46 } },
    weingut = { label = 'Weingut', regal = true, station = 'Kelterei', rezepte = 'weingut', katalog = 'weingut', preis = 100000, pacht = 1100, blip = { sprite = 85, color = 27 } },
    -- Phase 8: Rohstoffe für die Lieferkette (Hof → Mühle → Bäckerei/Brauerei; Hof → Weingut, Gastro)
    farm = { label = 'Landwirtschaft / Hof', regal = true, station = 'Hof', rezepte = 'farm', katalog = 'farm', preis = 70000, pacht = 800, blip = { sprite = 85, color = 2 } },
    muehle = { label = 'Mühle / Mälzerei', regal = true, station = 'Mahlwerk', rezepte = 'muehle', katalog = 'muehle', preis = 65000, pacht = 750, blip = { sprite = 478, color = 5 } },
    elektronik = { label = 'Elektronik / Handyladen', regal = true, katalog = 'elektronik', preis = 75000, pacht = 950, blip = { sprite = 521, color = 3 } },
    dienstleister = { label = 'Dienstleister', regal = false, garage = true, preis = 40000, pacht = 600, blip = { sprite = 475, color = 3 } },
}

---------------------------------------------------------------------------
-- NPC-Läden, die Spieler übernehmen können (ox_inventory data/shops.lua: Typ + Standort-Nr.).
-- Werden beim ersten Start automatisch als Standort angelegt (Theke = Verkäufer).
---------------------------------------------------------------------------
Config.Laeden = {
    { shop = 'General', id = 1, name = '24/7 Strawberry', theke = vec3(24.47, -1346.62, 29.5) },
    { shop = 'General', id = 2, name = '24/7 Chumash', theke = vec3(-3039.54, 584.38, 7.91) },
    { shop = 'General', id = 3, name = '24/7 Banham Canyon', theke = vec3(-3242.97, 1000.01, 12.83) },
    { shop = 'General', id = 4, name = '24/7 Paleto Bay', theke = vec3(1728.07, 6415.63, 35.04) },
    { shop = 'General', id = 5, name = '24/7 Grapeseed', theke = vec3(1697.6, 4922.9, 42.06) },
    { shop = 'General', id = 6, name = '24/7 Sandy Shores', theke = vec3(1959.82, 3740.48, 32.34) },
    { shop = 'General', id = 7, name = '24/7 Route 68', theke = vec3(549.13, 2670.85, 42.16) },
    { shop = 'General', id = 8, name = '24/7 Senora Freeway', theke = vec3(2677.47, 3279.76, 55.24) },
    { shop = 'General', id = 9, name = '24/7 Palomino Freeway', theke = vec3(2556.66, 380.84, 108.62) },
    { shop = 'General', id = 10, name = '24/7 Vinewood', theke = vec3(372.66, 326.98, 103.57) },
    { shop = 'Liquor', id = 1, name = 'Getränkemarkt Murrieta Heights', theke = vec3(1134.2, -983.26, 46.41) },
    { shop = 'Liquor', id = 2, name = 'Getränkemarkt Vespucci', theke = vec3(-1221.58, -908.15, 12.33) },
    { shop = 'Liquor', id = 3, name = 'Getränkemarkt Morningwood', theke = vec3(-1486.59, -377.68, 40.16) },
    { shop = 'Liquor', id = 4, name = 'Getränkemarkt Chumash', theke = vec3(-2966.39, 391.42, 15.04) },
    { shop = 'Liquor', id = 5, name = 'Getränkemarkt Route 68', theke = vec3(1165.32, 2710.79, 38.15) },
    { shop = 'Liquor', id = 6, name = 'Getränkemarkt Sandy Shores', theke = vec3(1392.6, 3606.4, 34.98) },
    { shop = 'YouTool', id = 1, name = 'YouTool Senora', theke = vec3(2747.71, 3472.85, 55.67) },
}

---------------------------------------------------------------------------
-- Großhandel (NPC, Lieferung ins Firmenlager, Firmenkonto). Gebinde: menge Stück für preis.
-- Etwa 50–60 % des Ladenpreises – die Marge entsteht beim Verkauf.
---------------------------------------------------------------------------
local LADEN = {
    { item = 'water', menge = 24, preis = 14 }, { item = 'sprunk', menge = 24, preis = 28 }, { item = 'ecola', menge = 24, preis = 28 },
    { item = 'orangensaft', menge = 12, preis = 22 }, { item = 'energydrink', menge = 24, preis = 28 }, { item = 'coffee', menge = 24, preis = 28 },
    { item = 'sandwich', menge = 10, preis = 24 }, { item = 'brezel', menge = 20, preis = 12 }, { item = 'kaesetoast', menge = 10, preis = 18 },
    { item = 'donut', menge = 12, preis = 14 }, { item = 'schokoriegel', menge = 24, preis = 14 }, { item = 'beer', menge = 24, preis = 28 },
    { item = 'wine', menge = 12, preis = 64 }, { item = 'vodka', menge = 6, preis = 54 }, { item = 'whiskey', menge = 6, preis = 90 },
    { item = 'grapejuice', menge = 12, preis = 22 },
    { item = 'pflaster', menge = 20, preis = 36 }, { item = 'verband', menge = 10, preis = 36 }, { item = 'kuehlpack', menge = 10, preis = 24 },
    { item = 'schmerzmittel', menge = 10, preis = 48 }, { item = 'brandsalbe', menge = 10, preis = 54 }, { item = 'medikit', menge = 5, preis = 135 },
    { item = 'autoshampoo', menge = 10, preis = 48 }, { item = 'starthilfekabel', menge = 5, preis = 75 }, { item = 'autobatterie', menge = 4, preis = 430 },
    { item = 'lockpick', menge = 10, preis = 60 },
}

Config.Grosshandel = {
    laden = LADEN,
    imbiss = {
        { item = 'broetchen', menge = 20, preis = 8 }, { item = 'hackfleisch', menge = 10, preis = 12 }, { item = 'salat', menge = 10, preis = 3 },
        { item = 'tomate', menge = 10, preis = 3 }, { item = 'kaese', menge = 10, preis = 4 }, { item = 'kartoffeln', menge = 20, preis = 6 },
        { item = 'frittieroel', menge = 5, preis = 15 }, { item = 'wuerstchen', menge = 20, preis = 10 },
        -- Restaurant-Küche (ds_alltag-Rezepte)
        { item = 'nudeln', menge = 10, preis = 12 }, { item = 'reis', menge = 10, preis = 16 }, { item = 'haehnchen', menge = 10, preis = 38 },
        { item = 'steak', menge = 10, preis = 75 }, { item = 'zwiebel', menge = 20, preis = 8 }, { item = 'paprika', menge = 10, preis = 12 },
        { item = 'speck', menge = 10, preis = 18 }, { item = 'butter', menge = 10, preis = 22 }, { item = 'ei', menge = 30, preis = 18 },
        { item = 'ecola', menge = 24, preis = 28 }, { item = 'sprunk', menge = 24, preis = 28 }, { item = 'water', menge = 24, preis = 14 },
    },
    cafe = {
        { item = 'kaffeebohnen', menge = 10, preis = 12 }, { item = 'milch', menge = 10, preis = 6 }, { item = 'mehl', menge = 10, preis = 8 },
        { item = 'zucker', menge = 10, preis = 5 }, { item = 'broetchen', menge = 20, preis = 8 }, { item = 'kaese', menge = 10, preis = 4 },
        { item = 'salat', menge = 10, preis = 3 }, { item = 'orangensaft', menge = 12, preis = 22 }, { item = 'water', menge = 24, preis = 14 },
        { item = 'ei', menge = 30, preis = 18 },
    },
    bar = {
        { item = 'bierfass', menge = 1, preis = 35 }, { item = 'wine', menge = 12, preis = 64 }, { item = 'vodka', menge = 6, preis = 54 },
        { item = 'whiskey', menge = 6, preis = 90 }, { item = 'orangensaft', menge = 12, preis = 22 }, { item = 'ecola', menge = 24, preis = 28 },
        { item = 'sprunk', menge = 24, preis = 28 }, { item = 'water', menge = 24, preis = 14 },
    },
    baeckerei = { { item = 'mehl', menge = 10, preis = 8 }, { item = 'zucker', menge = 10, preis = 5 }, { item = 'kaese', menge = 10, preis = 4 }, { item = 'milch', menge = 10, preis = 6 } },
    brauerei = { { item = 'hopfen', menge = 10, preis = 15 }, { item = 'malz', menge = 10, preis = 10 } },
    weingut = { { item = 'trauben', menge = 20, preis = 16 } },
    -- Phase 8: Hof kauft Saatgut und Futter, Mühle notfalls Getreide (teurer als vom Hof)
    farm = { { item = 'saatgut', menge = 10, preis = 30 }, { item = 'tierfutter', menge = 10, preis = 25 } },
    muehle = { { item = 'getreide', menge = 20, preis = 30 } },
    -- Geräte und Zubehör (ds_handy). SIM-Karten und Tarife gibt es nur beim Netzbetreiber (iFruit Store)
    elektronik = { { item = 'phone', menge = 1, preis = 520 }, { item = 'ladekabel', menge = 10, preis = 95 }, { item = 'powerbank', menge = 5, preis = 130 } },
}

---------------------------------------------------------------------------
-- Rezepte: Zutaten (aus dem eigenen Inventar) → Ergebnis. dauer je Durchgang in ms.
---------------------------------------------------------------------------
local KOCHEN = { dict = 'amb@prop_human_bbq@male@base', clip = 'base' }
local ARBEIT = { dict = 'anim@amb@business@coc@coc_unpack_cut@', clip = 'fullcut_cycle_v1_cokecutter' }

-- schritte = Koch-Minigame aus ds_alltag (Qualität 1–3 Sterne, angebrannt = verkohltes Essen). Ohne ds_alltag: Fortschrittsbalken.
local function S(typ, wert, text, extra)
    local s = { typ = typ, text = text }
    if typ == 'schneiden' then s.n = wert elseif wert then s.dauer = wert end
    for k, v in pairs(extra or {}) do s[k] = v end
    return s
end

Config.Rezepte = {
    imbiss = {
        { item = 'burger', menge = 1, zutaten = { broetchen = 1, hackfleisch = 1, salat = 1, tomate = 1, kaese = 1 }, dauer = 8000, label = 'Burger braten', anim = KOCHEN,
            schritte = { S('schneiden', 4, 'Tomate und Salat schneiden'), S('braten', 10000, 'Patty braten, Käse drauf', { wenden = 1 }) } },
        { item = 'pommes', menge = 2, zutaten = { kartoffeln = 2, frittieroel = 1 }, dauer = 7000, label = 'Pommes frittieren', anim = KOCHEN,
            schritte = { S('schneiden', 5, 'Kartoffeln in Stifte schneiden'), S('braten', 9000, 'Frittieren – Öl auf Temperatur halten'), S('abschmecken', nil, 'Salzen') } },
        { item = 'hotdog', menge = 1, zutaten = { broetchen = 1, wuerstchen = 1 }, dauer = 5000, label = 'Hotdog machen', anim = KOCHEN,
            schritte = { S('braten', 8000, 'Würstchen braten', { wenden = 1 }) } },
        { item = 'doener', menge = 1, zutaten = { broetchen = 1, hackfleisch = 1, salat = 1, tomate = 1 }, dauer = 8000, label = 'Döner zubereiten', anim = KOCHEN,
            schritte = { S('braten', 9000, 'Fleisch am Spieß grillen'), S('schneiden', 5, 'Fleisch abschneiden, Salat und Tomate'), S('abschmecken', nil, 'Soße') } },
        { item = 'kaesetoast', menge = 1, zutaten = { broetchen = 1, kaese = 1 }, dauer = 5000, label = 'Käsetoast', anim = KOCHEN,
            schritte = { S('braten', 6000, 'Im Kontaktgrill rösten') } },
        -- Restaurant
        { item = 'spaghetti_bolognese', menge = 2, zutaten = { nudeln = 1, hackfleisch = 1, tomate = 2, zwiebel = 1 }, dauer = 12000, label = 'Spaghetti Bolognese', anim = KOCHEN,
            schritte = { S('schneiden', 5, 'Zwiebel und Tomaten schneiden'), S('braten', 10000, 'Hack scharf anbraten'), S('ruehren', 8000, 'Soße köcheln, Nudeln umrühren'), S('abschmecken', nil, 'Abschmecken') } },
        { item = 'bratkartoffeln', menge = 2, zutaten = { kartoffeln = 1, zwiebel = 1, speck = 1, butter = 1 }, dauer = 12000, label = 'Bratkartoffeln', anim = KOCHEN,
            schritte = { S('schneiden', 6, 'Kartoffeln in Scheiben schneiden'), S('braten', 14000, 'Goldbraun braten', { wenden = 2 }), S('abschmecken', nil, 'Würzen') } },
        { item = 'haehnchen_reis', menge = 1, zutaten = { haehnchen = 1, reis = 1, paprika = 1 }, dauer = 12000, label = 'Hähnchen mit Reis', anim = KOCHEN,
            schritte = { S('schneiden', 5, 'Hähnchen und Paprika schneiden'), S('braten', 12000, 'Hähnchen durchbraten', { wenden = 1 }), S('ruehren', 6000, 'Reis umrühren'), S('abschmecken', nil, 'Abschmecken') } },
        { item = 'steak_gegrillt', menge = 1, zutaten = { steak = 1, kartoffeln = 1, butter = 1 }, dauer = 12000, label = 'Steak mit Ofenkartoffel', anim = KOCHEN,
            schritte = { S('braten', 14000, 'Medium grillen – nicht zu heiß', { wenden = 1, zone = 0.16 }), S('abschmecken', nil, 'Salz und Pfeffer') } },
        { item = 'ruehrei', menge = 1, zutaten = { ei = 3, speck = 1, butter = 1 }, dauer = 8000, label = 'Rührei mit Speck (Frühstück)', anim = KOCHEN,
            schritte = { S('ruehren', 6000, 'Eier verquirlen'), S('braten', 10000, 'Stocken lassen'), S('abschmecken', nil, 'Salzen und pfeffern') } },
        { item = 'pfannkuchen', menge = 2, zutaten = { mehl = 1, ei = 2, milch = 1, zucker = 1 }, dauer = 9000, label = 'Pfannkuchen', anim = KOCHEN,
            schritte = { S('ruehren', 8000, 'Teig glatt rühren'), S('braten', 12000, 'Ausbacken – rechtzeitig wenden', { wenden = 1 }) } },
    },
    cafe = {
        { item = 'coffee', menge = 2, zutaten = { kaffeebohnen = 1, milch = 1 }, dauer = 5000, label = 'Kaffee kochen', anim = ARBEIT },
        { item = 'sandwich', menge = 1, zutaten = { broetchen = 1, kaese = 1, salat = 1 }, dauer = 5000, label = 'Sandwich belegen', anim = ARBEIT,
            schritte = { S('schneiden', 4, 'Brötchen aufschneiden, Salat und Käse') } },
        { item = 'donut', menge = 2, zutaten = { mehl = 1, zucker = 1 }, dauer = 7000, label = 'Donuts backen', anim = ARBEIT,
            schritte = { S('ruehren', 7000, 'Teig kneten'), S('braten', 9000, 'In Fett ausbacken', { wenden = 1 }) } },
        { item = 'pfannkuchen', menge = 2, zutaten = { mehl = 1, ei = 2, milch = 1, zucker = 1 }, dauer = 9000, label = 'Pfannkuchen', anim = KOCHEN,
            schritte = { S('ruehren', 8000, 'Teig glatt rühren'), S('braten', 12000, 'Ausbacken – rechtzeitig wenden', { wenden = 1 }) } },
    },
    bar = {
        { item = 'beer', menge = 20, zutaten = { bierfass = 1 }, dauer = 10000, label = 'Bier zapfen (Fass anstechen)', anim = ARBEIT },
    },
    baeckerei = {
        { item = 'broetchen', menge = 4, zutaten = { mehl = 1 }, dauer = 8000, label = 'Brötchen backen', anim = ARBEIT },
        { item = 'brezel', menge = 3, zutaten = { mehl = 1 }, dauer = 8000, label = 'Brezeln backen', anim = ARBEIT },
        { item = 'donut', menge = 3, zutaten = { mehl = 1, zucker = 1 }, dauer = 9000, label = 'Donuts backen', anim = ARBEIT,
            schritte = { S('ruehren', 7000, 'Teig kneten'), S('braten', 9000, 'In Fett ausbacken', { wenden = 1 }) } },
        { item = 'kaesetoast', menge = 2, zutaten = { mehl = 1, kaese = 1 }, dauer = 8000, label = 'Käsetoast backen', anim = ARBEIT },
    },
    brauerei = {
        { item = 'bierfass', menge = 1, zutaten = { hopfen = 2, malz = 3 }, dauer = 15000, label = 'Bier brauen (1 Fass)', anim = ARBEIT },
        { item = 'beer', menge = 20, zutaten = { bierfass = 1 }, dauer = 10000, label = 'In Flaschen abfüllen', anim = ARBEIT },
    },
    -- Phase 8: Hof (aus Saatgut bzw. Tierfutter) und Mühle (aus Getreide)
    farm = {
        { item = 'getreide', menge = 12, zutaten = { saatgut = 1 }, dauer = 12000, label = 'Getreide säen und ernten', anim = ARBEIT },
        { item = 'hopfen', menge = 6, zutaten = { saatgut = 1 }, dauer = 12000, label = 'Hopfen anbauen und pflücken', anim = ARBEIT },
        { item = 'trauben', menge = 12, zutaten = { saatgut = 1 }, dauer = 12000, label = 'Reben pflegen und Trauben lesen', anim = ARBEIT },
        { item = 'kartoffeln', menge = 12, zutaten = { saatgut = 1 }, dauer = 10000, label = 'Kartoffeln setzen und ernten', anim = ARBEIT },
        { item = 'tomate', menge = 10, zutaten = { saatgut = 1 }, dauer = 10000, label = 'Tomaten ernten', anim = ARBEIT },
        { item = 'salat', menge = 10, zutaten = { saatgut = 1 }, dauer = 10000, label = 'Salat ernten', anim = ARBEIT },
        { item = 'zwiebel', menge = 10, zutaten = { saatgut = 1 }, dauer = 10000, label = 'Zwiebeln ernten', anim = ARBEIT },
        { item = 'milch', menge = 4, zutaten = { tierfutter = 1 }, dauer = 10000, label = 'Kühe füttern und melken', anim = ARBEIT },
        { item = 'ei', menge = 12, zutaten = { tierfutter = 1 }, dauer = 8000, label = 'Hühner füttern, Eier sammeln', anim = ARBEIT },
    },
    muehle = {
        { item = 'mehl', menge = 3, zutaten = { getreide = 6 }, dauer = 9000, label = 'Getreide mahlen (Mehl)', anim = ARBEIT },
        { item = 'malz', menge = 2, zutaten = { getreide = 4 }, dauer = 10000, label = 'Gerste mälzen (Malz)', anim = ARBEIT },
    },
    weingut = {
        { item = 'wine', menge = 1, zutaten = { trauben = 4 }, dauer = 9000, label = 'Wein keltern und abfüllen', anim = ARBEIT },
        { item = 'grapejuice', menge = 1, zutaten = { trauben = 2 }, dauer = 6000, label = 'Traubensaft pressen', anim = ARBEIT },
    },
}
Config.MaxProDurchgang = 10 -- so oft hintereinander herstellen

-- Tore an Gewerbeflächen (Rolltore, Einfahrten): einrichten mit „Filialen kaufen und zurückgeben“ (standorte.verwalten)
-- oder vom Team (/firmentore bzw. /firmenadmin); öffnen und schließen alle Mitglieder der Firma, der die Fläche gehört.
Config.Tore = {
    max = 6,               -- je Fläche
    abstand = 40.0,        -- Tor höchstens so weit vom nächsten Punkt der Fläche (Theke, Lager, Büro …)
    reichweite = 25.0,     -- Fernbedienung (auch aus dem Fahrzeug)
    taste = 'HOME',        -- gleiche Taste wie Grundstücks- und Werkstatttor
}
