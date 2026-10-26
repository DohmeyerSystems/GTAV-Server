-- Zellen (Server): Zellen in data/zellen.json (GlobalState.ds_zellen), Häftlinge in ds_zellen_haft.
-- Zelle = { id, name, x, y, z, w, radius, plaetze, aus = {x,y,z,w}|nil, tuer = ox_doorlock-ID|nil }
-- Häftling (online): HAFT[src] = { id, cid, zelle, ende (os.time), gesamt, grund }; Spieler-State ds_zelle = { zelle, ende }
-- Die Zeit läuft nur, solange der Häftling online ist (Restzeit wird beim Ausloggen gespeichert).

local RES = GetCurrentResourceName()
local ZELLEN
local HAFT = {}

do
    local ok, d = pcall(json.decode, LoadResourceFile(RES, 'data/zellen.json') or '')
    ZELLEN = ok and type(d) == 'table' and d or {}
    GlobalState.ds_zellen = ZELLEN
end

CreateThread(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_zellen_haft` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `citizenid` varchar(50) NOT NULL,
            `zelle` int(11) NOT NULL,
            `rest` int(11) NOT NULL,
            `gesamt` int(11) NOT NULL,
            `grund` varchar(200) NOT NULL DEFAULT '',
            `beamter` varchar(100) NOT NULL DEFAULT '',
            `effekten` longtext DEFAULT NULL,
            `fach` int(11) DEFAULT NULL,
            `seit` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`),
            UNIQUE KEY `citizenid` (`citizenid`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]])
end)

local function log(msg, opts)
    if GetResourceState('ds_logs') == 'started' then exports.ds_logs:Log('team', '[Zelle] ' .. msg, opts) else print('[ds_zellen] ' .. msg) end
end

local function notify(src, msg, kind)
    lib.notify(src, { title = 'Zelle', description = msg, type = kind or 'inform', duration = 8000 })
end

local function speichern()
    SaveResourceFile(RES, 'data/zellen.json', json.encode(ZELLEN, { indent = true }), -1)
    GlobalState.ds_zellen = ZELLEN
end

local function getPlayer(src) return exports.qbx_core:GetPlayer(src) end
local function istCop(src) return GetResourceState('ds_police') == 'started' and exports.ds_police:IsCop(src) end
local function darf(src) return IsPlayerAceAllowed(src, 'command.zellen') end
local function charName(src)
    local c = getPlayer(src).PlayerData.charinfo
    return ('%s %s'):format(c.firstname, c.lastname)
end
local function pos(src) return GetEntityCoords(GetPlayerPed(src)) end
local function rund(v) return math.floor(v * 100 + 0.5) / 100 end
local function text(v, max)
    if type(v) ~= 'string' then return nil end
    v = v:gsub('[%c]', ''):gsub('^%s+', ''):gsub('%s+$', '')
    return v ~= '' and v:sub(1, max or 40) or nil
end

local function zelleVon(id)
    for i, z in ipairs(ZELLEN) do if z.id == id then return z, i end end
end

local function belegung(id)
    local n = 0
    for _, h in pairs(HAFT) do if h.zelle == id then n = n + 1 end end
    return n
end

---------------------------------------------------------------------------
-- Effekten: abnehmen und zurückgeben
---------------------------------------------------------------------------

local function illegal(name)
    if Config.Illegal.items[name] then return true end
    for _, m in ipairs(Config.Illegal.muster) do if name:find(m) then return true end end
    return false
end

