-- Startklar: Prüfliste für die Inbetriebnahme (/startklar), Rundgang zu allen Punkten, Bericht (/startbericht).
-- Ergebnisse liegen in data/status.json, der Bericht in data/bericht.md – beides kommt mit sync.sh ins Repo.

local RES = GetCurrentResourceName()
local STATUS = { ok = 'in Ordnung', fehler = 'Problem', uebersprungen = 'übersprungen' }

local stand
do
    local ok, d = pcall(json.decode, LoadResourceFile(RES, 'data/status.json') or '')
    stand = ok and type(d) == 'table' and d or {}
    stand.aufgaben = stand.aufgaben or {}
    stand.punkte = stand.punkte or {}
end

local function speichern() SaveResourceFile(RES, 'data/status.json', json.encode(stand, { indent = true, sort_keys = true }), -1) end
local function darf(src) return src == 0 or IsPlayerAceAllowed(src, 'command.startklar') end
local function name(src)
    if src == 0 then return 'Konsole' end
    local p = exports.qbx_core:GetPlayer(src)
    return p and ('%s %s'):format(p.PlayerData.charinfo.firstname, p.PlayerData.charinfo.lastname) or GetPlayerName(src)
end
local function log(msg, src)
    if GetResourceState('ds_logs') == 'started' then exports.ds_logs:Log('team', '[Startklar] ' .. msg, { source = src }) end
end
local function rund(v) v = tonumber(v) return v and math.floor(v * 100 + 0.5) / 100 or nil end

-- Drosselung gegen Doppelklicks
local zuletzt = {}
local function drossel(src)
    local t = GetGameTimer()
    if zuletzt[src] and t - zuletzt[src] < 250 then return false end
    zuletzt[src] = t
    return true
end

---------------------------------------------------------------------------
-- Daten für das Menü
---------------------------------------------------------------------------

