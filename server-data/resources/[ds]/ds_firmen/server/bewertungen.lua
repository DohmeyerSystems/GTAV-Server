-- Bewertungen (Phase 8): Wer bei einer Firma eingekauft, gegessen oder eine Rechnung bezahlt hat, darf sie einige Tage lang
-- mit 1–5 Sternen bewerten (/bewerten). Eine Bewertung je Person und Firma pro Woche; sie verschiebt den Ruf leicht.
Bewertungen = {}
local F = Firmen
local B = Config.Bewertungen
local API = F.API
local TAG = 86400

---Anlass merken (nach Kauf, Besuch, bezahlter Rechnung). Firmenmitglieder bewerten ihre eigene Firma nicht.
function Bewertungen.anlass(cid, f, anlass)
    if not cid or not f or F.istMitglied(cid, f) then return end
    MySQL.update.await('INSERT INTO ds_firmen_bewertung_anlass (firma, citizenid, anlass, bis) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE anlass = VALUES(anlass), bis = VALUES(bis)',
        { f.id, cid, tostring(anlass):sub(1, 60), os.time() + B.anlassTage * TAG })
    local p = FW.srcVonCid(cid)
    if p and not Bewertungen.gesperrt(cid, f) then
        lib.notify(p, { title = f.name, description = 'Wie war es? Bewerte uns mit /bewerten.', type = 'inform', duration = 6000 })
    end
end

function Bewertungen.gesperrt(cid, f)
    return (tonumber(MySQL.scalar.await('SELECT COUNT(*) FROM ds_firmen_bewertungen WHERE citizenid = ? AND firma = ? AND zeit >= ?', { cid, f.id, os.time() - B.sperreTage * TAG })) or 0) > 0
end

---Firmen, die die Person gerade bewerten darf
function Bewertungen.offen(cid)
    local l = {}
    for _, r in ipairs(MySQL.query.await('SELECT firma, anlass, bis FROM ds_firmen_bewertung_anlass WHERE citizenid = ? AND bis >= ?', { cid, os.time() }) or {}) do
        local f = F.liste[r.firma]
        if f and not Bewertungen.gesperrt(cid, f) then l[#l + 1] = { firma = f.id, name = f.name, anlass = r.anlass } end
    end
    table.sort(l, function(a, b) return a.name < b.name end)
    return l
end

function Bewertungen.abgeben(src, firmaId, sterne, text)
    local cid = FW.cid(src)
    local f = F.liste[tonumber(firmaId) or 0]
    if not f then return false, 'Firma nicht gefunden.' end
    sterne = Validierung.zahl(sterne, 1, 5)
    if not sterne then return false, 'Ein bis fünf Sterne.' end
    local r = MySQL.single.await('SELECT anlass, bis FROM ds_firmen_bewertung_anlass WHERE firma = ? AND citizenid = ?', { f.id, cid })
    if not r or r.bis < os.time() then return false, 'Bewerten kannst du nur nach einem Einkauf, Besuch oder einer bezahlten Rechnung.' end
    if Bewertungen.gesperrt(cid, f) then return false, ('Du hast „%s“ diese Woche schon bewertet.'):format(f.name) end
    text = Validierung.text(text, 0, B.textMax) or ''
    -- Anlass zuerst verbrauchen (genau einmal): gleichzeitige Aufrufe ergeben sonst mehrere Bewertungen aus einem Anlass
    if MySQL.update.await('DELETE FROM ds_firmen_bewertung_anlass WHERE firma = ? AND citizenid = ? AND bis >= ?', { f.id, cid, os.time() }) ~= 1 then
        return false, 'Bewerten kannst du nur nach einem Einkauf, Besuch oder einer bezahlten Rechnung.'
    end
    MySQL.insert.await('INSERT INTO ds_firmen_bewertungen (firma, citizenid, name, sterne, text, anlass, zeit) VALUES (?, ?, ?, ?, ?, ?, ?)',
        { f.id, cid, FW.name(src), sterne, text, r.anlass, os.time() })
    Ruf.aendern(f, (sterne - 3) * B.rufJeStern, ('Bewertung %d Sterne'):format(sterne))
    for p, id in pairs(F.dienst) do
        if id == f.id then FW.notify(p, ('Neue Bewertung: %d von 5 Sternen%s'):format(sterne, text ~= '' and (' – „' .. text:sub(1, 60) .. '“') or ''), sterne >= 3 and 'success' or 'warning') end
    end
    return true, ('Danke! %d Sterne für „%s“.'):format(sterne, f.name)
end

---Schnitt und Anzahl (für Übersicht, Handy, Website)
function Bewertungen.schnitt(f)
    local r = MySQL.single.await('SELECT COUNT(*) AS n, COALESCE(AVG(sterne), 0) AS schnitt FROM ds_firmen_bewertungen WHERE firma = ?', { f.id }) or {}
    return math.floor((tonumber(r.schnitt) or 0) * 10 + 0.5) / 10, tonumber(r.n) or 0
end

lib.callback.register('ds_firmen:server:bewertenOffen', function(src)
    if not F.drossel(src, 'bewertenOffen', 1000) then return {} end
    return Bewertungen.offen(FW.cid(src))
end)
lib.callback.register('ds_firmen:server:bewerten', function(src, firmaId, sterne, text)
    if not F.drossel(src, 'bewerten', 3000) then return false, 'Einen Moment …' end
    return Bewertungen.abgeben(src, firmaId, sterne, text)
end)

---Für andere Resources (Handy-Branchenbuch, Website): { schnitt, anzahl, neueste = { … } }
exports('Bewertungen', function(firmaId)
    local f = F.liste[tonumber(firmaId) or 0]
    if not f then return nil end
    local schnitt, n = Bewertungen.schnitt(f)
    return { schnitt = schnitt, anzahl = n, neueste = MySQL.query.await('SELECT name, sterne, text, zeit FROM ds_firmen_bewertungen WHERE firma = ? ORDER BY id DESC LIMIT 5', { f.id }) or {} }
end)

API['bewertungen.liste'] = { fn = function(_, f)
    local schnitt, n = Bewertungen.schnitt(f)
    local verteilung = { 0, 0, 0, 0, 0 }
    for _, r in ipairs(MySQL.query.await('SELECT sterne, COUNT(*) AS n FROM ds_firmen_bewertungen WHERE firma = ? GROUP BY sterne', { f.id }) or {}) do
        if verteilung[r.sterne] then verteilung[r.sterne] = tonumber(r.n) or 0 end
    end
    return true, { schnitt = schnitt, anzahl = n, verteilung = verteilung, ruf = Ruf.wert(f), sterne = Ruf.sterne(f),
        liste = MySQL.query.await('SELECT name, sterne, text, anlass, zeit FROM ds_firmen_bewertungen WHERE firma = ? ORDER BY id DESC LIMIT 30', { f.id }) or {} }
end }