---@return table effekten, number beschlagnahmt
local function abnehmen(src, fach)
    local ox = exports.ox_inventory
    local effekten, weg = {}, 0
    local liste = {}
    for _, it in pairs(ox:GetInventoryItems(src) or {}) do liste[#liste + 1] = it end -- Kopie: beim Entfernen ändert sich das Inventar
    for _, it in ipairs(liste) do
        if it and it.name and not Config.Behalten[it.name] then
            if illegal(it.name) then
                if ox:AddItem(('evidence-%d'):format(fach), it.name, it.count, it.metadata) then
                    ox:RemoveItem(src, it.name, it.count, it.metadata, it.slot)
                    weg = weg + it.count
                end
            elseif ox:RemoveItem(src, it.name, it.count, it.metadata, it.slot) then
                effekten[#effekten + 1] = { name = it.name, count = it.count, metadata = it.metadata }
            end
        end
    end
    return effekten, weg
end

local function zurueckgeben(src, effekten)
    local ox = exports.ox_inventory
    local rest = {}
    for _, it in ipairs(effekten or {}) do
        if not ox:AddItem(src, it.name, it.count, it.metadata) then rest[#rest + 1] = { it.name, it.count, it.metadata } end
    end
    if #rest > 0 then
        local c = pos(src)
        ox:CustomDrop('Effekten', rest, c)
        notify(src, 'Nicht alles passte in deine Taschen – der Rest liegt neben dir.', 'warning')
    end
end

---------------------------------------------------------------------------
-- Einsperren / Entlassen
---------------------------------------------------------------------------

local function stateSetzen(src, h)
    Player(src).state:set('ds_zelle', h and { zelle = h.zelle, ende = h.ende } or false, true)
end

local function tuer(z, zu)
    if z and z.tuer and GetResourceState('ox_doorlock') == 'started' then
        pcall(function() exports.ox_doorlock:setDoorState(z.tuer, zu and 1 or 0) end)
    end
end

---Häftling (online) entlassen: Effekten zurück, an den Ausgang, Datensatz löschen
local function entlassen(src, wie, von)
    local h = HAFT[src]
    if not h then return false end
    HAFT[src] = nil
    local row = MySQL.single.await('SELECT effekten FROM ds_zellen_haft WHERE id = ?', { h.id })
    MySQL.update.await('DELETE FROM ds_zellen_haft WHERE id = ?', { h.id })
    stateSetzen(src, nil)
    local z = zelleVon(h.zelle)
    TriggerClientEvent('ds_zellen:client:raus', src, z and z.aus or nil)
    if z and not z.aus then tuer(z, false) end
    local ok, eff = pcall(json.decode, row and row.effekten or '[]')
    zurueckgeben(src, ok and eff or {})
    notify(src, wie == 'zeit' and 'Deine Zeit ist um – du bist frei. Deine Sachen hast du zurück.' or 'Du wurdest aus der Zelle entlassen. Deine Sachen hast du zurück.', 'success')
    log(('%s entlassen (%s)%s'):format(charName(src), wie == 'zeit' and 'Zeit abgesessen' or 'vorzeitig', von and (' von ' .. charName(von)) or ''), { source = von or src, target = src })
    return true
end

---Häftling in seine Zelle setzen (Einweisung oder nach dem Einloggen)
local function reinsetzen(src, h)
    HAFT[src] = h
    stateSetzen(src, h)
    local z = zelleVon(h.zelle)
    if z then
        TriggerClientEvent('ds_zellen:client:rein', src, { x = z.x, y = z.y, z = z.z, w = z.w })
        tuer(z, true)
    end
end

---Im MDT verhängte, noch offene Zellenstrafe (Misdemeanor) der Person
local function offeneStrafe(target)
    local p = getPlayer(target)
    if not p or GetResourceState('ds_mdt') ~= 'started' then return nil end
    local ok, r = pcall(function() return exports.ds_mdt:OffeneZellenstrafe(p.PlayerData.citizenid) end)
    return ok and r or nil
end

lib.callback.register('ds_zellen:server:offen', function(src, target)
    target = tonumber(target)
    if not istCop(src) or not target or #(pos(src) - pos(target)) > 5.0 then return nil end
    return offeneStrafe(target)
end)

lib.callback.register('ds_zellen:server:einsperren', function(src, target, zelleId, minuten, grund, wegnehmen)
    if not istCop(src) then return false, 'Nur Polizei im Dienst.' end
    target, zelleId, minuten = tonumber(target), tonumber(zelleId), math.floor(tonumber(minuten) or 0)
    grund = text(grund, 200)
    if not target or target == src or not getPlayer(target) then return false, 'Person nicht gefunden.' end
    -- Offene Zellenstrafe aus dem MDT: Minuten und Grund kommen aus dem Strafregister, kein zweiter Eintrag
    local strafe = offeneStrafe(target)
    if strafe then minuten, grund = math.min(strafe.haft, Config.MaxMinuten), strafe.grund end
    if #(pos(src) - pos(target)) > 5.0 then return false, 'Die Person ist zu weit weg.' end
    if Player(target).state.ds_cuffed ~= true then return false, 'Die Person muss gefesselt sein.' end
    if GetVehiclePedIsIn(GetPlayerPed(target), false) ~= 0 then return false, 'Erst aus dem Fahrzeug holen.' end
    if HAFT[target] then return false, 'Die Person sitzt bereits.' end
    if minuten < 1 or minuten > Config.MaxMinuten then return false, ('Zeit 1–%d Minuten (länger: Inhaftieren).'):format(Config.MaxMinuten) end
    if not grund or #grund < 3 then return false, 'Grund angeben.' end
    local z = zelleVon(zelleId)
    if not z then return false, 'Zelle nicht gefunden.' end
    if #(pos(src) - vec3(z.x, z.y, z.z)) > Config.Einweisung then return false, 'Du bist zu weit von der Zelle entfernt.' end
    if belegung(z.id) >= (z.plaetze or 1) then return false, 'Die Zelle ist voll.' end

    local cid = getPlayer(target).PlayerData.citizenid
    local id = MySQL.insert.await('INSERT INTO ds_zellen_haft (citizenid, zelle, rest, gesamt, grund, beamter) VALUES (?, ?, ?, ?, ?, ?)',
        { cid, z.id, minuten * 60, minuten * 60, grund, charName(src) })
    if not id then return false, 'Datenbankfehler.' end

    Player(target).state:set('ds_cuffed', false, true)
    Player(target).state:set('ds_escortedBy', false, true)

    local fach, weg, anzahl = Config.FachBasis + id, 0, 0
    if wegnehmen then
        local effekten
        effekten, weg = abnehmen(target, fach)
        anzahl = #effekten
        MySQL.update.await('UPDATE ds_zellen_haft SET effekten = ?, fach = ? WHERE id = ?', { json.encode(effekten), weg > 0 and fach or nil, id })
    end

    reinsetzen(target, { id = id, cid = cid, zelle = z.id, ende = os.time() + minuten * 60, gesamt = minuten * 60, grund = grund })
    notify(target, ('%d Minuten in der Zelle. Grund: %s'):format(minuten, grund), 'error')

    if strafe then
        exports.ds_mdt:ZellenstrafeVerbuesst(strafe.id, cid)
    elseif GetResourceState('ds_mdt') == 'started' then
        exports.ds_mdt:AddRecord({
            citizenid = cid, charges = { { label = grund, fine = 0, jail = minuten } }, fine = 0, jail = minuten, officerSrc = src,
            note = ('Zelle im Revier (%s)%s'):format(z.name, weg > 0 and (', Beschlagnahmtes in Asservatenfach %d'):format(fach) or ''),
        })
    end
    if GetResourceState('ds_karriere') == 'started' then exports.ds_karriere:Aufgabe(src, 'festnahme') end
    log(('%s sperrt %s für %d Min. in „%s“: %s'):format(charName(src), charName(target), minuten, z.name, grund), { source = src, target = target })
    return true, { fach = weg > 0 and fach or nil, beschlagnahmt = weg, effekten = anzahl }
end)

lib.callback.register('ds_zellen:server:entlassen', function(src, target)
    target = tonumber(target)
    if not target or not HAFT[target] then return false end
    if not darf(src) and not (istCop(src) and #(pos(src) - pos(target)) < 8.0) then return false end
    return entlassen(target, 'vorzeitig', src)
end)

---------------------------------------------------------------------------
-- Zeit, Ausbruch, Login/Logout
---------------------------------------------------------------------------

local function restSpeichern(src)
    local h = HAFT[src]
    if h then MySQL.update('UPDATE ds_zellen_haft SET rest = ? WHERE id = ?', { math.max(0, h.ende - os.time()), h.id }) end
end

CreateThread(function()
    local n = 0
    while true do
        Wait(5000)
        n = n + 1
        local jetzt = os.time()
        for src, h in pairs(HAFT) do
            if not getPlayer(src) then
                HAFT[src] = nil
            elseif h.ende <= jetzt then
                entlassen(src, 'zeit')
            else
                local z = zelleVon(h.zelle)
                if z and #(pos(src) - vec3(z.x, z.y, z.z)) > (z.radius or Config.Radius) + 3.0 then
                    TriggerClientEvent('ds_zellen:client:rein', src, { x = z.x, y = z.y, z = z.z, w = z.w })
                    if not h.gemeldet or jetzt - h.gemeldet > 60 then
                        h.gemeldet = jetzt
                        log(('Ausbruchversuch: %s war außerhalb von „%s“ und wurde zurückgesetzt'):format(charName(src), z.name), { target = src })
                    end
                end
                if n % 6 == 0 then restSpeichern(src) end -- alle 30 s sichern (Absturz)
            end
        end
    end
end)

local function einloggen(p)
    local src = p and p.PlayerData and p.PlayerData.source
    if not src then return end
    local row = MySQL.single.await('SELECT id, zelle, rest, gesamt, grund FROM ds_zellen_haft WHERE citizenid = ?', { p.PlayerData.citizenid })
    if not row then return end
    SetTimeout(4000, function()
        if not getPlayer(src) then return end
        local h = { id = row.id, cid = p.PlayerData.citizenid, zelle = row.zelle, ende = os.time() + row.rest, gesamt = row.gesamt, grund = row.grund }
        if row.rest <= 0 or not zelleVon(row.zelle) then
            HAFT[src] = h
            return entlassen(src, 'zeit')
        end
        reinsetzen(src, h)
        notify(src, ('Du sitzt noch %d Minuten in der Zelle.'):format(math.ceil(row.rest / 60)), 'error')
    end)
end
AddEventHandler('QBCore:Server:PlayerLoaded', einloggen)

local function abmelden(src)
    restSpeichern(src)
    HAFT[src] = nil
end
AddEventHandler('QBCore:Server:OnPlayerUnload', function(src) abmelden(src) end)
AddEventHandler('playerDropped', function() abmelden(source) end)
AddEventHandler('onResourceStop', function(res)
    if res ~= RES then return end
    for src, h in pairs(HAFT) do
        MySQL.update('UPDATE ds_zellen_haft SET rest = ? WHERE id = ?', { math.max(0, h.ende - os.time()), h.id })
        stateSetzen(src, nil)
    end
end)

-- Nach einem Neustart der Resource: eingeloggte Häftlinge wieder übernehmen
CreateThread(function()
    Wait(2000)
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id) --[[@as number]]
        local p = getPlayer(src)
        if p then einloggen(p) end
    end
end)

exports('ImZelle', function(src) return HAFT[src] ~= nil end)

---------------------------------------------------------------------------
-- Team: /zellen
---------------------------------------------------------------------------

lib.addCommand('zellen', { help = 'Zellen im Revier anlegen und bearbeiten, Belegung ansehen', restricted = Config.Recht }, function(src)
    TriggerClientEvent('ds_zellen:client:admin', src)
end)

local function hier(src)
    local ped = GetPlayerPed(src)
    local c = GetEntityCoords(ped)
    return { x = rund(c.x), y = rund(c.y), z = rund(c.z), w = rund(GetEntityHeading(ped)) }
end

local aktionen = {}

function aktionen.neu(src, d)
    local name = text(d.name)
    if not name then return false, 'Name fehlt.' end
    local id = 0
    for _, z in ipairs(ZELLEN) do id = math.max(id, z.id) end
    local z = hier(src)
    z.id, z.name = id + 1, name
    z.radius = math.min(math.max(tonumber(d.radius) or Config.Radius, 1.0), 8.0)
    z.plaetze = math.min(math.max(math.floor(tonumber(d.plaetze) or 1), 1), 8)
    ZELLEN[#ZELLEN + 1] = z
    return true, ('Zelle „%s“ angelegt. Jetzt vor der Zellentür „Ausgang hier“ setzen.'):format(name), z.id
end

function aktionen.platz(src, _, z)
    local p = hier(src)
    z.x, z.y, z.z, z.w = p.x, p.y, p.z, p.w
    return true, 'Platz in der Zelle verschoben.'
end

function aktionen.ausgang(src, _, z)
    z.aus = hier(src)
    return true, 'Ausgang gesetzt (hier stehen Entlassene).'
end

function aktionen.ausgangWeg(_, _, z)
    z.aus = nil
    return true, 'Ausgang entfernt – bei Entlassung wird nur die Tür geöffnet.'
end

function aktionen.groesse(_, d, z)
    z.radius = math.min(math.max(tonumber(d.radius) or z.radius or Config.Radius, 1.0), 8.0)
    z.plaetze = math.min(math.max(math.floor(tonumber(d.plaetze) or z.plaetze or 1), 1), 8)
    return true, 'Gespeichert.'
end

function aktionen.umbenennen(_, d, z)
    local name = text(d.name)
    if not name then return false end
    z.name = name
    return true, 'Umbenannt.'
end

function aktionen.tuer(src, _, z)
    if GetResourceState('ox_doorlock') ~= 'started' then return false, 'ox_doorlock läuft nicht.' end
    local c, beste, dist = pos(src), nil, 4.0
    for _, door in pairs(exports.ox_doorlock:getAllDoors() or {}) do
        local dc = door.coords
        if dc then
            local d = #(c - vec3(dc.x, dc.y, dc.z))
            if d < dist then beste, dist = door, d end
        end
    end
    if not beste then return false, 'Keine Tür (ox_doorlock) im Umkreis von 4 m. Erst mit /doorlock anlegen.' end
    z.tuer = beste.id
    return true, ('Tür „%s“ verknüpft.'):format(beste.name or beste.id)
end

function aktionen.tuerWeg(_, _, z)
    z.tuer = nil
    return true, 'Tür gelöst.'
end

function aktionen.loeschen(_, _, z, i)
    if belegung(z.id) > 0 then return false, 'In der Zelle sitzt noch jemand.' end
    local n = MySQL.scalar.await('SELECT COUNT(*) FROM ds_zellen_haft WHERE zelle = ?', { z.id }) or 0
    if n > 0 then return false, 'Der Zelle ist noch ein ausgeloggter Häftling zugeordnet (Belegung → freilassen).' end
    table.remove(ZELLEN, i)
    return true, ('Zelle „%s“ gelöscht.'):format(z.name)
end

lib.callback.register('ds_zellen:server:admin', function(src, aktion, zelleId, d)
    if not darf(src) or not aktionen[aktion] then return false, 'Keine Berechtigung.' end
    d = type(d) == 'table' and d or {}
    local z, i
    if aktion ~= 'neu' then
        z, i = zelleVon(tonumber(zelleId))
        if not z then return false, 'Zelle nicht gefunden.' end
    end
    local ok, msg, extra = aktionen[aktion](src, d, z, i)
    if ok then
        speichern()
        log(('%s: %s (%s)'):format(GetPlayerName(src), msg, z and z.name or d.name or '?'), { source = src })
    end
    return ok, msg, extra
end)

lib.callback.register('ds_zellen:server:belegung', function(src)
    if not darf(src) then return {} end
    local online = {}
    for s, h in pairs(HAFT) do online[h.id] = s end
    local liste = {}
    for _, r in ipairs(MySQL.query.await([[
        SELECT h.id, h.zelle, h.rest, h.grund, h.beamter, h.fach, p.charinfo
        FROM ds_zellen_haft h LEFT JOIN players p ON p.citizenid = h.citizenid ORDER BY h.id
    ]]) or {}) do
        local ok, ci = pcall(json.decode, r.charinfo or '')
        local s = online[r.id]
        local z = zelleVon(r.zelle)
        liste[#liste + 1] = {
            id = r.id, src = s, zelle = z and z.name or ('#' .. r.zelle), grund = r.grund, beamter = r.beamter, fach = r.fach,
            name = ok and ci and ('%s %s'):format(ci.firstname, ci.lastname) or '?',
            rest = s and math.max(0, HAFT[s].ende - os.time()) or r.rest,
        }
    end
    return liste
end)

---Ausgeloggten Häftling freilassen: Restzeit 0 → beim nächsten Einloggen entlassen (Sachen zurück)
lib.callback.register('ds_zellen:server:freilassenOffline', function(src, id)
    if not darf(src) then return false end
    MySQL.update.await('UPDATE ds_zellen_haft SET rest = 0 WHERE id = ?', { tonumber(id) })
    log(('%s lässt Einweisung #%s frei (wird beim nächsten Einloggen entlassen)'):format(GetPlayerName(src), id), { source = src })
    return true
end)
