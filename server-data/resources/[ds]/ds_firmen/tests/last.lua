-- Lasttest (Phase 9): ANZAHL Firmen mit je einer Person im Dienst, laufenden Verträgen, Kundenaufträgen und Krediten.
-- Misst je Hintergrundtakt die Datenbankaufrufe und die Lua-Laufzeit. Die DB-Attrappen durchsuchen Tabellen linear,
-- die Zeiten sind daher eine Obergrenze; aussagekräftig sind vor allem die Aufrufzahlen (Rundreisen zur Datenbank).
local N = ANZAHL or 300
local F = Firmen
F.geladen = true
local amt = Standorte.gewerbeamtOrt()
local api = CALLBACKS['ds_firmen:server:api']
local function punkte(x) local p = { x = x, y = 0, z = 0 } return { theke = p, lager = p, buero = p, station = p } end

-- DB-Aufrufe zählen
local zaehler = { n = 0 }
for _, art in ipairs({ 'query', 'scalar', 'single', 'update', 'insert' }) do
    local orig = MySQL[art].await
    MySQL[art].await = function(...) zaehler.n = zaehler.n + 1 return orig(...) end
end
local function messen(name, fn, ...)
    zaehler.n = 0
    local t0 = os.clock()
    local ok, err = pcall(fn, ...)
    return { name = name, db = zaehler.n, ms = (os.clock() - t0) * 1000, fehler = not ok and tostring(err) or nil }
end

local typen = { 'baeckerei', 'farm', 'muehle' }
local firmen = {}
local t0 = os.clock()
for i = 1, N do
    local typ = typen[(i - 1) % #typen + 1]
    local sid = 20000 + i
    F.standorte[sid] = { id = sid, name = ('Fläche %d'):format(i), typ = typ, preis = 0, pacht = 100, punkte = punkte(i * 100) }
    spieler(i, 'LAST' .. i, 1000000) POS[i] = vec3(amt.x, amt.y, amt.z)
    local _, r = Gruendung.gruenden(i, { branche = typ, name = ('Lastfirma %d'):format(i), sitz = 'standort', standort = sid, startkapital = 20000 })
    local f = F.liste[type(r) == 'table' and r.id or -1]
    if f then
        f.daten.bcBis = os.time() + 3600
        firmen[#firmen + 1] = f
        POS[i] = vec3(i * 100, 0, 0)
        F.dienst[i] = f.id
        f.faellig = 0
    end
end
local gruendungMs = (os.clock() - t0) * 1000

-- Lieferverträge: jede Mühle kauft beim vorhergehenden Hof, alle fällig
local vertraege = 0
for i, f in ipairs(firmen) do
    if f.typ == 'muehle' and firmen[i - 1] and firmen[i - 1].typ == 'farm' then
        local h = firmen[i - 1]
        INV[F.lagerId(h, F.standorteVon(h)[1])] = { getreide = 1000 }
        Lager.artikelSpeichern(h, 'getreide', { b2b = 1 })
        POS[i] = vec3(amt.x, amt.y, amt.z) POS[i - 1] = vec3(amt.x, amt.y, amt.z)
        ZEIT_MS = (ZEIT_MS or 100000) + 5000
        api(i, 'vertraege.anbieten', f.id, { lieferant = h.id, standort = F.standorteVon(f)[1].id, item = 'getreide', menge = 10, preis = 1, rhythmus = 1, wochen = 4, strafe = 10 })
        for id, v in pairs(VERTRAEGE_DB) do
            if v.kaeufer == f.id and v.status == 'angeboten' then
                ZEIT_MS = ZEIT_MS + 5000
                api(i - 1, 'vertraege.annehmen', h.id, { id = id })
                v.naechste, v.frist = os.time() - 1, os.time() - 1
                vertraege = vertraege + 1
            end
        end
        POS[i] = vec3(i * 100, 0, 0) POS[i - 1] = vec3((i - 1) * 100, 0, 0)
    end
end
-- Kredite: jede zweite Firma, alle fällig
for i, f in ipairs(firmen) do
    if i % 2 == 0 then
        KREDITE_DB[90000 + i] = { id = 90000 + i, schuldner_typ = 'firma', schuldner = tostring(f.id), name = f.name, antragsteller = f.inhaber, betrag = 4000, wochen = 4, zins = 200,
            rate = 1050, rest = 4200, gezahlt = 0, faellig = os.time() - 1, mahnstufe = 0, status = 'aktiv' }
    end
end

local ergebnisse = {
    messen('Lohn', Personal.lohnRunde),
    messen('Pacht', Standorte.pachtRunde),
    messen('Kundenaufträge: Angebote', Npc.runde),
    messen('Kundenaufträge: Ablauf', Npc.ablauf),
    messen('Lieferverträge', Vertraege.takt),
    messen('Kreditraten', Kredite.faellige),
    messen('Betriebsdienst', Betriebe.pruefen),
    messen('Wartung', Wartung.runde),
    messen('/firmenstatus', Wartung.status),
}
local f1 = firmen[3]
POS[3] = vec3(amt.x, amt.y, amt.z)
ZEIT_MS = ZEIT_MS + 5000
ergebnisse[#ergebnisse + 1] = messen('API kette.daten (eine Mühle)', api, 3, 'kette.daten', f1.id, {})
ZEIT_MS = ZEIT_MS + 5000
ergebnisse[#ergebnisse + 1] = messen('Einkauf.lieferanten (eine Mühle)', Einkauf.lieferanten, f1, '')
return N, #firmen, vertraege, gruendungMs, ergebnisse
