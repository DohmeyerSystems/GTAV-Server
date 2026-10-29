-- Automatische Prüfungen: lesen nur (Resource-Status, Convars, Daten-Dateien, GlobalState, Zähler in der Datenbank).
Pruefungen = {}

local function ergebnis(stufe, ...) return { stufe = stufe, zeilen = { ... } } end
local function leer(t) return t == nil or (type(t) == 'table' and next(t) == nil) end
local function gesetzt(state) return not leer(GlobalState[state]) end
local function anzahl(t) local n = 0 if type(t) == 'table' then for _ in pairs(t) do n = n + 1 end end return n end
---Ingame-Punkt: 'nie' (leer), 'standard' (steht noch am Config-Ort) oder 'gesetzt'
local function ingame(state)
    local wert = GlobalState[state]
    if leer(wert) then return 'nie' end
    for _, q in ipairs(Config.Ingame) do
        if q.state == state and q.standard and type(wert) == 'table' and wert.x then
            local s = Punkte.standard(q.res, q.standard)
            if s and math.abs(s.x - wert.x) < 0.05 and math.abs(s.y - wert.y) < 0.05 then return 'standard' end
        end
    end
    return 'gesetzt'
end
local function zahl(sql, p)
    local ok, v = pcall(MySQL.scalar.await, sql, p or {})
    return ok and tonumber(v) or nil
end

local P = {}

