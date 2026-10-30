Config = {}

Config.Job = 'mechanic'

Config.Firma = 'Los Santos Customs'

-- Werkstätten der Spieler-Mechaniker (alle Funktionen: Stempeluhr, Spind, Lager, Firmenfahrzeuge, Reparatur bis 100 %, HU).
-- Jede Werkstatt hat ihr eigenes Lager und ihre eigenen Spinde; Lieferungen gehen an die gewählte Werkstatt.
-- Koordinaten bitte ingame prüfen (Admin-Tablet → Werkzeuge → Koordinaten kopieren).
--   id         = Kurzname (nicht mehr ändern, wenn schon Lagerbestand existiert – daran hängt das Lager)
--   coords     = Mitte der Halle, radius = hier gelten Reparaturen als "in der Werkstatt"
Config.Werkstaetten = {
    {
        id = 'burton', label = 'Los Santos Customs Burton',
        coords = vec3(-334.3, -134.9, 38.6), radius = 28.0,
        stempeluhr = vec3(-323.39, -129.71, 38.96),
        lager = vec3(-319.76, -131.88, 38.98),
        spind = vec3(-325.6, -131.4, 38.98),
        fahrzeuge = { point = vec3(-366.5, -110.0, 38.7), spawn = vec4(-370.51, -107.88, 38.35, 72.56) },
        blip = { sprite = 446, color = 5 },
    },
    {
        -- Route 68 (Harmony), Blip-Name "Sandy Shores". Punkte geschätzt – ingame prüfen!
        id = 'sandy', label = 'Los Santos Customs Sandy Shores',
        coords = vec3(1180.8, 2640.1, 38.55), radius = 22.0,
        stempeluhr = vec3(1187.8, 2636.5, 38.4),
        lager = vec3(1189.5, 2641.9, 38.4),
        spind = vec3(1187.2, 2647.4, 38.4),
        fahrzeuge = { point = vec3(1164.9, 2643.2, 38.0), spawn = vec4(1160.6, 2648.4, 37.6, 0.0) },
        blip = { sprite = 446, color = 5 },
    },
    -- FM-Franco-Interiors ([fmfranco]): Lage nicht bekannt – alle Punkte setzt das Team ingame mit /werkstattpunkt.
    -- Bis alle Punkte gesetzt sind, ist die Werkstatt aus (kein Blip, keine Stempeluhr, nicht übernehmbar).
    {
        id = 'tuner', label = 'Tuner-Werkstatt', radius = 22.0, fahrzeuge = {},
        blip = { sprite = 446, color = 5 },
    },
    {
        id = 'rusty', label = 'Rusty Garage', radius = 20.0, fahrzeuge = {},
        blip = { sprite = 446, color = 5 },
    },
}

-- Werkstatt-Tore (Rolltore, Einfahrten): eingerichtet vom Team (/werkstattpunkt), vom Werkstattleiter der Stadt
-- oder von der Betreiber-Firma (Recht „Betriebe übernehmen“). Öffnen nur Mechaniker genau dieser Werkstatt im Dienst.
Config.Tore = {
    max = 6,               -- je Werkstatt
    umkreis = 15.0,        -- Tor höchstens so weit außerhalb des Hallenradius
    reichweite = 25.0,     -- Fernbedienung (auch aus dem Fahrzeug)
    taste = 'HOME',        -- gleiche Taste wie das Grundstückstor (ds_immobilien)
}

-- Werkstatt-Punkte ingame (/werkstattpunkt): überschreiben die Werte oben, gespeichert im Server-KVP, verteilt über GlobalState
Config.PunktRecht = 'group.admin'
Config.Punkte = {
    { key = 'coords', label = 'Hallenmitte (Reparaturbereich)', icon = 'warehouse' },
    { key = 'stempeluhr', label = 'Stempeluhr', icon = 'clock' },
    { key = 'lager', label = 'Lager', icon = 'boxes-stacked' },
    { key = 'spind', label = 'Umkleide & Spind', icon = 'shirt' },
    { key = 'fahrzeuge', label = 'Firmenfahrzeuge: Ausgabe', icon = 'truck-pickup' },
    { key = 'spawn', label = 'Firmenfahrzeuge: Ausparkplatz (im Fahrzeug, Blickrichtung zählt)', icon = 'car' },
    -- optional: Tuning-Zone für qbx_customs (10 × 10 m um den Punkt) – für Werkstätten ohne eigene Customs-Zone
    { key = 'tuning', label = 'Tuning-Platz (optional, im Fahrzeug auf der Bühne)', icon = 'screwdriver-wrench' },
    -- optional: Büro-PC der Betreiber-Firma (voller Büro-Modus von ds_firmen, wie an einer eigenen Gewerbefläche)
    { key = 'buero', label = 'Büro-PC der Firma (optional)', icon = 'computer' },
}

