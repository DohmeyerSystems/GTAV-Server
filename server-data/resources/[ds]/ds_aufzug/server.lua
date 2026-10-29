-- Aufzüge (Server): Daten in data/aufzuege.json, Kabinen-Steuerung, Zugang je Etage.
-- Aufzug = { id, name, etagen = { { name, kurz, x, y, z, w, jobs = { [job] = Mindestrang }, dienst, karte = code,
--            besitz = { art = 'firma'|'immo', id, name }, oeffentlich, personen = { [citizenid] = name } } } }
-- Kabine (nur im Speicher): steht an einer Etage oder fährt; Rufe von außen + Ziele der Fahrgäste, abgearbeitet wie ein echter Aufzug.

local RES = GetCurrentResourceName()
local AUFZUEGE
local K = {}            -- [aufzugId] = Kabine
local beobachter = {}   -- [aufzugId] = { [src] = true } (Bedienfeld an einer Etage offen)
local fahrgast = {}     -- [src] = aufzugId

local function jetzt() return GetGameTimer() end
local function log(msg, src)
    if GetResourceState('ds_logs') == 'started' then exports.ds_logs:Log('team', '[Aufzug] ' .. msg, { source = src }) else print('[ds_aufzug] ' .. msg) end
end
local function notify(src, msg, art) lib.notify(src, { title = 'Aufzug', description = msg, type = art or 'inform' }) end
local function spieler(src) return exports.qbx_core:GetPlayer(src) end
local function cidVon(src) local p = spieler(src) return p and p.PlayerData.citizenid end
local function nameVon(src)
    local p = spieler(src)
    return p and ('%s %s'):format(p.PlayerData.charinfo.firstname, p.PlayerData.charinfo.lastname) or GetPlayerName(src)
end
local function text(v, max)
    if type(v) ~= 'string' then return nil end
    v = v:gsub('[%c]', ''):gsub('^%s+', ''):gsub('%s+$', '')
    return v ~= '' and v:sub(1, max or 40) or nil
end
local function rund(v) return math.floor(v * 100 + 0.5) / 100 end
local function pos(src) return GetEntityCoords(GetPlayerPed(src)) end
local function code() return ('%06x%06x'):format(math.random(0, 0xffffff), math.random(0, 0xffffff)) end

---Kurzname für die Anzeige (EG, 2, -1, D …)
local function kurzVon(name, i)
    local n = tostring(name or ''):lower()
    local zahl = n:match('^(%-?%d+)')
    if zahl then return zahl end
    if n:find('erdgeschoss', 1, true) or n == 'eg' then return 'EG' end
    if n:find('tiefgarage', 1, true) then return 'TG' end
    if n:find('keller', 1, true) or n:find('untergeschoss', 1, true) then return 'UG' end
    if n:find('dach', 1, true) then return 'D' end
    if n:find('lobby', 1, true) then return 'L' end
    return tostring(i)
end

local function beschraenkt(e)
    if e.besitz and e.oeffentlich then return false end
    return (e.jobs ~= nil and next(e.jobs) ~= nil) or e.karte ~= nil or e.besitz ~= nil or (e.personen ~= nil and next(e.personen) ~= nil)
end

