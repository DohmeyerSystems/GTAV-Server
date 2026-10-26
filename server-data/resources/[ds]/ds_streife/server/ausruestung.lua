-- Streife (Server): Einsatzausrüstung im Kofferraum (Vorrat je Dienstfahrzeug im Entity-State ds_ausruestung),
-- tragen/aufstellen/einsammeln von Kegeln, Absperrungen, Fackeln, Nagelbändern, Auffüllen an der Wache, Waffenhalterung.

local inv = exports.ox_inventory
local A, H = Config.Ausruestung, Config.Halterung

local function started(res) return GetResourceState(res) == 'started' end
local function isCop(src) return started('ds_police') and exports.ds_police:IsCop(src) end
local function spieler(src) return exports.qbx_core:GetPlayer(src) end
local function rang(src) local p = spieler(src) return p and p.PlayerData.job.grade and p.PlayerData.job.grade.level or 0 end
local function name(src) local p = spieler(src) return p and ('%s %s'):format(p.PlayerData.charinfo.firstname, p.PlayerData.charinfo.lastname) or GetPlayerName(src) end
local function log(msg, opts) if started('ds_logs') then exports.ds_logs:Log('team', '[Streife] ' .. msg, opts) end end
local function kennzeichen(veh) return (GetVehicleNumberPlateText(veh) or ''):gsub('^%s+', ''):gsub('%s+$', '') end

local function vollerVorrat()
    local v = { objekte = {}, items = {}, halterung = {} }
    for k, o in pairs(A.objekte) do v.objekte[k] = o.anzahl end
    for _, i in ipairs(A.items) do v.items[i.item] = i.anzahl end
    for _, w in ipairs(H.waffen) do v.halterung[w.waffe] = false end -- false = in der Halterung, sonst Bürger-ID
    return v
end

---Dienstfahrzeug zur Netz-ID (nur Fahrzeuge aus dem Fuhrpark)
local function fahrzeug(netId)
    netId = tonumber(netId)
    if not netId or not NetworkDoesEntityExistWithNetworkId(netId) then return nil end
    local veh = NetworkGetEntityFromNetworkId(netId)
    if veh == 0 or not DoesEntityExist(veh) or not Entity(veh).state.ds_dutyVehicle then return nil end
    return veh
end

local function vorrat(veh)
    local v = Entity(veh).state.ds_ausruestung
    if type(v) ~= 'table' then v = vollerVorrat() Entity(veh).state:set('ds_ausruestung', v, true) end
    return v
end
local function speichern(veh, v) Entity(veh).state:set('ds_ausruestung', v, true) end
local function nah(src, pos, max) return #(GetEntityCoords(GetPlayerPed(src)) - pos) <= max end

---------------------------------------------------------------------------
-- Aufgestellte Objekte (für Clients: GlobalState.ds_streife_objekte)
---------------------------------------------------------------------------

local OBJ = {}      -- [netId] = { key, von, fahrzeug (netId), zeit, ent }
local traegt = {}   -- [src] = { key, fahrzeug (netId) }

local function veroeffentlichen()
    local l = {}
    for id, o in pairs(OBJ) do l[tostring(id)] = { k = o.key, x = o.x, y = o.y, z = o.z } end
    GlobalState.ds_streife_objekte = l
end

local function entfernen(id)
    local o = OBJ[id]
    if not o then return end
    OBJ[id] = nil
    if DoesEntityExist(o.ent) then DeleteEntity(o.ent) end
    veroeffentlichen()
end