P.resources = function()
    local gestoppt = {}
    for i = 0, GetNumResources() - 1 do
        local r = GetResourceByFindIndex(i)
        local pfad = r and GetResourcePath(r) or ''
        if pfad:find('/[ds]/', 1, true) and GetResourceState(r) ~= 'started' then gestoppt[#gestoppt + 1] = ('%s (%s)'):format(r, GetResourceState(r)) end
    end
    for _, r in ipairs(Config.Pflicht) do
        if GetResourceState(r) ~= 'started' then gestoppt[#gestoppt + 1] = ('%s (%s)'):format(r, GetResourceState(r)) end
    end
    if #gestoppt == 0 then return ergebnis('ok', 'Alle Resources in [ds] und die Pflicht-Resources laufen.') end
    return ergebnis('fehler', 'Nicht gestartet: ' .. table.concat(gestoppt, ', '))
end

P.convars = function()
    local z, stufe = {}, 'ok'
    if GetConvar('ds_firmen_testmodus', '0') == '1' then
        stufe = 'warnung'
        z[#z + 1] = 'ds_firmen_testmodus ist 1: erzeugt Testgeld und Waren. Auf dem Live-Server auf 0 stellen.'
    else
        z[#z + 1] = 'Firmen-Testmodus aus.'
    end
    if GetConvar('onesync', 'off') == 'off' then stufe = 'fehler' z[#z + 1] = 'OneSync ist aus (onesync on in server.cfg).' else z[#z + 1] = 'OneSync an.' end
    local name = GetConvar('sv_hostname', '')
    if name == '' or name:find('FXServer', 1, true) then stufe = stufe == 'ok' and 'warnung' or stufe z[#z + 1] = 'Servername (sv_hostname) fehlt oder ist der Standard.' end
    z[#z + 1] = ('Plätze: %d'):format(GetConvarInt('sv_maxclients', 0))
    return { stufe = stufe, zeilen = z }
end

P.webhook = function()
    -- nur ob gesetzt, der Wert wird nie gelesen oder ausgegeben
    if GetConvar('ds_logs:webhook', '') ~= '' then return ergebnis('ok', 'Discord-Webhook ist gesetzt.') end
    return ergebnis('warnung', 'Kein Discord-Webhook: Logs gehen nur in die Konsole. In secrets.cfg eintragen.')
end

P.polizei = function()
    local z, stufe = {}, 'ok'
    local ok, jobs = pcall(function() return exports.qbx_core:GetJobs() end)
    local police = ok and type(jobs) == 'table' and jobs.police
    local raenge = police and anzahl(police.grades) or 0
    if raenge == 0 then stufe = 'fehler' z[#z + 1] = 'Job „police“ ohne Ränge in qbx_core.' else z[#z + 1] = ('Polizei: %d Ränge.'):format(raenge) end
    if not gesetzt('ds_pd_punkte') then stufe = stufe == 'ok' and 'warnung' or stufe z[#z + 1] = 'Revierpunkte noch nie mit /pdpunkt gesetzt (es gelten die Standardwerte).' else z[#z + 1] = 'Revierpunkte gesetzt.' end
    local zellen = anzahl(GlobalState.ds_zellen)
    if zellen == 0 then stufe = 'fehler' z[#z + 1] = 'Keine Zellen angelegt (/zellen).' else z[#z + 1] = ('%d Zellen.'):format(zellen) end
    return { stufe = stufe, zeilen = z }
end

P.karte = function()
    local roh = LoadResourceFile('ds_karte', 'data/karte.json')
    if not roh or #roh < 1000 then return ergebnis('fehler', 'ds_karte/data/karte.json fehlt: /kartescan ausführen. Ohne Scan keine Adressen, PLZ und Gang-Gebiete.') end
    return ergebnis('ok', ('Kartenscan vorhanden (%d KB).'):format(math.floor(#roh / 1024)))
end

P.firmen = function()
    local z, stufe = {}, 'ok'
    if ingame('ds_firmen_gewerbeamt') ~= 'gesetzt' then stufe = 'warnung' z[#z + 1] = 'Gewerbeamt noch nicht gesetzt (/gewerbeamtsetzen): es steht am Standardort.' else z[#z + 1] = 'Gewerbeamt gesetzt.' end
    local bereit = zahl("SELECT COUNT(*) FROM ds_firmen_standorte WHERE status = 'bereit'")
    local entwurf = zahl("SELECT COUNT(*) FROM ds_firmen_standorte WHERE status = 'entwurf'")
    if not bereit then stufe = 'fehler' z[#z + 1] = 'Tabelle ds_firmen_standorte nicht lesbar.'
    elseif bereit == 0 then stufe = 'fehler' z[#z + 1] = 'Keine freigegebenen Gewerbeflächen: /firmenadmin → Vorlagen importieren, Punkte setzen, freigeben.'
    else z[#z + 1] = ('%d Gewerbeflächen freigegeben, %d Entwürfe.'):format(bereit, entwurf or 0) end
    if GetConvar('ds_firmen_testmodus', '0') ~= '1' then
        local test = zahl("SELECT COUNT(*) FROM ds_firmen_standorte WHERE notiz = '[TEST]'")
        if test and test > 0 then stufe = stufe == 'ok' and 'warnung' or stufe z[#z + 1] = ('%d Testflächen aus dem Testmodus noch in der Datenbank.'):format(test) end
    end
    return { stufe = stufe, zeilen = z }
end

P.arbeitsamt = function()
    if ingame('ds_arbeitsamt_ort') == 'gesetzt' then return ergebnis('ok', 'Arbeitsamt gesetzt.') end
    return ergebnis('warnung', 'Arbeitsamt noch nicht gesetzt (/arbeitsamtsetzen): es steht am Standardort.')
end

P.werkstatt = function()
    local n = anzahl(GlobalState.ds_werkstatt_punkte)
    if n == 0 then return ergebnis('warnung', 'Keine Werkstatt-Punkte gesetzt (/werkstattpunkt).') end
    return ergebnis('ok', ('Punkte für %d Werkstätten gesetzt.'):format(n))
end

P.handy = function()
    if ingame('ds_handy_laden') == 'gesetzt' then return ergebnis('ok', 'Mobilfunkladen gesetzt.') end
    return ergebnis('warnung', 'Mobilfunkladen noch nicht gesetzt (/handyladen): er steht am geschätzten Standardort.')
end

P.immobilien = function()
    local z, stufe = {}, 'ok'
    if not gesetzt('ds_moebelhaus') then stufe = 'warnung' z[#z + 1] = 'Möbelhaus noch nicht gesetzt (/moebelhaus).' else z[#z + 1] = 'Möbelhaus gesetzt.' end
    local n = zahl('SELECT COUNT(*) FROM ds_immobilien')
    if not n then stufe = 'fehler' z[#z + 1] = 'Tabelle ds_immobilien nicht lesbar.'
    elseif n == 0 then stufe = stufe == 'ok' and 'warnung' or stufe z[#z + 1] = 'Noch keine Immobilien angelegt (/immo).'
    else z[#z + 1] = ('%d Immobilien.'):format(n) end
    return { stufe = stufe, zeilen = z }
end

P.alltag = function()
    local n = anzahl(GlobalState.ds_alltag_orte)
    if n == 0 then return ergebnis('warnung', 'Keine Toiletten/Duschen gesetzt (/alltag).') end
    return ergebnis('ok', ('%d Toiletten/Duschen.'):format(n))
end

P.krimi = function()
    local o = GlobalState.ds_krimi_orte
    local teile, summe = {}, 0
    for art, l in pairs(type(o) == 'table' and o or {}) do teile[#teile + 1] = ('%s %d'):format(art, anzahl(l)) summe = summe + anzahl(l) end
    if summe == 0 then return ergebnis('warnung', 'Keine Krimi-Orte gesetzt (/krimi). Erst nötig, wenn Polizei und Rettungsdienst stehen.') end
    table.sort(teile)
    return ergebnis('ok', 'Gesetzt: ' .. table.concat(teile, ', '))
end

-- Doppelte Orte in ds_orte (zwei verschiedene Punkte auf derselben Stelle: meist aus Versehen beide hier gesetzt)
P.orte = function()
    local ok, d = pcall(json.decode, LoadResourceFile('ds_orte', 'data/orte.json') or '')
    if not ok or type(d) ~= 'table' then return ergebnis('ok', 'Keine verschobenen Orte.') end
    local keys = {}
    for k, v in pairs(d) do if type(v) == 'table' and v.x and not k:find('^ox_inventory:') then keys[#keys + 1] = k end end
    table.sort(keys)
    local z = {}
    for i = 1, #keys do
        for j = i + 1, #keys do
            local a, b = d[keys[i]], d[keys[j]]
            if math.abs(a.x - b.x) < 0.05 and math.abs(a.y - b.y) < 0.05 and math.abs(a.z - b.z) < 0.05 then
                z[#z + 1] = ('%s und %s liegen auf derselben Stelle (%.2f, %.2f, %.2f).'):format(keys[i], keys[j], a.x, a.y, a.z)
            end
        end
    end
    if #z == 0 then return ergebnis('ok', ('%d verschobene Orte, keine Doppelten.'):format(#keys)) end
    return { stufe = 'warnung', zeilen = z }
end

-- Lesefehler im Rundgang (Config ließ sich nicht auswerten)
P.configs = function()
    local _, fehler = Punkte.alle()
    if #fehler == 0 then return ergebnis('ok', 'Alle Configs lesbar.') end
    return { stufe = 'warnung', zeilen = fehler }
end

Pruefungen.TITEL = {
    resources = 'Resources', convars = 'Servereinstellungen', webhook = 'Discord-Webhook', polizei = 'Polizei', karte = 'Kartenscan',
    firmen = 'Firmen', arbeitsamt = 'Arbeitsamt', werkstatt = 'Werkstätten', handy = 'Mobilfunkladen', immobilien = 'Immobilien',
    alltag = 'Alltag', krimi = 'Kriminalität', orte = 'Orte (/orte)', configs = 'Configs',
}
Pruefungen.REIHENFOLGE = { 'resources', 'convars', 'webhook', 'polizei', 'karte', 'firmen', 'arbeitsamt', 'werkstatt', 'handy', 'immobilien', 'alltag', 'krimi', 'orte', 'configs' }

function Pruefungen.eine(id)
    local f = P[id]
    if not f then return nil end
    local ok, r = pcall(f)
    if not ok then r = ergebnis('fehler', 'Prüfung abgebrochen: ' .. tostring(r):sub(1, 160)) end
    r.id, r.titel = id, Pruefungen.TITEL[id] or id
    return r
end

function Pruefungen.alle()
    local l = {}
    for _, id in ipairs(Pruefungen.REIHENFOLGE) do l[#l + 1] = Pruefungen.eine(id) end
    return l
end