---Für alle sichtbar (GlobalState): ohne Kartencodes und Personenlisten
local function oeffentlich()
    local l = {}
    for _, a in ipairs(AUFZUEGE) do
        local et = {}
        for i, e in ipairs(a.etagen) do
            et[i] = { name = e.name, kurz = e.kurz, x = e.x, y = e.y, z = e.z, w = e.w, gesperrt = beschraenkt(e) }
        end
        l[#l + 1] = { id = a.id, name = a.name, etagen = et }
    end
    return l
end

do
    local ok, d = pcall(json.decode, LoadResourceFile(RES, 'data/aufzuege.json') or '')
    AUFZUEGE = ok and type(d) == 'table' and d or {}
    local ids, neu = {}, 0
    for _, a in ipairs(AUFZUEGE) do if a.id then ids[a.id] = true end end
    for _, a in ipairs(AUFZUEGE) do
        if not a.id then -- ältere Daten: feste ID nachtragen
            repeat neu = neu + 1 until not ids['a' .. neu]
            a.id = 'a' .. neu
            ids[a.id] = true
        end
        for i, e in ipairs(a.etagen or {}) do e.kurz = e.kurz or kurzVon(e.name, i) end
    end
    GlobalState.ds_aufzuege = oeffentlich()
end

local function suchen(id)
    for i, a in ipairs(AUFZUEGE) do if a.id == id then return a, i end end
end

local function neueId()
    local n = #AUFZUEGE
    repeat n = n + 1 until not suchen('a' .. n)
    return 'a' .. n
end

---------------------------------------------------------------------------
-- Zugang
---------------------------------------------------------------------------

local function jobOk(src, e)
    if not e.jobs or not next(e.jobs) then return false end
    local p = spieler(src)
    local j = p and p.PlayerData.job
    if not j then return false end
    local min = e.jobs[j.name]
    if not min or (j.grade and j.grade.level or 0) < min then return false end
    return not e.dienst or j.onduty == true
end

local function hatKarte(src, c)
    if not c then return false end
    for _, it in pairs(exports.ox_inventory:Search(src, 'slots', Config.KartenItem) or {}) do
        if it.metadata and it.metadata.code == c then return true end
    end
    return false
end

---Firmenmitglied / Schlüsselinhaber (verwalten = Inhaberrechte)
local function besitzZugang(src, b, verwalten)
    if not b then return false end
    if b.art == 'firma' and GetResourceState('ds_firmen') == 'started' then
        if verwalten then
            local ok, r = pcall(function() return exports.ds_firmen:Darf(src, b.id, Config.FirmenRecht) end)
            return ok and r == true
        end
        local ok, l = pcall(function() return exports.ds_firmen:GetFirmen(src) end)
        for _, f in ipairs(ok and type(l) == 'table' and l or {}) do if f.id == b.id then return true end end
    elseif b.art == 'immo' and GetResourceState('ds_immobilien') == 'started' then
        local ok, z = pcall(function() return exports.ds_immobilien:Zugang(src, b.id) end)
        if ok and z then if verwalten then return z.besitzer == true end return z.schluessel == true end
    end
    return false
end

local function zugang(src, e)
    if not beschraenkt(e) then return true end
    if jobOk(src, e) or hatKarte(src, e.karte) or besitzZugang(src, e.besitz, false) then return true end
    local cid = cidVon(src)
    return cid ~= nil and e.personen ~= nil and e.personen[cid] ~= nil
end

local function darfVerwalten(src, e) return e.besitz ~= nil and besitzZugang(src, e.besitz, true) end

---------------------------------------------------------------------------
-- Kabine
---------------------------------------------------------------------------

local function kabine(a)
    local k = K[a.id]
    if not k then
        k = { pos = 1, zustand = 'steht', tuer = 'zu', rufe = {}, gaeste = {}, richtung = 1, tuerBis = 0 }
        K[a.id] = k
    end
    if k.pos > #a.etagen then k.pos = math.max(1, #a.etagen) end
    return k
end

---Wartepunkt der Fahrgäste: unter der untersten Etage (alle zusammen, für andere nicht hörbar)
local function schacht(a)
    local unten = a.etagen[1]
    for _, e in ipairs(a.etagen) do if e.z < unten.z then unten = e end end
    return { x = unten.x, y = unten.y, z = unten.z - Config.Schacht }
end

local function zustand(a, k, src)
    local rufe, ziele, n = {}, {}, 0
    for i in pairs(k.rufe) do rufe[#rufe + 1] = i end
    for _, g in pairs(k.gaeste) do
        n = n + 1
        if g.ziel then ziele[#ziele + 1] = g.ziel end
    end
    local g = src and k.gaeste[src]
    return { id = a.id, pos = k.pos, zustand = k.zustand, tuer = k.tuer, von = k.von, nach = k.nach,
        rest = k.zustand == 'faehrt' and math.max(0, k.bis - jetzt()) or 0, dauer = k.dauer, rufe = rufe, ziele = ziele,
        personen = n, drin = g ~= nil, meinZiel = g and g.ziel or nil }
end

local function senden(a, k)
    local an = {}
    for s in pairs(k.gaeste) do an[s] = true end
    for s in pairs(beobachter[a.id] or {}) do an[s] = true end
    for s in pairs(an) do TriggerClientEvent('ds_aufzug:client:status', s, zustand(a, k, s)) end
end

---Gong / Türgeräusch für alle in der Nähe einer Etage
local function geraeusch(a, i, art)
    local e = a.etagen[i]
    if not e then return end
    local c = vec3(e.x, e.y, e.z)
    for _, id in ipairs(GetPlayers()) do
        local s = tonumber(id)
        if not fahrgast[s] and #(pos(s) - c) <= Config.DingRadius then TriggerClientEvent('ds_aufzug:client:geraeusch', s, c, art) end
    end
end

local function aussteigen(a, k, src, i)
    k.gaeste[src] = nil
    fahrgast[src] = nil
    local e = a.etagen[i] or a.etagen[1]
    TriggerClientEvent('ds_aufzug:client:aussteigen', src, { x = e.x, y = e.y, z = e.z, w = e.w })
end

local function oeffnen(a, k, i)
    k.tuer, k.tuerBis = 'offen', jetzt() + Config.TuerOffen * 1000
    k.rufe[i] = nil
    geraeusch(a, i, 'ding')
    for s, g in pairs(k.gaeste) do if g.ziel == i then aussteigen(a, k, s, i) end end
    senden(a, k)
end

---Nächstes Ziel wie ein echter Aufzug: in Fahrtrichtung zuerst, dann umkehren
local function naechstes(k)
    local ziele = {}
    for i in pairs(k.rufe) do ziele[i] = true end
    for _, g in pairs(k.gaeste) do if g.ziel then ziele[g.ziel] = true end end
    if ziele[k.pos] then return k.pos end
    local best
    for _, r in ipairs({ k.richtung, -k.richtung }) do
        for i in pairs(ziele) do
            if (i - k.pos) * r > 0 and (not best or math.abs(i - k.pos) < math.abs(best - k.pos)) then best = i end
        end
        if best then return best end
    end
end

---Alle Fahrgäste raus (Aufzug umgebaut oder gelöscht)
local function raeumen(a)
    local k = K[a.id]
    if not k then return end
    for s, g in pairs(k.gaeste) do aussteigen(a, k, s, g.ein) end
    K[a.id] = nil
end

CreateThread(function()
    while true do
        Wait(200)
        local t = jetzt()
        for _, a in ipairs(AUFZUEGE) do
            local k = K[a.id]
            if k then
                if k.zustand == 'faehrt' then
                    if t >= k.bis then
                        k.zustand, k.pos, k.von, k.nach = 'steht', k.nach, nil, nil
                        oeffnen(a, k, k.pos)
                    end
                elseif k.tuer == 'offen' then
                    if t >= k.tuerBis then
                        k.tuer = 'zu'
                        geraeusch(a, k.pos, 'zu')
                        senden(a, k)
                    end
                else
                    local ziel = naechstes(k)
                    if ziel == k.pos then
                        oeffnen(a, k, ziel)
                    elseif ziel then
                        k.zustand, k.von, k.nach = 'faehrt', k.pos, ziel
                        k.richtung = ziel > k.pos and 1 or -1
                        k.dauer = math.floor((Config.TuerSchliessen + math.abs(ziel - k.pos) * Config.ProEtage) * 1000)
                        k.bis = t + k.dauer
                        senden(a, k)
                    else
                        -- niemand will irgendwohin: wer zu lange ohne Ziel drin steht, steigt hier aus
                        for _, g in pairs(k.gaeste) do
                            if not g.ziel and t - g.seit > Config.OhneZiel * 1000 then g.ziel = k.pos end
                        end
                    end
                end
            end
        end
    end
end)

---------------------------------------------------------------------------
-- Spieler: Bedienfeld an der Etage und in der Kabine
---------------------------------------------------------------------------

local function amHalt(src, a, i)
    local e = a.etagen[tonumber(i) or 0]
    if not e then return nil end
    if GetVehiclePedIsIn(GetPlayerPed(src), false) ~= 0 then return nil end
    if #(pos(src) - vec3(e.x, e.y, e.z)) > Config.Reichweite + 2.0 then return nil end
    return e
end

local function gast(src, aid)
    local a = suchen(aid)
    local k = a and K[a.id]
    if not k or fahrgast[src] ~= aid or not k.gaeste[src] then return nil end
    return a, k
end

---Bedienfeld öffnen: Zustand, Zugang je Etage, Inhaberrechte
lib.callback.register('ds_aufzug:server:bedienfeld', function(src, aid, i)
    local a = suchen(aid)
    if not a then return nil end
    local drin = fahrgast[src] == aid
    if not drin and not amHalt(src, a, i) then return nil end
    beobachter[a.id] = beobachter[a.id] or {}
    beobachter[a.id][src] = true
    local zg = {}
    for j, e in ipairs(a.etagen) do zg[j] = zugang(src, e) end
    local e = a.etagen[tonumber(i) or 0]
    return { zustand = zustand(a, kabine(a), src), zugang = zg, verwalten = e and darfVerwalten(src, e) or false }
end)

lib.callback.register('ds_aufzug:server:schliessen', function(src, aid)
    if beobachter[aid] then beobachter[aid][src] = nil end
    return true
end)

lib.callback.register('ds_aufzug:server:rufen', function(src, aid, i)
    local a = suchen(aid)
    if not a or fahrgast[src] or not amHalt(src, a, i) then return false end
    i = tonumber(i)
    local k = kabine(a)
    if k.zustand == 'steht' and k.pos == i then
        if k.tuer == 'zu' then oeffnen(a, k, i) else k.tuerBis = math.max(k.tuerBis, jetzt() + 3000) senden(a, k) end
    else
        k.rufe[i] = true
        senden(a, k)
    end
    return true
end)

lib.callback.register('ds_aufzug:server:einsteigen', function(src, aid, i)
    local a = suchen(aid)
    if not a or fahrgast[src] or not amHalt(src, a, i) then return false end
    i = tonumber(i)
    local k = kabine(a)
    if k.zustand ~= 'steht' or k.pos ~= i or k.tuer ~= 'offen' then return false, 'Die Kabine ist nicht hier – zuerst rufen.' end
    local n = 0
    for _ in pairs(k.gaeste) do n = n + 1 end
    if n >= Config.MaxPersonen then return false, 'Die Kabine ist voll.' end
    k.gaeste[src] = { ein = i, seit = jetzt() }
    fahrgast[src] = a.id
    if beobachter[a.id] then beobachter[a.id][src] = nil end
    k.tuerBis = math.max(k.tuerBis, jetzt() + 3000)
    senden(a, k)
    local zg = {}
    for j, e in ipairs(a.etagen) do zg[j] = zugang(src, e) end
    return true, { schacht = schacht(a), zugang = zg }
end)

---Etage in der Kabine wählen
lib.callback.register('ds_aufzug:server:waehlen', function(src, aid, i)
    local a, k = gast(src, aid)
    i = tonumber(i)
    if not a or not a.etagen[i or 0] then return false end
    -- zurück, wo man eingestiegen ist, geht immer
    if i ~= k.gaeste[src].ein and not zugang(src, a.etagen[i]) then return false, 'Für diese Etage brauchst du eine Berechtigung.' end
    k.gaeste[src].ziel = i
    if k.zustand == 'steht' and k.pos == i then
        if k.tuer == 'offen' then aussteigen(a, k, src, i) senden(a, k) else oeffnen(a, k, i) end
    else
        senden(a, k)
    end
    return true
end)

lib.callback.register('ds_aufzug:server:tuer', function(src, aid, auf)
    local a, k = gast(src, aid)
    if not a or k.zustand ~= 'steht' then return false end
    if auf then
        if k.tuer == 'offen' then k.tuerBis = math.max(k.tuerBis, jetzt() + 3000) senden(a, k) else oeffnen(a, k, k.pos) end
    elseif k.tuer == 'offen' then
        k.tuerBis = math.min(k.tuerBis, jetzt() + 600)
    end
    return true
end)

lib.callback.register('ds_aufzug:server:aussteigen', function(src, aid)
    local a, k = gast(src, aid)
    if not a then return false end
    if k.zustand ~= 'steht' or k.tuer ~= 'offen' then return false, 'Erst aussteigen, wenn die Türen offen sind.' end
    aussteigen(a, k, src, k.pos)
    senden(a, k)
    return true
end)

AddEventHandler('playerDropped', function()
    local src = source
    for _, b in pairs(beobachter) do b[src] = nil end
    local aid = fahrgast[src]
    if aid and K[aid] then K[aid].gaeste[src] = nil end
    fahrgast[src] = nil
end)

---------------------------------------------------------------------------
-- Speichern + Verwaltung (Team und Inhaber)
---------------------------------------------------------------------------

local function speichern()
    SaveResourceFile(RES, 'data/aufzuege.json', json.encode(AUFZUEGE, { indent = true }), -1)
    GlobalState.ds_aufzuege = oeffentlich()
end

local function hier(src)
    local ped = GetPlayerPed(src)
    local c = GetEntityCoords(ped)
    return { x = rund(c.x), y = rund(c.y), z = rund(c.z), w = rund(GetEntityHeading(ped)) }
end

---Karten ausstellen (Item mit Code und Beschriftung)
local function kartenGeben(src, a, e, anzahl)
    anzahl = math.max(1, math.min(Config.KartenProEtage, math.floor(tonumber(anzahl) or 1)))
    if not e.karte then return false, 'Diese Etage braucht keine Karte – zuerst „Schlüsselkarte nötig“ einschalten.' end
    local meta = { code = e.karte, label = ('Karte %s'):format(e.name), description = ('%s · %s'):format(a.name, e.name) }
    if not exports.ox_inventory:CanCarryItem(src, Config.KartenItem, anzahl, meta) then return false, 'Nicht genug Platz im Inventar.' end
    exports.ox_inventory:AddItem(src, Config.KartenItem, anzahl, meta)
    return true, ('%d Karte(n) für %s ausgestellt.'):format(anzahl, e.name)
end

-- Gemeinsame Aktionen an einer Etage (Team immer, Inhaber nur an eigenen Etagen)
local etagenAktion = {}

function etagenAktion.karte(src, a, e, d)
    e.karte = d.an and (e.karte or code()) or nil
    return true, e.karte and 'Etage braucht jetzt eine Schlüsselkarte.' or 'Keine Karte mehr nötig.'
end

function etagenAktion.karteAusstellen(src, a, e, d) return kartenGeben(src, a, e, d.anzahl) end

function etagenAktion.kartenSperren(src, a, e)
    if not e.karte then return false, 'Keine Karten in Gebrauch.' end
    e.karte = code()
    return true, 'Alle bisherigen Karten sind gesperrt. Neue Karten ausstellen.'
end

function etagenAktion.oeffentlich(src, a, e, d)
    if not e.besitz then return false, 'Die Etage gehört niemandem.' end
    e.oeffentlich = d.an == true or nil
    return true, e.oeffentlich and 'Etage für alle geöffnet.' or 'Etage nur noch mit Zugang.'
end

function etagenAktion.personHinzu(src, a, e, d)
    local ziel = tonumber(d.spieler)
    if not ziel or not GetPlayerName(ziel) or #(pos(ziel) - pos(src)) > 6.0 then return false, 'Person nicht in der Nähe.' end
    local cid = cidVon(ziel)
    if not cid then return false end
    e.personen = e.personen or {}
    e.personen[cid] = nameVon(ziel)
    notify(ziel, ('Du hast jetzt Zugang zu „%s“ (%s).'):format(e.name, a.name), 'success')
    return true, ('%s hat jetzt Zugang.'):format(e.personen[cid])
end

function etagenAktion.personEntfernen(src, a, e, d)
    if not e.personen or not e.personen[d.cid or ''] then return false end
    local n = e.personen[d.cid]
    e.personen[d.cid] = nil
    if not next(e.personen) then e.personen = nil end
    return true, ('%s hat keinen Zugang mehr.'):format(n)
end

---Etagen-Details für Verwaltungsmenüs (mit Personen, ohne Kartencode)
local function etagenInfo(e)
    local personen = {}
    for cid, n in pairs(e.personen or {}) do personen[#personen + 1] = { cid = cid, name = n } end
    table.sort(personen, function(x, y) return x.name < y.name end)
    return { name = e.name, kurz = e.kurz, jobs = e.jobs, dienst = e.dienst, karte = e.karte ~= nil, besitz = e.besitz,
        oeffentlich = e.oeffentlich == true, personen = personen, gesperrt = beschraenkt(e) }
end

---Personen in der Nähe (für „Person freigeben“)
local function inDerNaehe(src)
    local l, c = {}, pos(src)
    for _, id in ipairs(GetPlayers()) do
        local s = tonumber(id)
        if s ~= src and #(pos(s) - c) <= 6.0 then l[#l + 1] = { id = s, name = nameVon(s) } end
    end
    return l
end

-- Inhaber (Firma/Immobilie) am Bedienfeld
lib.callback.register('ds_aufzug:server:inhaber', function(src, aid, i, aktion, d)
    local a = suchen(aid)
    local e = a and a.etagen[tonumber(i) or 0]
    if not e or not darfVerwalten(src, e) then return false, 'Keine Berechtigung.' end
    if aktion == 'info' then return true, etagenInfo(e), inDerNaehe(src) end
    if not etagenAktion[aktion] then return false end
    local ok, msg = etagenAktion[aktion](src, a, e, type(d) == 'table' and d or {})
    if ok then
        speichern()
        log(('%s (Inhaber) %s: %s – %s'):format(nameVon(src), a.name, e.name, msg), src)
    end
    return ok, msg
end)

local function darf(src) return IsPlayerAceAllowed(src, 'command.aufzug') end

lib.addCommand('aufzug', { help = 'Aufzüge anlegen und bearbeiten (Etagen an deiner Position)', restricted = Config.Recht }, function(src)
    TriggerClientEvent('ds_aufzug:client:admin', src)
end)

local aktionen = {}

function aktionen.neu(src, d)
    local name, etage = text(d.name), text(d.etage) or 'Erdgeschoss'
    if not name then return false, 'Name fehlt.' end
    local e = hier(src)
    e.name, e.kurz = etage, kurzVon(etage, 1)
    local a = { id = neueId(), name = name, etagen = { e } }
    AUFZUEGE[#AUFZUEGE + 1] = a
    return true, ('Aufzug „%s“ angelegt – jetzt in die nächste Etage gehen und sie hinzufügen.'):format(name), a.id
end

function aktionen.etage(src, d, a)
    if #a.etagen >= Config.MaxEtagen then return false, 'Zu viele Etagen.' end
    local e = hier(src)
    e.name = text(d.etage) or ('Etage %d'):format(#a.etagen + 1)
    local p = math.min(math.max(1, tonumber(d.position) or #a.etagen + 1), #a.etagen + 1)
    e.kurz = text(d.kurz, 3) or kurzVon(e.name, p)
    raeumen(a)
    table.insert(a.etagen, p, e)
    return true, ('Etage „%s“ hinzugefügt.'):format(e.name)
end

function aktionen.verschieben(src, d, a)
    local e = a.etagen[tonumber(d.i) or 0]
    if not e then return false end
    local p = hier(src)
    e.x, e.y, e.z, e.w = p.x, p.y, p.z, p.w
    return true, 'Haltepunkt verschoben.'
end

function aktionen.umbenennen(_, d, a)
    if d.i then
        local e = a.etagen[tonumber(d.i) or 0]
        if not e or not text(d.name) then return false end
        e.name = text(d.name)
        e.kurz = text(d.kurz, 3) or kurzVon(e.name, tonumber(d.i))
    else
        if not text(d.name) then return false end
        a.name = text(d.name)
    end
    return true, 'Umbenannt.'
end

function aktionen.zugang(_, d, a)
    local e = a.etagen[tonumber(d.i) or 0]
    if not e then return false end
    local jobs = {}
    for teil in tostring(d.jobs or ''):gmatch('[^,%s]+') do
        local job, rang = teil:match('^([%w_]+):?(%d*)$')
        if job then jobs[job:lower()] = tonumber(rang) or 0 end
    end
    e.jobs = next(jobs) and jobs or nil
    e.dienst = e.jobs and d.dienst == true or nil
    return true, e.jobs and 'Zugang nach Job eingestellt.' or 'Keine Job-Beschränkung.'
end

---Etage einer Firma oder Immobilie zuordnen (Inhaber verwalten dann selbst)
function aktionen.besitz(_, d, a)
    local e = a.etagen[tonumber(d.i) or 0]
    if not e then return false end
    local id = tonumber(d.id)
    if d.art ~= 'firma' and d.art ~= 'immo' or not id then
        e.besitz, e.oeffentlich = nil, nil
        return true, 'Etage gehört niemandem mehr.'
    end
    local name
    if d.art == 'firma' and GetResourceState('ds_firmen') == 'started' then
        local ok, p = pcall(function() return exports.ds_firmen:FirmaProfil(id) end)
        name = ok and type(p) == 'table' and p.name or nil
    elseif d.art == 'immo' and GetResourceState('ds_immobilien') == 'started' then
        local ok, o = pcall(function() return exports.ds_immobilien:Objekt(id) end)
        name = ok and type(o) == 'table' and o.name or nil
    end
    if not name then return false, d.art == 'firma' and 'Firma nicht gefunden.' or 'Immobilie nicht gefunden.' end
    e.besitz = { art = d.art, id = id, name = name }
    return true, ('Etage gehört jetzt „%s“.'):format(name)
end

function aktionen.sortieren(_, d, a)
    local i, r = tonumber(d.i) or 0, tonumber(d.richtung) or 0
    local j = i + r
    if not a.etagen[i] or not a.etagen[j] then return false end
    raeumen(a)
    a.etagen[i], a.etagen[j] = a.etagen[j], a.etagen[i]
    return true, 'Reihenfolge geändert.'
end

function aktionen.etageLoeschen(_, d, a)
    if not a.etagen[tonumber(d.i) or 0] then return false end
    raeumen(a)
    table.remove(a.etagen, tonumber(d.i))
    return true, 'Etage gelöscht.'
end

for name, f in pairs(etagenAktion) do
    aktionen[name] = function(src, d, a)
        local e = a.etagen[tonumber(d.i) or 0]
        if not e then return false end
        return f(src, a, e, d)
    end
end

lib.callback.register('ds_aufzug:server:admin', function(src, aktion, aid, d)
    if not darf(src) or not aktionen[aktion] then return false, 'Keine Berechtigung.' end
    d = type(d) == 'table' and d or {}
    local a
    if aktion ~= 'neu' then
        a = suchen(aid)
        if not a then return false, 'Aufzug nicht gefunden.' end
    end
    local ok, msg, extra = aktionen[aktion](src, d, a)
    if ok then
        speichern()
        log(('%s: %s (%s)'):format(GetPlayerName(src), msg, a and a.name or d.name or '?'), src)
    end
    return ok, msg, extra
end)

lib.callback.register('ds_aufzug:server:adminEtage', function(src, aid, i)
    if not darf(src) then return nil end
    local a = suchen(aid)
    local e = a and a.etagen[tonumber(i) or 0]
    return e and etagenInfo(e), inDerNaehe(src)
end)

lib.callback.register('ds_aufzug:server:aufzugLoeschen', function(src, aid)
    local a, i = suchen(aid)
    if not darf(src) or not a then return false end
    raeumen(a)
    table.remove(AUFZUEGE, i)
    speichern()
    log(('%s löscht den Aufzug „%s“'):format(GetPlayerName(src), a.name), src)
    return true
end)