-- liegengebliebene Objekte und abgebrannte Fackeln aufräumen
CreateThread(function()
    while true do
        Wait(30000)
        local jetzt, weg = os.time(), {}
        for id, o in pairs(OBJ) do
            local def = A.objekte[o.key]
            if not DoesEntityExist(o.ent) or jetzt - o.zeit > A.lebensdauer * 60 or (def.brennt and jetzt - o.zeit > def.brennt * 60) then weg[#weg + 1] = id end
        end
        for _, id in ipairs(weg) do entfernen(id) end
    end
end)

---------------------------------------------------------------------------
-- Kofferraum
---------------------------------------------------------------------------

lib.callback.register('ds_streife:server:ausruestung', function(src, netId)
    local veh = fahrzeug(netId)
    if not isCop(src) or not veh or not nah(src, GetEntityCoords(veh), 6.0) then return nil end
    return { vorrat = vorrat(veh), traegt = traegt[src] and traegt[src].key or nil }
end)

lib.callback.register('ds_streife:server:nehmen', function(src, netId, key)
    local veh, def = fahrzeug(netId), A.objekte[key]
    if not isCop(src) or not veh or not def or not nah(src, GetEntityCoords(veh), 6.0) then return false, 'Nicht möglich.' end
    if traegt[src] then return false, 'Du hast schon etwas in der Hand.' end
    local v = vorrat(veh)
    if (v.objekte[key] or 0) < 1 then return false, ('Kein %s mehr im Fahrzeug – an der Wache auffüllen.'):format(def.label) end
    v.objekte[key] = v.objekte[key] - 1
    speichern(veh, v)
    traegt[src] = { key = key, fahrzeug = tonumber(netId) }
    return true
end)

lib.callback.register('ds_streife:server:zuruecklegen', function(src, netId)
    local t, veh = traegt[src], fahrzeug(netId)
    if not t then return false end
    if not veh or not nah(src, GetEntityCoords(veh), 6.0) then return false, 'Zurücklegen geht nur am Heck eines Dienstfahrzeugs.' end
    local v = vorrat(veh)
    local def = A.objekte[t.key]
    if (v.objekte[t.key] or 0) >= def.anzahl then return false, ('Im Fahrzeug ist kein Platz mehr für %s.'):format(def.label) end
    v.objekte[t.key] = (v.objekte[t.key] or 0) + 1
    speichern(veh, v)
    traegt[src] = nil
    return true
end)

lib.callback.register('ds_streife:server:item', function(src, netId, item)
    local veh = fahrzeug(netId)
    if not isCop(src) or not veh or not nah(src, GetEntityCoords(veh), 6.0) then return false, 'Nicht möglich.' end
    local def
    for _, i in ipairs(A.items) do if i.item == item then def = i end end
    if not def then return false end
    local v = vorrat(veh)
    local n = math.min(def.je or 1, v.items[item] or 0)
    if n < 1 then return false, ('Kein %s mehr im Fahrzeug.'):format(def.label) end
    if not inv:CanCarryItem(src, item, n) then return false, 'Das kannst du nicht mehr tragen.' end
    if not inv:AddItem(src, item, n) then return false end
    v.items[item] = v.items[item] - n
    speichern(veh, v)
    return true, ('%dx %s genommen.'):format(n, def.label)
end)

lib.callback.register('ds_streife:server:auffuellen', function(src, netId)
    local veh = fahrzeug(netId)
    if not isCop(src) or not veh or not nah(src, GetEntityCoords(veh), 6.0) then return false, 'Nicht möglich.' end
    if not exports.ds_police:NaheWache(GetEntityCoords(veh), A.wacheRadius) then return false, 'Auffüllen geht nur an der Wache (Fuhrpark).' end
    local v, voll = vorrat(veh), vollerVorrat()
    v.objekte, v.items = voll.objekte, voll.items
    speichern(veh, v)
    log(('%s füllt die Ausrüstung von %s auf'):format(name(src), kennzeichen(veh)), { source = src })
    return true, 'Ausrüstung aufgefüllt.'
end)

---------------------------------------------------------------------------
-- Aufstellen und Einsammeln
---------------------------------------------------------------------------

lib.callback.register('ds_streife:server:aufstellen', function(src, pos, heading)
    local t = traegt[src]
    if not t or not isCop(src) or type(pos) ~= 'table' then return false end
    local c = vec3(tonumber(pos.x) or 0, tonumber(pos.y) or 0, tonumber(pos.z) or 0)
    if not nah(src, c, 3.5) then return false, 'Zu weit weg.' end
    local anzahl = 0
    for _, o in pairs(OBJ) do if o.von == src then anzahl = anzahl + 1 end end
    if anzahl >= A.maxObjekte then return false, ('Du hast schon %d Objekte aufgestellt – erst welche einsammeln.'):format(A.maxObjekte) end
    local def = A.objekte[t.key]
    local ent = CreateObjectNoOffset(joaat(def.modell), c.x, c.y, c.z, true, true, false)
    local warte = GetGameTimer() + 2000
    while not DoesEntityExist(ent) and GetGameTimer() < warte do Wait(0) end
    if not DoesEntityExist(ent) then return false, 'Aufstellen fehlgeschlagen.' end
    SetEntityHeading(ent, (tonumber(heading) or 0.0) + 0.0)
    FreezeEntityPosition(ent, def.fest == true)
    SetEntityOrphanMode(ent, 2)
    Entity(ent).state:set('ds_streife_obj', t.key, true)
    local id = NetworkGetNetworkIdFromEntity(ent)
    OBJ[id] = { key = t.key, von = src, fahrzeug = t.fahrzeug, zeit = os.time(), ent = ent, x = c.x, y = c.y, z = c.z }
    traegt[src] = nil
    veroeffentlichen()
    if t.key == 'nagelband' then log(('%s legt ein Nagelband aus'):format(name(src)), { source = src }) end
    return true
end)

lib.callback.register('ds_streife:server:einsammeln', function(src, netId)
    local id = tonumber(netId)
    local o = id and OBJ[id]
    if not o or not isCop(src) then return false end
    if not DoesEntityExist(o.ent) or #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(o.ent)) > A.einsammeln + 1.5 then return false, 'Zu weit weg.' end
    local def = A.objekte[o.key]
    if def.brennt then
        entfernen(id)
        return true, nil, 'Fackel gelöscht.'
    end
    if traegt[src] then return false, 'Du hast schon etwas in der Hand.' end
    entfernen(id)
    traegt[src] = { key = o.key, fahrzeug = o.fahrzeug }
    return true, o.key
end)

-- Was trage ich? (nach Resource-Neustart des Clients)
lib.callback.register('ds_streife:server:traegt', function(src) return traegt[src] and traegt[src].key or nil end)

AddEventHandler('playerDropped', function() traegt[source] = nil end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, o in pairs(OBJ) do if DoesEntityExist(o.ent) then DeleteEntity(o.ent) end end
    GlobalState.ds_streife_objekte = {}
end)
GlobalState.ds_streife_objekte = {}

---------------------------------------------------------------------------
-- Waffenhalterung
---------------------------------------------------------------------------

---Spieler sitzt vorn in genau diesem Dienstfahrzeug
local function vorneIn(src, veh)
    local ped = GetPlayerPed(src)
    return GetVehiclePedIsIn(ped, false) == veh and (GetPedInVehicleSeat(veh, -1) == ped or GetPedInVehicleSeat(veh, 0) == ped)
end

local function waffeDef(waffe) for _, w in ipairs(H.waffen) do if w.waffe == waffe then return w end end end

lib.callback.register('ds_streife:server:halterung', function(src, netId)
    local veh = fahrzeug(netId)
    if not isCop(src) or not veh or not vorneIn(src, veh) then return nil end
    local v, cid, r = vorrat(veh), spieler(src).PlayerData.citizenid, rang(src)
    local l = {}
    for _, w in ipairs(H.waffen) do
        local status = v.halterung[w.waffe]
        l[#l + 1] = { waffe = w.waffe, label = w.label, drin = status == false, meine = status == cid, erlaubt = r >= w.rang }
    end
    return l
end)

lib.callback.register('ds_streife:server:waffeNehmen', function(src, netId, waffe)
    local veh, w = fahrzeug(netId), waffeDef(waffe)
    if not isCop(src) or not veh or not w or not vorneIn(src, veh) then return false, 'Nicht möglich.' end
    if rang(src) < w.rang then return false, ('Die %s ist erst ab einem höheren Rang freigegeben.'):format(w.label) end
    local v = vorrat(veh)
    if v.halterung[waffe] ~= false then return false, ('Die %s ist nicht in der Halterung.'):format(w.label) end
    if not inv:CanCarryItem(src, waffe, 1) then return false, 'Das kannst du nicht mehr tragen.' end
    local plate = kennzeichen(veh)
    local ok = inv:AddItem(src, waffe, 1, { registered = 'LSPD', serial = ('POL-%s'):format(plate), ammo = w.munition and w.munition.anzahl or 0, durability = 100, halterung = plate })
    if not ok then return false end
    v.halterung[waffe] = spieler(src).PlayerData.citizenid
    speichern(veh, v)
    log(('%s nimmt die %s aus der Halterung von %s'):format(name(src), w.label, plate), { source = src })
    return true
end)

lib.callback.register('ds_streife:server:waffeZurueck', function(src, netId, waffe)
    local veh, w = fahrzeug(netId), waffeDef(waffe)
    if not isCop(src) or not veh or not w or not vorneIn(src, veh) then return false, 'Nicht möglich.' end
    local v, plate = vorrat(veh), kennzeichen(veh)
    if v.halterung[waffe] == false then return false, 'Die Halterung ist schon belegt.' end
    local slots = inv:GetSlotsWithItem(src, waffe, { halterung = plate }) or {}
    local slot = slots[1]
    if not slot or not inv:RemoveItem(src, waffe, 1, nil, slot.slot) then return false, ('Du hast keine %s aus diesem Fahrzeug dabei.'):format(w.label) end
    v.halterung[waffe] = false
    speichern(veh, v)
    log(('%s legt die %s zurück in die Halterung von %s'):format(name(src), w.label, plate), { source = src })
    return true
end)

---Für ds_police (Fuhrpark): fehlt eine Waffe in der Halterung?
exports('HalterungFehlt', function(veh)
    local v = DoesEntityExist(veh) and Entity(veh).state.ds_ausruestung
    if type(v) ~= 'table' then return nil end
    for _, w in ipairs(H.waffen) do if v.halterung[w.waffe] ~= false then return w.label end end
end)
