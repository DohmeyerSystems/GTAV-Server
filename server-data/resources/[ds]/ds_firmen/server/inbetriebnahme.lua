-- Inbetriebnahme (Phase 10): Standorte aus Vorlagen als Entwurf anlegen, Punkte prüfen, freigeben; Takte von Hand auslösen.
Inbetrieb = {}
local F = Firmen
local MAX_ABSTAND = 80.0   -- alle Punkte eines Standorts liegen höchstens so weit auseinander (sonst Tippfehler/falscher Ort)
local MAX_VOM_ANKER = 300.0

local LABEL = { theke = 'Theke', lager = 'Lager', buero = 'Büro', station = 'Arbeitsplatz', garage = 'Parkplatz', garageSpawn = 'Ausparkplatz' }

---Pflichtpunkte je Art: Theke, Lager, Büro; Arbeitsplatz bei Produktion/Gastro; Parkplatz bei Dienstleistern mit Garage
function Inbetrieb.pflicht(s)
    local t = Config.Typen[s.typ] or {}
    local l = { 'theke', 'lager', 'buero' }
    if t.station then l[#l + 1] = 'station' end
    if t.garage then l[#l + 1] = 'garage' l[#l + 1] = 'garageSpawn' end
    return l
end

local function abstand(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) end

---Prüfung → { ok, fehlt = { label… }, fehler = { text… }, hinweise = { text… } }
function Inbetrieb.pruefen(s)
    local r = { fehlt = {}, fehler = {}, hinweise = {} }
    local p = s.punkte or {}
    local da = {}
    for _, k in ipairs(Inbetrieb.pflicht(s)) do
        if type(p[k]) == 'table' and tonumber(p[k].x) then da[#da + 1] = { k = k, c = p[k] } else r.fehlt[#r.fehlt + 1] = LABEL[k] end
    end
    local weit, gleich = 0, true
    for i = 1, #da do
        for j = i + 1, #da do
            local d = abstand(da[i].c, da[j].c)
            if d > weit then weit = d end
            if d > 0.5 then gleich = false end
        end
    end
    if weit > MAX_ABSTAND then r.fehler[#r.fehler + 1] = ('Punkte liegen %.0f m auseinander (höchstens %.0f m) – ein Punkt steht am falschen Ort.'):format(weit, MAX_ABSTAND) end
    if #da > 1 and gleich then r.hinweise[#r.hinweise + 1] = 'Alle Punkte an derselben Stelle – Lager und Büro besser einzeln setzen.' end
    if p.anker and da[1] and abstand(p.anker, da[1].c) > MAX_VOM_ANKER then
        r.hinweise[#r.hinweise + 1] = ('%.0f m von der Vorlage entfernt – richtiger Ort?'):format(abstand(p.anker, da[1].c))
    end
    r.ok = #r.fehlt == 0 and #r.fehler == 0
    return r
end

---Vorlagen, die noch nicht angelegt sind
function Inbetrieb.neueVorlagen()
    local da, namen = {}, {}
    for _, s in pairs(F.standorte) do
        if s.vorlage then da[s.vorlage] = true end
        namen[s.name:lower()] = true
    end
    local l = {}
    for _, v in ipairs(Config.StandortVorlagen or {}) do
        if not da[v.key] and not namen[v.name:lower()] and Config.Typen[v.typ] then l[#l + 1] = v end
    end
    return l
end

---Entwürfe aus Vorlagen, die es in Config.StandortVorlagen nicht mehr gibt (z. B. MLO nicht mehr gestartet)
function Inbetrieb.veralteteVorlagen()
    local gibt = {}
    for _, v in ipairs(Config.StandortVorlagen or {}) do gibt[v.key] = true end
    local l = {}
    for _, s in pairs(F.standorte) do
        if s.status == 'entwurf' and s.vorlage and not gibt[s.vorlage] and Standorte.frei(s) and not s.shop then l[#l + 1] = s end
    end
    return l
end

---Veraltete Entwürfe löschen → Anzahl (nur unverkaufte Entwürfe; freigegebene Flächen bleiben)
function Inbetrieb.aufraeumen(src)
    local n = 0
    for _, s in ipairs(Inbetrieb.veralteteVorlagen()) do
        MySQL.query.await('DELETE FROM ds_firmen_standorte WHERE id = ?', { s.id })
        F.standorte[s.id] = nil
        TriggerClientEvent('ds_firmen:client:standortWeg', -1, s.id)
        n = n + 1
    end
    if n > 0 then
        Audit.log(nil, src, 'team.vorlagen.aufraeumen', { anzahl = n })
        FW.log(('%s entfernt %d veraltete Standort-Entwürfe'):format(src and FW.name(src) or 'Konsole', n), src and { source = src } or nil)
    end
    return n
end

---Fehlende Vorlagen als Entwurf anlegen → Anzahl
function Inbetrieb.importieren(src)
    local n = 0
    for _, v in ipairs(Inbetrieb.neueVorlagen()) do
        local t = Config.Typen[v.typ]
        local punkte = v.anker and { anker = { x = v.anker.x, y = v.anker.y, z = v.anker.z, genau = v.genau } } or {}
        local notiz = v.notiz and v.notiz:sub(1, 200) or nil
        local id = MySQL.insert.await("INSERT INTO ds_firmen_standorte (name, typ, preis, pacht, punkte, status, vorlage, notiz) VALUES (?, ?, ?, ?, ?, 'entwurf', ?, ?)",
            { v.name, v.typ, v.preis or t.preis, v.pacht or t.pacht, F.enc(punkte), v.key, notiz })
        if id then
            F.standorte[id] = { id = id, name = v.name, typ = v.typ, preis = v.preis or t.preis, pacht = v.pacht or t.pacht, punkte = punkte, status = 'entwurf', vorlage = v.key, notiz = notiz }
            n = n + 1
        end
    end
    if n > 0 then
        Audit.log(nil, src, 'team.vorlagen', { anzahl = n })
        FW.log(('%s importiert %d Standort-Vorlagen (Entwurf)'):format(src and FW.name(src) or 'Konsole', n), src and { source = src } or nil)
    end
    return n
end

function Inbetrieb.freigeben(src, s)
    if not s or s.status ~= 'entwurf' then return false, 'Kein Entwurf.' end
    local r = Inbetrieb.pruefen(s)
    if not r.ok then
        return false, #r.fehlt > 0 and ('Es fehlen: %s.'):format(table.concat(r.fehlt, ', ')) or r.fehler[1]
    end
    s.status = 'bereit'
    F.standortSpeichern(s)
    F.senden(s)
    Audit.log(nil, src, 'team.standort.freigeben', { id = s.id, name = s.name })
    FW.log(('%s gibt Standort „%s“ frei'):format(FW.name(src), s.name), { source = src })
    return true, ('„%s“ ist freigegeben und im Gewerbeamt zu kaufen.%s'):format(s.name, #r.hinweise > 0 and (' Hinweis: ' .. r.hinweise[1]) or '')
end

function Inbetrieb.zurueckstellen(src, s)
    if not s or s.status == 'entwurf' then return false, 'Ist schon ein Entwurf.' end
    if s.shop then return false, 'NPC-Läden bleiben freigegeben.' end
    if not Standorte.frei(s) then return false, 'Erst die Firma entziehen.' end
    s.status = 'entwurf'
    F.standortSpeichern(s)
    F.senden(s)
    Audit.log(nil, src, 'team.standort.entwurf', { id = s.id, name = s.name })
    return true, ('„%s“ ist wieder ein Entwurf (nicht kaufbar).'):format(s.name)
end

---Zahlen für /firmenstatus
function Inbetrieb.uebersicht()
    local u = { bereit = 0, entwurf = 0, maengel = {} }
    for _, s in pairs(F.standorte) do
        if s.status == 'entwurf' then u.entwurf = u.entwurf + 1
        else
            u.bereit = u.bereit + 1
            local r = Inbetrieb.pruefen(s)
            if not r.ok then u.maengel[#u.maengel + 1] = ('%s (%s)'):format(s.name, #r.fehlt > 0 and ('fehlt ' .. table.concat(r.fehlt, ', ')) or r.fehler[1]) end
        end
    end
    table.sort(u.maengel)
    u.vorlagen = #Inbetrieb.neueVorlagen()
    return u
end

lib.callback.register('ds_firmen:server:adminVorlagen', function(src)
    if not FW.istAdmin(src) then return false, 'Nicht erlaubt.' end
    local n = Inbetrieb.importieren(src)
    return true, n > 0 and ('%d Vorlagen als Entwurf angelegt – jetzt hinfahren, Punkte setzen, freigeben.'):format(n) or 'Alle Vorlagen sind schon angelegt.'
end)
lib.callback.register('ds_firmen:server:adminVorlagenAufraeumen', function(src)
    if not FW.istAdmin(src) then return false, 'Nicht erlaubt.' end
    local n = Inbetrieb.aufraeumen(src)
    return true, n > 0 and ('%d veraltete Entwürfe entfernt.'):format(n) or 'Keine veralteten Entwürfe.'
end)
lib.callback.register('ds_firmen:server:adminFreigeben', function(src, id)
    if not FW.istAdmin(src) then return false, 'Nicht erlaubt.' end
    return Inbetrieb.freigeben(src, F.standorte[tonumber(id) or 0])
end)
lib.callback.register('ds_firmen:server:adminZurueckstellen', function(src, id)
    if not FW.istAdmin(src) then return false, 'Nicht erlaubt.' end
    return Inbetrieb.zurueckstellen(src, F.standorte[tonumber(id) or 0])
end)

---------------------------------------------------------------------------
-- /firmentakt <name>: einen Hintergrundtakt sofort ausführen (Ingame-Test: Lohn, Pacht, Kreditraten, Verträge, Wartung …)
---------------------------------------------------------------------------

lib.addCommand('firmentakt', { help = 'Hintergrundtakt sofort ausführen (Team) – ohne Namen: Liste', params = { { name = 'name', type = 'string', help = 'z. B. Lohn, Pacht, Wartung', optional = true } } },
    function(src, args)
        if src ~= 0 and not FW.istAdmin(src) then return FW.notify(src, 'Nicht erlaubt.', 'error') end
        local gesucht = args.name and args.name:lower()
        local treffer
        for _, t in ipairs(Takt.status()) do
            if gesucht and t.name:lower():find(gesucht, 1, true) == 1 then treffer = t break end
        end
        if not treffer then
            local namen = {}
            for _, t in ipairs(Takt.status()) do namen[#namen + 1] = t.name end
            local text = ('Takte: %s'):format(table.concat(namen, ', '))
            if src == 0 then print('[ds_firmen] ' .. text) else FW.notify(src, text, 'inform') end
            return
        end
        local ok, msg = Takt.jetzt(treffer.name)
        local text = ok and ('„%s“ ausgeführt (%d ms).'):format(treffer.name, treffer.dauerMs) or ('„%s“: %s'):format(treffer.name, tostring(msg))
        if src == 0 then print('[ds_firmen] ' .. text) else FW.notify(src, text, ok and 'success' or 'error') end
        FW.log(('%s löst den Takt „%s“ von Hand aus'):format(src == 0 and 'Konsole' or FW.name(src), treffer.name), src ~= 0 and { source = src } or nil)
    end)