local STANDARD = {}
for _, w in ipairs(Config.Werkstaetten) do
    STANDARD[w.id] = { coords = w.coords, stempeluhr = w.stempeluhr, lager = w.lager, spind = w.spind,
        point = w.fahrzeuge.point, spawn = w.fahrzeuge.spawn, radius = w.radius, tuning = w.tuning, buero = w.buero }
end

---Gespeicherte Punkte anwenden – beginnt immer bei den Standardwerten (zurückgesetzte Punkte gelten wieder)
function Config.PunkteAnwenden(over)
    over = type(over) == 'table' and over or {}
    for _, w in ipairs(Config.Werkstaetten) do
        local s, o = STANDARD[w.id], over[w.id] or {}
        local function v3(p, std) return p and vec3(p.x, p.y, p.z) or std end
        w.coords, w.stempeluhr, w.lager, w.spind = v3(o.coords, s.coords), v3(o.stempeluhr, s.stempeluhr), v3(o.lager, s.lager), v3(o.spind, s.spind)
        w.fahrzeuge = { point = v3(o.fahrzeuge, s.point), spawn = o.spawn and vec4(o.spawn.x, o.spawn.y, o.spawn.z, o.spawn.w or 0.0) or s.spawn }
        w.radius = tonumber(o.radius) or s.radius
        w.tuning = v3(o.tuning, s.tuning)
        w.buero = v3(o.buero, s.buero)
    end
end

---Alle Punkte gesetzt? Sonst ist die Werkstatt aus.
function Config.Bereit(w)
    return w ~= nil and w.coords ~= nil and w.stempeluhr ~= nil and w.lager ~= nil and w.spind ~= nil
        and w.fahrzeuge.point ~= nil and w.fahrzeuge.spawn ~= nil
end