lib.callback.register('ds_startklar:server:uebersicht', function(src)
    if not darf(src) then return nil end
    local auto = {}
    for _, r in ipairs(Pruefungen.alle()) do auto[r.id] = r end
    local gruppen = Punkte.alle()
    local zaehler = {}
    for _, g in ipairs(gruppen) do
        local z = { n = #g.punkte, ok = 0, fehler = 0 }
        for _, p in ipairs(g.punkte) do
            local s = stand.punkte[p.id]
            if s and s.status == 'ok' then z.ok = z.ok + 1 elseif s and s.status == 'fehler' then z.fehler = z.fehler + 1 end
        end
        zaehler[g.id] = z
    end
    local titel = {}
    for _, g in ipairs(gruppen) do titel[g.id] = g.titel end
    return { aufgaben = stand.aufgaben, auto = auto, gruppen = zaehler, titel = titel }
end)

lib.callback.register('ds_startklar:server:gruppe', function(src, id)
    if not darf(src) then return nil end
    for _, g in ipairs((Punkte.alle())) do
        if g.id == id then
            for _, p in ipairs(g.punkte) do p.stand = stand.punkte[p.id] end
            return g
        end
    end
end)

lib.callback.register('ds_startklar:server:pruefen', function(src, id)
    if not darf(src) then return nil end
    return Pruefungen.eine(id)
end)

---------------------------------------------------------------------------
-- Ergebnisse speichern
---------------------------------------------------------------------------

lib.callback.register('ds_startklar:server:aufgabe', function(src, id, status, notiz)
    if not darf(src) or not drossel(src) then return false end
    local gibt = false
    for _, a in ipairs(Config.Aufgaben) do if a.id == id then gibt = true end end
    if not gibt or (status ~= 'offen' and not STATUS[status]) then return false end
    if status == 'offen' then
        stand.aufgaben[id] = nil
    else
        stand.aufgaben[id] = { status = status, notiz = type(notiz) == 'string' and notiz:sub(1, 500) or '', tester = name(src), zeit = os.time() }
    end
    speichern()
    log(('%s: Aufgabe %s → %s'):format(name(src), id, STATUS[status] or 'offen'), src)
    return true
end)

---Punkt bewerten; bei Problem optional die richtige Stelle (eigene Position) mitschicken
lib.callback.register('ds_startklar:server:punkt', function(src, id, status, notiz, hier)
    if not darf(src) or not drossel(src) or type(id) ~= 'string' or #id > 200 then return false end
    if status ~= 'offen' and not STATUS[status] then return false end
    if status == 'offen' then
        stand.punkte[id] = nil
    else
        local e = { status = status, notiz = type(notiz) == 'string' and notiz:sub(1, 300) or '', tester = name(src), zeit = os.time() }
        if status == 'fehler' and hier then
            local ped = GetPlayerPed(src)
            local veh = GetVehiclePedIsIn(ped, false)
            local ent = veh ~= 0 and veh or ped
            local c = GetEntityCoords(ent)
            e.richtig = { x = rund(c.x), y = rund(c.y), z = rund(c.z), w = rund(GetEntityHeading(ent)), fahrzeug = veh ~= 0 or nil }
        end
        stand.punkte[id] = e
    end
    speichern()
    if status == 'fehler' then log(('%s meldet Problem bei %s: %s'):format(name(src), id, notiz or ''), src) end
    return true
end)

---------------------------------------------------------------------------
-- Bericht
---------------------------------------------------------------------------

local SYMBOL = { ok = 'OK', warnung = 'WARNUNG', fehler = 'FEHLER' }

local function bericht()
    local t = { ('# Startklar-Bericht (%s)'):format(os.date('%d.%m.%Y %H:%M')), '' }
    local auto = Pruefungen.alle()
    local z = { ok = 0, warnung = 0, fehler = 0 }
    for _, r in ipairs(auto) do z[r.stufe] = z[r.stufe] + 1 end
    t[#t + 1] = ('Automatische Prüfungen: %d in Ordnung, **%d Warnungen**, **%d Fehler**.'):format(z.ok, z.warnung, z.fehler)
    t[#t + 1] = ''
    t[#t + 1] = '## Automatische Prüfungen'
    t[#t + 1] = ''
    for _, r in ipairs(auto) do
        t[#t + 1] = ('- **%s** %s'):format(SYMBOL[r.stufe] or r.stufe, r.titel)
        for _, zl in ipairs(r.zeilen) do t[#t + 1] = '  - ' .. zl end
    end
    t[#t + 1] = ''

    -- Punkte mit Problem (das Wichtigste für die Fehlerbehebung)
    local probleme = {}
    for id, s in pairs(stand.punkte) do if s.status == 'fehler' then probleme[#probleme + 1] = { id = id, s = s } end end
    table.sort(probleme, function(a, b) return a.id < b.id end)
    local aktuell = {}
    for _, g in ipairs((Punkte.alle())) do for _, p in ipairs(g.punkte) do aktuell[p.id] = p end end
    t[#t + 1] = ('## Punkte mit Problem (%d)'):format(#probleme)
    t[#t + 1] = ''
    if #probleme == 0 then t[#t + 1] = 'Keine.' end
    for _, e in ipairs(probleme) do
        local p, s = aktuell[e.id], e.s
        t[#t + 1] = ('- `%s`'):format(e.id)
        if p then t[#t + 1] = ('  - jetzt: %.2f, %.2f, %.2f%s%s'):format(p.x, p.y, p.z, p.w and (', Blick %.1f'):format(p.w) or '', p.orte and ' (über /orte verschoben)' or '') end
        if s.richtig then t[#t + 1] = ('  - richtig: %.2f, %.2f, %.2f, Blick %.1f%s'):format(s.richtig.x, s.richtig.y, s.richtig.z, s.richtig.w or 0, s.richtig.fahrzeug and ' (Fahrzeug)' or '') end
        t[#t + 1] = ('  - Notiz: %s (%s, %s)'):format(s.notiz ~= '' and s.notiz or '–', s.tester or '?', os.date('%d.%m. %H:%M', s.zeit or 0))
    end
    t[#t + 1] = ''

    t[#t + 1] = '## Aufgaben'
    for _, b in ipairs(Config.Bloecke) do
        t[#t + 1] = ''
        t[#t + 1] = ('### %s %s'):format(b.id, b.titel)
        t[#t + 1] = ''
        t[#t + 1] = '| Aufgabe | Ergebnis | Notiz | Wer | Wann |'
        t[#t + 1] = '|---|---|---|---|---|'
        for _, a in ipairs(Config.Aufgaben) do
            if a.block == b.id then
                local s = stand.aufgaben[a.id]
                t[#t + 1] = ('| %s %s | %s | %s | %s | %s |'):format(a.id, a.titel, s and STATUS[s.status] or 'offen',
                    s and (s.notiz or ''):gsub('|', '/'):gsub('\n', ' ') or '', s and s.tester or '', s and os.date('%d.%m. %H:%M', s.zeit or 0) or '')
            end
        end
    end
    t[#t + 1] = ''

    t[#t + 1] = '## Rundgang'
    t[#t + 1] = ''
    t[#t + 1] = '| Gruppe | Punkte | geprüft | Problem |'
    t[#t + 1] = '|---|---|---|---|'
    for _, g in ipairs((Punkte.alle())) do
        local ok, f = 0, 0
        for _, p in ipairs(g.punkte) do
            local s = stand.punkte[p.id]
            if s and s.status == 'fehler' then f = f + 1 elseif s then ok = ok + 1 end
        end
        t[#t + 1] = ('| %s | %d | %d | %d |'):format(g.titel, #g.punkte, ok + f, f)
    end
    return table.concat(t, '\n') .. '\n', z, #probleme
end

local function berichtSpeichern(src)
    local text, z, probleme = bericht()
    local ok = SaveResourceFile(RES, 'data/bericht.md', text, -1)
    local msg = ok and ('Bericht gespeichert: ds_startklar/data/bericht.md (%d Fehler, %d Warnungen, %d Punkte mit Problem). Hochladen: sudo ./scripts/sync.sh "Startklar-Bericht"'):format(z.fehler, z.warnung, probleme)
        or 'Bericht konnte nicht gespeichert werden.'
    if src == 0 then print('[ds_startklar] ' .. msg) else lib.notify(src, { title = 'Startklar', description = msg, type = ok and 'success' or 'error', duration = 10000 }) end
    return ok
end

lib.callback.register('ds_startklar:server:bericht', function(src)
    if not darf(src) then return false end
    return berichtSpeichern(src)
end)

lib.addCommand('startklar', { help = 'Inbetriebnahme: Prüfliste, automatische Prüfungen, Rundgang zu allen Punkten (Team)', restricted = Config.Recht }, function(src)
    if src == 0 then
        for _, r in ipairs(Pruefungen.alle()) do
            print(('[ds_startklar] %-8s %s: %s'):format(SYMBOL[r.stufe] or r.stufe, r.titel, table.concat(r.zeilen, ' | ')))
        end
        return
    end
    TriggerClientEvent('ds_startklar:client:menu', src)
end)

lib.addCommand('startbericht', { help = 'Startklar-Bericht speichern: ds_startklar/data/bericht.md (Team)', restricted = Config.Recht }, function(src)
    berichtSpeichern(src)
end)