---Werkstätten, die in Betrieb sind
function Config.Aktive()
    local l = {}
    for _, w in ipairs(Config.Werkstaetten) do if Config.Bereit(w) then l[#l + 1] = w end end
    return l
end

---Stash-IDs: Burton behält die alten Namen (vorhandener Bestand bleibt erhalten)
function Config.LagerId(w) return w.id == 'burton' and 'ds_werkstatt_lager' or ('ds_werkstatt_lager_' .. w.id) end
function Config.SpindId(w) return w.id == 'burton' and 'ds_werkstatt_spind' or ('ds_werkstatt_spind_' .. w.id) end

---Werkstatt, deren Punkt `key` (stempeluhr, lager, spind, fahrzeuge) höchstens `dist` entfernt ist
function Config.WerkstattAm(coords, key, dist)
    for _, w in ipairs(Config.Aktive()) do
        local p = key == 'fahrzeuge' and w.fahrzeuge.point or w[key]
        if #(coords - p) <= dist then return w end
    end
end

---Werkstatt, in deren Halle `coords` liegt
function Config.WerkstattIn(coords)
    for _, w in ipairs(Config.Aktive()) do
        if #(coords - w.coords) <= w.radius then return w end
    end
end

function Config.WerkstattById(id)
    for _, w in ipairs(Config.Werkstaetten) do
        if w.id == id then return Config.Bereit(w) and w or nil end
    end
end

-- Firmenfahrzeuge (Kennzeichen-Präfix WERK)
Config.Fahrzeuge = {
    { model = 'flatbed', label = 'Abschleppwagen (Plateau)', icon = 'truck-pickup' },
    { model = 'utillitruck3', label = 'Servicewagen', icon = 'truck' },
}

-- Startkapital für das Firmenkonto: ds_haushalt/config.lua (Config.Startkapital.mechanic, aus der Staatskasse)

---------------------------------------------------------------------------
-- Bauteile
---------------------------------------------------------------------------
-- motor/karosserie = GTA-Zustand (Motor-/Karosseriewert), Rest = Verschleiß in % (Statebag ds_teile)
--   item       = Ersatzteil aus dem Großhandel
--   menge      = Teile pro Reparatur ('prozent' = 1 Teil je angefangene 25 %, 'raeder' = 1 je Rad, 'achsen' = 1 je Achse)
--   werkstatt  = nur in der Werkstatt möglich (sonst auch unterwegs mit Werkzeugkasten)
--   mobilMax   = unterwegs nur bis zu diesem Wert (Rest in der Werkstatt)
--   minZeit    = Mindestdauer der Arbeitsschritte in Sekunden (Server-Prüfung), proRad = zusätzlich je Rad
--   lohn       = vorgeschlagener Arbeitslohn für die Rechnung
-- Die Arbeitsschritte selbst (Minigame) stehen in client/arbeit.lua.
Config.Teile = {
    { key = 'motor', label = 'Motor', item = 'motorteile', menge = 'prozent', werkstatt = false, mobilMax = 60, minZeit = 30, lohn = 400 },
    { key = 'karosserie', label = 'Karosserie', item = 'karosserieteile', menge = 'prozent', werkstatt = true, minZeit = 35, lohn = 300 },
    { key = 'oel', label = 'Motoröl', item = 'motoroel', menge = 1, werkstatt = false, minZeit = 30, lohn = 80 },
    { key = 'kuehlung', label = 'Kühlsystem', item = 'kuehlerteile', menge = 1, werkstatt = false, minZeit = 30, lohn = 150 },
    { key = 'bremsen', label = 'Bremsen', item = 'bremsbelaege', menge = 'achsen', werkstatt = true, minZeit = 10, proRad = 10, lohn = 200 },
    { key = 'reifen', label = 'Reifen', item = 'reifen', menge = 'raeder', werkstatt = false, minZeit = 8, proRad = 9, lohn = 120 },
    { key = 'getriebe', label = 'Getriebe & Kupplung', item = 'getriebeteile', menge = 1, werkstatt = true, minZeit = 45, lohn = 500 },
    { key = 'batterie', label = 'Batterie', item = 'autobatterie', menge = 1, werkstatt = false, minZeit = 20, lohn = 60 },
}

-- Nach Fehlbetankung (ds_tankstelle): Tank abpumpen, auch unterwegs, ohne Ersatzteile
Config.TankAbpumpen = { key = 'tank', label = 'Tank abpumpen (Fehlbetankung)', minZeit = 15, lohn = 250 }

-- Scheiben (zerbrochene Fenster/Front-/Heckscheibe): 1 Autoscheibe je kaputter Scheibe, auch unterwegs
Config.Scheiben = { key = 'scheiben', label = 'Scheiben', item = 'autoscheibe', minZeit = 20, lohn = 150 }

-- Tuning (qbx_customs): gekaufte Teile müssen erst eingebaut werden, bis dahin springt der Motor nicht an
Config.TuningEinbau = { key = 'tuning', label = 'Tuning-Einbau', minZeit = 25, lohn = 250 }
Config.TuningGruppen = { motor = 'Motor/Turbo', bremsen = 'Bremsen', getriebe = 'Getriebe', fahrwerk = 'Fahrwerk', anbau = 'Anbauteile/Felgen', lack = 'Lack' }

-- Probefahrt (Werkstatt-Tablet → Diagnose): Strecke in km, Bremstest ab km/h, Zeitlimit in Sekunden
Config.Probefahrt = { km = 1.0, bremstestAb = 50, limit = 8 * 60 }

-- Schrottplatz: Gebrauchtteile ausbauen (Mechaniker) und Fahrzeuge verschrotten. Koordinaten bitte ingame prüfen!
--   Gebrauchtteile reparieren nur bis zu ihrem eigenen Zustand; unter `mindestZustand` % ist ein Teil nur noch Schrott.
--   Verschrotten: eigene zugelassene Fahrzeuge (Halter) gegen Schrottprämie; herrenlose Wracks nur durch Mechaniker im Dienst.
Config.Schrottplatz = {
    label = 'Rogers Schrott & Verwertung',
    coords = vec3(-458.6, -1713.5, 18.6), radius = 30.0,
    npc = { model = 's_m_y_construct_01', coords = vec4(-468.7, -1716.6, 18.7, 300.0) },
    blip = { sprite = 380, color = 47 },
    mindestZustand = 40,
    ausbauMinZeit = 15,
    praemieProzent = 0.04, praemieMin = 250, praemieMax = 6000, -- eigenes Auto: % vom Neupreis
    wrackPraemie = 180,                                     -- herrenloses Wrack: an das Firmenkonto der Werkstatt
    teile = { 'motor', 'getriebe', 'kuehlung', 'bremsen', 'reifen', 'karosserie' },
}

-- Batterie und Motor im Stand (Prozent pro Minute). Läuft der Motor ohne Fahrer, verbraucht er Sprit (Leerlauf)
-- und lädt die Batterie; ist er aus, entladen Licht und Innenlicht die Batterie.
Config.Batterie = {
    intervall = 20,          -- Sekunden zwischen zwei Berechnungen
    leerlauf = 0.5,          -- % Tankinhalt pro Minute im Leerlauf ohne Fahrer
    laden = 3.0,             -- % pro Minute bei laufendem Motor
    abblendlicht = 2.5,      -- % pro Minute bei Motor aus
    fernlicht = 3.5,
    innenlicht = 0.6,
    startMin = 8,            -- darunter: nur noch Klicken
    startSchwach = 20,       -- darunter: Anlasser orgelt schwach (50 % Fehlstart)
    anlassen = 2,            -- % pro Startversuch
    starthilfe = 30,         -- Ladung nach Starthilfe
}

-- Waschen (alle Spieler, Item aus dem 24/7)
Config.Waschen = { item = 'autoshampoo', minZeit = 18 }

-- Arbeitsschritte (Minigame): pro Fehler ab dem zweiten sinkt die erreichte Qualität um `fehlerAbzug` %, höchstens `maxAbzug`
Config.Arbeit = {
    fehlerAbzug = 3,
    maxAbzug = 15,
    abbrechenTaste = 73, -- X
    -- Ring-Minispiel (Dichtungen setzen, Schrauben anziehen …): Zeiger dreht, bis man drückt.
    -- Fehler nur bei Druck außerhalb des Bereichs oder nach `ringZeit` Sekunden ohne Eingabe
    ringZeit = 60,
    -- Props (werden nur benutzt, wenn das Modell existiert)
    props = {
        reifen = 'prop_wheel_tyre',
        kiste = 'hei_prop_heist_box',
        kanister = 'w_am_jerrycan',
        werkzeug = 'prop_tool_box_04',
        wanne = 'prop_cs_bucket_s',
        wagenheber = 'prop_carjack',
        tablet = 'prop_cs_tablet',
    },
}

-- Hauptuntersuchung (HU): in der Werkstatt durch Mechaniker ab Rang `minRang`, oder an der Prüfstelle (NPC) in LS Customs.
-- Bestanden, wenn kein Bauteil unter `minimum` liegt. Gültigkeit stellt ds_zulassung ein.
Config.HU = {
    minRang = 2, gebuehr = 120, npcPreis = 150, dauer = 30000,
    minimum = { motor = 60, karosserie = 50, bremsen = 40, reifen = 30, kuehlung = 30, oel = 10, getriebe = 30 },
}

-- Werkzeugausgabe am Spind (kostenlos, Firmeneigentum; nur wenn man das Teil noch nicht dabeihat)
Config.Ausruestung = { { item = 'werkzeugkasten', anzahl = 1 }, { item = 'diagnosegeraet', anzahl = 1 } }
Config.Spind = { slots = 20, gewicht = 60000 }

-- Werkzeug, das Mechaniker für jede Reparatur dabeihaben müssen (wird nicht verbraucht)
Config.Werkzeug = 'werkzeugkasten'

-- OBD-Diagnosegerät: nötig, um ein Fahrzeug ans Werkstatt-Tablet anzuschließen
Config.Diagnosegeraet = 'diagnosegeraet'

-- Werkstatt-Tablet (nur Mitarbeiter)
Config.Tablet = { taste = 'F6' } -- nur Anzeige: geöffnet wird über das Tablet (ds_tablet, F6) → App „Werkstatt“

-- Rechnungsvorschlag: Teilepreis (Einkauf) × Aufschlag + Arbeitslohn
Config.Aufschlag = 1.6

---------------------------------------------------------------------------
-- Verschleiß (pro gefahrenem Kilometer, in Prozentpunkten)
---------------------------------------------------------------------------
-- Ungefähr: Ölwechsel alle ~300 km, Bremsen ~400 km, Reifen ~500 km, Getriebe ~1.000 km.
Config.Verschleiss = {
    oel = 0.33,
    bremsen = 0.25,
    reifen = 0.2,
    getriebe = 0.1,
    kuehlung = 0.07,
    -- zusätzlich
    bremsenHart = 0.02,       -- pro Sekunde starkes Bremsen (ab ~30 km/h)
    reifenBurnout = 0.15,     -- pro Sekunde Burnout
    getriebeDrehzahl = 0.01,  -- pro Sekunde im Drehzahlbegrenzer
    kuehlungUnfall = 0.04,    -- pro Punkt Karosserieschaden
}

Config.Warnung = 20          -- ab hier "Wartung fällig" beim Einsteigen
Config.SyncInterval = 15000  -- Verschleiß an den Server melden (ms)

-- Klassen ohne Verschleiß: Fahrräder, Boote, Helikopter, Flugzeuge, Züge
Config.Ausgenommen = { [13] = true, [14] = true, [15] = true, [16] = true, [21] = true }

---------------------------------------------------------------------------
-- Großhandel (Einkauf über das Firmenkonto)
---------------------------------------------------------------------------
Config.Grosshandel = {
    label = 'Autoteile-Großhandel',
    npc = { model = 's_m_m_autoshop_02', coords = vec4(1197.08, -3253.56, 7.09, 90.0) },
    blip = { sprite = 478, color = 47 },
    minRang = 1,             -- ab Geselle
    preise = {
        motoroel = 60,
        kuehlerteile = 250,
        bremsbelaege = 180,
        reifen = 120,
        getriebeteile = 900,
        motorteile = 500,
        karosserieteile = 300,
        werkzeugkasten = 350,
        notfallkit = 150,
        diagnosegeraet = 400,
        repairkit = 2500,
        autoscheibe = 220,
        autobatterie = 140,
        starthilfekabel = 20,
    },
}

-- Teile-Bestellung über das Werkstatt-Tablet (Firmenkonto): Lieferung ins Werkstatt-Lager oder Abholung am Großhandel
Config.Bestellung = {
    minRang = 1,              -- ab Geselle
    liefergebuehr = 250,      -- pauschal je Lieferung
    lieferzeit = 10 * 60,     -- Sekunden bis die Lieferung im Lager ist
    abholzeit = 3 * 60,       -- Sekunden bis die Ware im Großhandel bereitliegt
    maxPositionen = 10,
    maxMenge = 50,            -- je Position
}

---------------------------------------------------------------------------
-- Ohne Mechaniker im Dienst
---------------------------------------------------------------------------
-- Notdienst-Werkstatt (NPC): repariert nur das Nötigste (alles auf mind. `ziel` %), teurer
Config.Notdienst = {
    ziel = 60,
    grundpreis = 250,
    proProzent = { motor = 18, karosserie = 12, oel = 3, kuehlung = 5, bremsen = 5, reifen = 4, getriebe = 10, batterie = 2 },
    dauer = 45000,
    radius = 14.0,
    orte = {
        { label = 'Los Santos Customs Burton', coords = vec3(-334.3, -134.9, 38.6) },
        { label = 'Los Santos Customs Flughafen', coords = vec3(-1152.2, -2006.1, 13.15) },
        { label = 'Los Santos Customs La Mesa', coords = vec3(731.2, -1078.8, 22.15) },
        { label = 'Los Santos Customs Sandy Shores', coords = vec3(1180.8, 2640.1, 38.55) },
        { label = 'Los Santos Customs Paleto Bay', coords = vec3(106.2, 6622.6, 31.75) },
    },
}

-- Pannendienst (NPC) per /pannenhilfe, wenn kein Mechaniker im Dienst: Notreparatur vor Ort
Config.Pannendienst = {
    preis = 600,
    anfahrt = { 45000, 90000 },  -- Wartezeit (ms)
    dauer = 20000,
}

-- Notreparatur (Notfall-Kit und Pannendienst): fahrbereit bis zur Werkstatt, nicht mehr
Config.Notreparatur = { motor = 35, oel = 15, kuehlung = 20, batterie = 30 }

-- Reparaturkit: repariert das ganze Fahrzeug (Motor, Karosserie, Dellen, Reifen, alle Verschleißteile).
-- Nur über den Großhandel (Mechaniker) erhältlich; Mechaniker können es an Kunden weiterverkaufen.
Config.Reparaturkit = { item = 'repairkit', schritte = {
    { anim = 'haube', dauer = 20000, label = 'Motor, Öl und Kühlung instand setzen …' },
    { anim = 'rad', dauer = 15000, label = 'Reifen und Bremsen erneuern …' },
    { anim = 'schweissen', dauer = 15000, label = 'Karosserie ausbeulen und richten …' },
} }

-- Pannenhilfe-Ruf an Spieler-Mechaniker
Config.Ruf = {
    befehl = 'pannenhilfe',
    cooldown = 120,     -- Sekunden zwischen zwei Rufen
    ablauf = 15 * 60,   -- offene Aufträge verfallen nach (Sekunden)
}

-- Abschleppen mit dem Plateauwagen
Config.Abschleppen = {
    modelle = { flatbed = true },
    offset = vec3(0.0, -2.35, 1.15),
    abladen = vec3(0.0, -10.0, 0.0),
}
