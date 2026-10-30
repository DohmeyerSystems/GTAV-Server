-- Rettungsdienst/Krankenhaus: Wache (Lager, Fuhrpark), Personen tragen, Trage, Testhilfen
-- State Bags:
--   Spieler  ds_traegt     = Server-ID der getragenen Person | false
--   Spieler  ds_getragen   = Server-ID des Trägers | false
--   Spieler  ds_aufTrage   = Netz-ID der Trage | false
--   Fahrzeug ds_trageDrin  = true (Trage im Fahrzeug verstaut) | false
--   Objekt   ds_trage      = { patient = id?, schieber = id?, fahrzeug = netId?, rtw = netId }

local function getPlayer(src) return exports.qbx_core:GetPlayer(src) end

local function log(message, opts)
    if GetResourceState('ds_logs') == 'started' then exports.ds_logs:Log('medizin', message, opts) end
end

local function notify(src, msg, typ)
    lib.notify(src, { title = 'Rettungsdienst', description = msg, type = typ or 'inform' })
end

local function charName(src)
    local p = getPlayer(src)
    return p and ('%s %s'):format(p.PlayerData.charinfo.firstname, p.PlayerData.charinfo.lastname) or GetPlayerName(src)
end

local function job(src)
    local p = getPlayer(src)
    return p and p.PlayerData.job
end

local function imDienst(src)
    local j = job(src)
    return j ~= nil and j.type == Config.EmsJobType and j.onduty == true
end

local function pos(src) return GetEntityCoords(GetPlayerPed(src)) end

local function abstand(a, b) return #(pos(a) - pos(b)) end

local function imFahrzeug(src) return GetVehiclePedIsIn(GetPlayerPed(src), false) ~= 0 end

local function bewusstlos(src) return Player(src).state.dead == true end

local function gefesselt(src) return Player(src).state.ds_cuffed == true end

---------------------------------------------------------------------------
-- Wache: Lager und Fuhrpark
---------------------------------------------------------------------------

local GRUPPEN = { ambulance = 0, krankenhaus = 0 }

CreateThread(function()
    for i, w in ipairs(Config.Wachen) do
        exports.ox_inventory:RegisterStash(('ems_lager_%d'):format(i), ('Lager – %s'):format(w.label), Config.Lager.slots, Config.Lager.gewicht, nil, GRUPPEN, w.lager)
    end
end)

local dienstFahrzeuge = {} -- src -> entity

---@return boolean
local function darfFahrzeug(src, f)
    local j = job(src)
    local min = j and f.jobs[j.name]
    return min ~= nil and j.grade.level >= min
end

lib.callback.register('ds_medical:server:fahrzeug', function(src, wacheIndex, index)
    local w = Config.Wachen[tonumber(wacheIndex) or 0]
    local f = Config.Fahrzeuge[tonumber(index) or 0]
    if not w or not f or not imDienst(src) then return false, 'Nur im Dienst.' end
    local punkt = f.heli and w.heli or w.fuhrpark
    if not punkt or #(pos(src) - punkt.menu) > 5.0 then return false, 'Hier gibt es dieses Fahrzeug nicht.' end
    if not darfFahrzeug(src, f) then return false, 'Dafür reicht deine Qualifikation nicht.' end

    local alt = dienstFahrzeuge[src]
    if alt and DoesEntityExist(alt) then DeleteEntity(alt) end

    local plate = Config.Kennzeichen:format(math.random(0, 9999))
    local ok, _, vehicle = pcall(qbx.spawnVehicle, { model = f.model, spawnSource = punkt.spawn, props = { plate = plate, livery = f.livery, modLivery = f.livery } })
    if not ok or not vehicle then return false, 'Ausparken fehlgeschlagen (Platz frei?).' end

    dienstFahrzeuge[src] = vehicle
    Entity(vehicle).state:set('ds_dutyVehicle', true, true)
    if f.trage then Entity(vehicle).state:set('ds_trageDrin', true, true) end
    if GetResourceState('ds_vehiclekeys') == 'started' then exports.ds_vehiclekeys:GiveTempKey(src, plate) end
    log(('%s nimmt %s (%s)'):format(charName(src), f.label, plate), { source = src })
    return true, f.label
end)

lib.callback.register('ds_medical:server:fahrzeugZurueck', function(src, wacheIndex)
    local w = Config.Wachen[tonumber(wacheIndex) or 0]
    local vehicle = dienstFahrzeuge[src]
    if not w or not vehicle or not DoesEntityExist(vehicle) then return false end
    local nah = #(GetEntityCoords(vehicle) - w.fuhrpark.menu) < 30.0 or (w.heli and #(GetEntityCoords(vehicle) - w.heli.menu) < 30.0)
    if not nah then return false end
    -- Trage mit entsorgen
    local trageNet = Entity(vehicle).state.ds_trageNet
    local trage = trageNet and NetworkGetEntityFromNetworkId(trageNet)
    if trage and trage ~= 0 and DoesEntityExist(trage) then DeleteEntity(trage) end
    DeleteEntity(vehicle)
    dienstFahrzeuge[src] = nil
    return true
end)

---------------------------------------------------------------------------
-- Zustimmung (bei Personen, die wach sind)
---------------------------------------------------------------------------

---@return boolean
local function zustimmung(ziel, frage)
    if bewusstlos(ziel) or gefesselt(ziel) then return true end
    local ok, antwort = pcall(lib.callback.await, 'ds_medical:client:zustimmung', ziel, frage, Config.Tragen.zustimmungSek)
    return ok and antwort == true
end

---------------------------------------------------------------------------
-- Personen tragen (Feuerwehrgriff)
---------------------------------------------------------------------------

local function tragenEnde(traeger)
    local ziel = Player(traeger).state.ds_traegt
    Player(traeger).state:set('ds_traegt', false, true)
    if ziel and getPlayer(ziel) then Player(ziel).state:set('ds_getragen', false, true) end
end

lib.callback.register('ds_medical:server:tragen', function(src, ziel)
    ziel = tonumber(ziel)
    if not ziel or ziel == src or not getPlayer(ziel) then return false end
    if abstand(src, ziel) > 3.0 then return false, 'Zu weit entfernt.' end
    if imFahrzeug(src) or imFahrzeug(ziel) then return false, 'Nicht im Fahrzeug.' end
    if Player(src).state.ds_traegt or Player(src).state.ds_getragen then return false, 'Du trägst schon jemanden.' end
    if Player(ziel).state.ds_getragen or Player(ziel).state.ds_traegt or Player(ziel).state.ds_aufTrage then return false, 'Geht gerade nicht.' end
    if not zustimmung(ziel, ('%s möchte dich tragen. Einverstanden?'):format(charName(src))) then return false, 'Die Person möchte nicht getragen werden.' end
    if abstand(src, ziel) > 3.5 then return false, 'Zu weit entfernt.' end
    Player(ziel).state:set('ds_escortedBy', false, true)
    Player(src).state:set('ds_traegt', ziel, true)
    Player(ziel).state:set('ds_getragen', src, true)
    return true
end)

-- Absetzen: Träger, oder die getragene Person befreit sich (nur wenn wach und nicht gefesselt)
RegisterNetEvent('ds_medical:server:absetzen', function()
    local src = source
    if Player(src).state.ds_traegt then return tragenEnde(src) end
    local traeger = Player(src).state.ds_getragen
    if traeger and not bewusstlos(src) and not gefesselt(src) then tragenEnde(traeger) end
end)

---------------------------------------------------------------------------
-- Trage
---------------------------------------------------------------------------

local tragen = {} -- [netId] = { rtw = netId?, patient = src?, schieber = src?, fahrzeug = netId? } (rtw = nil: aus dem Item aufgestellt)

local function trageObjekt(net)
    local e = NetworkGetEntityFromNetworkId(tonumber(net) or 0)
    return e ~= 0 and DoesEntityExist(e) and e or nil
end

local function trageSync(net)
    local t, e = tragen[net], trageObjekt(net)
    if t and e then Entity(e).state:set('ds_trage', { rtw = t.rtw, patient = t.patient, schieber = t.schieber, fahrzeug = t.fahrzeug }, true) end
end

local function fahrzeugVon(net)
    local v = NetworkGetEntityFromNetworkId(tonumber(net) or 0)
    return v ~= 0 and DoesEntityExist(v) and v or nil
end

local function patientRunter(net)
    local t = tragen[net]
    if not t or not t.patient then return end
    if getPlayer(t.patient) then Player(t.patient).state:set('ds_aufTrage', false, true) end
    t.patient = nil
end

---Für die Klinik: Spieler von Trage/Tragen lösen, bevor er auf einen Behandlungsplatz kommt
Rettung = {}
function Rettung.freimachen(ziel)
    local net = Player(ziel).state.ds_aufTrage
    if net and tragen[net] then patientRunter(net) trageSync(net) end
    local traeger = Player(ziel).state.ds_getragen
    if traeger then tragenEnde(traeger) end
    Player(ziel).state:set('ds_escortedBy', false, true)
end

-- 1. Trage aus dem Fahrzeug nehmen (Client erzeugt das Objekt danach und meldet es an)
lib.callback.register('ds_medical:server:trageHolen', function(src, vehNet)
    local veh = fahrzeugVon(vehNet)
    if not veh or not imDienst(src) then return false, 'Nur im Dienst.' end
    if #(GetEntityCoords(veh) - pos(src)) > 7.0 then return false, 'Zu weit entfernt.' end
    if Entity(veh).state.ds_trageDrin ~= true then return false, 'Keine Trage im Fahrzeug.' end
    Entity(veh).state:set('ds_trageDrin', false, true)
    return true
end)

lib.callback.register('ds_medical:server:trageAnmelden', function(src, net, vehNet)
    local e, veh = trageObjekt(net), fahrzeugVon(vehNet)
    if not e or not veh or not imDienst(src) then
        if veh then Entity(veh).state:set('ds_trageDrin', true, true) end
        return false
    end
    tragen[net] = { rtw = vehNet, schieber = src }
    Entity(veh).state:set('ds_trageNet', net, true)
    trageSync(net)
    return true
end)

-- 1b. Zusammengeklappte Trage (Item) aufstellen
lib.callback.register('ds_medical:server:trageAufstellen', function(src, net)
    local e = trageObjekt(net)
    if not e or not imDienst(src) then if e then DeleteEntity(e) end return false, 'Nur im Dienst.' end
    if #(GetEntityCoords(e) - pos(src)) > 4.0 or not exports.ox_inventory:RemoveItem(src, Config.Trage.item, 1) then
        DeleteEntity(e)
        return false, 'Keine Trage dabei.'
    end
    tragen[net] = { schieber = src }
    trageSync(net)
    return true
end)

-- 2. Schieben / Abstellen
lib.callback.register('ds_medical:server:trageSchieben', function(src, net, an)
    local t, e = tragen[net], trageObjekt(net)
    if not t or not e or not imDienst(src) then return false end
    if an then
        if t.fahrzeug then return false, 'Erst ausladen.' end
        if t.schieber and t.schieber ~= src and getPlayer(t.schieber) then return false, 'Wird schon geschoben.' end
        if #(GetEntityCoords(e) - pos(src)) > 3.0 then return false end
        t.schieber = src
    elseif t.schieber == src then
        t.schieber = nil
    end
    trageSync(net)
    return true
end)

-- 3. Patient auflegen / herunternehmen
lib.callback.register('ds_medical:server:patientAuflegen', function(src, net, ziel)
    local t, e = tragen[net], trageObjekt(net)
    ziel = tonumber(ziel)
    if not t or not e or not imDienst(src) or not ziel or ziel == src or not getPlayer(ziel) then return false end
    if t.patient then return false, 'Auf der Trage liegt schon jemand.' end
    if #(GetEntityCoords(e) - pos(ziel)) > 4.0 then return false, 'Patient zu weit von der Trage entfernt.' end
    if imFahrzeug(ziel) or Player(ziel).state.ds_aufTrage then return false, 'Geht gerade nicht.' end
    if not zustimmung(ziel, ('%s möchte dich auf die Trage legen. Einverstanden?'):format(charName(src))) then return false, 'Die Person möchte nicht.' end
    -- vom Tragen/Eskortieren übernehmen
    local traeger = Player(ziel).state.ds_getragen
    if traeger then tragenEnde(traeger) end
    Player(ziel).state:set('ds_escortedBy', false, true)
    t.patient = ziel
    Player(ziel).state:set('ds_aufTrage', net, true)
    trageSync(net)
    log(('%s legt %s auf die Trage'):format(charName(src), charName(ziel)), { source = src, target = ziel })
    return true
end)

lib.callback.register('ds_medical:server:patientRunter', function(src, net)
    local t = tragen[net]
    if not t or not imDienst(src) or not t.patient then return false end
    if t.fahrzeug then return false, 'Erst ausladen.' end
    patientRunter(net)
    trageSync(net)
    return true
end)

-- Wache Patienten können selbst aufstehen (nicht bewusstlos, nicht gefesselt)
RegisterNetEvent('ds_medical:server:aufstehen', function()
    local src = source
    local net = Player(src).state.ds_aufTrage
    local t = net and tragen[net]
    if not t or bewusstlos(src) or gefesselt(src) or t.fahrzeug then return end
    patientRunter(net)
    trageSync(net)
end)

-- 4. In das Fahrzeug laden / ausladen / verstauen
lib.callback.register('ds_medical:server:trageEinladen', function(src, net, vehNet)
    local t, e, veh = tragen[net], trageObjekt(net), fahrzeugVon(vehNet)
    if not t or not e or not veh or not imDienst(src) then return false end
    if t.fahrzeug then return false end
    if Entity(veh).state.ds_trageDrin ~= false or (Entity(veh).state.ds_trageNet and Entity(veh).state.ds_trageNet ~= net) then
        return false, 'In diesem Fahrzeug ist kein Platz für die Trage.'
    end
    if #(GetEntityCoords(veh) - GetEntityCoords(e)) > 7.0 then return false, 'Fahrzeug zu weit weg.' end
    t.fahrzeug, t.schieber = vehNet, nil
    Entity(veh).state:set('ds_trageNet', net, true)
    trageSync(net)
    return true
end)

lib.callback.register('ds_medical:server:trageAusladen', function(src, vehNet)
    local veh = fahrzeugVon(vehNet)
    if not veh or not imDienst(src) then return false end
    local net = Entity(veh).state.ds_trageNet
    local t = net and tragen[net]
    if not t or not t.fahrzeug then return false end
    if #(GetEntityCoords(veh) - pos(src)) > 7.0 then return false end
    t.fahrzeug = nil
    trageSync(net)
    return true, net
end)

---Zusammenklappen: am Rettungswagen mit freiem Trageplatz verstauen, sonst als Item mitnehmen
lib.callback.register('ds_medical:server:trageVerstauen', function(src, net, vehNet)
    local t, e = tragen[net], trageObjekt(net)
    if not t or not e or not imDienst(src) then return false end
    if t.patient then return false, 'Erst den Patienten herunternehmen.' end
    if t.fahrzeug then return false, 'Erst ausladen.' end
    local veh = fahrzeugVon(vehNet) or fahrzeugVon(t.rtw)
    local frei = veh and Entity(veh).state.ds_trageDrin == false and (Entity(veh).state.ds_trageNet == nil or Entity(veh).state.ds_trageNet == net)
    if frei and #(GetEntityCoords(veh) - GetEntityCoords(e)) <= 7.0 then
        DeleteEntity(e)
        tragen[net] = nil
        Entity(veh).state:set('ds_trageDrin', true, true)
        Entity(veh).state:set('ds_trageNet', nil, true)
        return true, 'Trage im Fahrzeug verstaut.'
    end
    if not exports.ox_inventory:CanCarryItem(src, Config.Trage.item, 1) then return false, 'Zu schwer – kein Platz im Inventar.' end
    if t.rtw then
        local alt = fahrzeugVon(t.rtw)
        if alt and Entity(alt).state.ds_trageNet == net then Entity(alt).state:set('ds_trageNet', nil, true) end
    end
    DeleteEntity(e)
    tragen[net] = nil
    exports.ox_inventory:AddItem(src, Config.Trage.item, 1)
    return true, 'Trage zusammengeklappt (im Inventar).'
end)

---------------------------------------------------------------------------
-- Aufräumen
---------------------------------------------------------------------------

AddEventHandler('playerDropped', function()
    local src = source
    if Player(src).state.ds_traegt then tragenEnde(src) end
    local traeger = Player(src).state.ds_getragen
    if traeger and getPlayer(traeger) then Player(traeger).state:set('ds_traegt', false, true) end
    for net, t in pairs(tragen) do
        if t.patient == src then t.patient = nil trageSync(net) end
        if t.schieber == src then t.schieber = nil trageSync(net) end
    end
    local veh = dienstFahrzeuge[src]
    if veh and DoesEntityExist(veh) then DeleteEntity(veh) end
    dienstFahrzeuge[src] = nil
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for net in pairs(tragen) do
        patientRunter(net)
        local e = trageObjekt(net)
        if e then DeleteEntity(e) end
    end
end)

---------------------------------------------------------------------------
-- Testhilfen (Team) – allein testen ohne zweite Person
---------------------------------------------------------------------------

local ZONEN, ARTEN = {}, {}
for _, z in ipairs({ 'kopf', 'brust', 'bauch', 'arm_l', 'arm_r', 'bein_l', 'bein_r' }) do ZONEN[#ZONEN + 1] = z end
for _, a in ipairs({ 'prellung', 'schnitt', 'schuss', 'bruch', 'verbrennung' }) do ARTEN[#ARTEN + 1] = a end

lib.addCommand('verletzen', {
    help = 'Test: Verletzung zufügen – /verletzen zone art stufe [id]',
    params = {
        { name = 'zone', type = 'string', help = table.concat(ZONEN, ', ') },
        { name = 'art', type = 'string', help = table.concat(ARTEN, ', ') },
        { name = 'stufe', type = 'number', help = '1–3', optional = true },
        { name = 'id', type = 'playerId', help = 'Spieler-ID (leer = du selbst)', optional = true },
    },
    restricted = Config.TestRecht,
}, function(src, args)
    local ziel = args.id or src
    if GetResourceState('ds_koerper') ~= 'started' then return notify(src, 'ds_koerper läuft nicht.', 'error') end
    local ok, err = exports.ds_koerper:Verletzen(ziel, args.zone, args.art, args.stufe or 2)
    notify(src, ok and ('Verletzung gesetzt: %s, %s, Stufe %d.'):format(args.zone, args.art, args.stufe or 2) or err, ok and 'success' or 'error')
    if ok then log(('/verletzen %s %s %s'):format(args.zone, args.art, args.stufe or 2), { source = src, target = ziel }) end
end)

lib.addCommand('bewusstlos', {
    help = 'Test: bewusstlos werden – /bewusstlos [id]',
    params = { { name = 'id', type = 'playerId', help = 'Spieler-ID (leer = du selbst)', optional = true } },
    restricted = Config.TestRecht,
}, function(src, args)
    local ziel = args.id or src
    TriggerClientEvent('ds_medical:client:testBewusstlos', ziel)
    log('/bewusstlos', { source = src, target = ziel })
end)

lib.addCommand('medtest', {
    help = 'Test: Fachbehandlungen auch an dir selbst (an/aus)',
    restricted = Config.TestRecht,
}, function(src)
    local an = not Player(src).state.ds_medtest
    Player(src).state:set('ds_medtest', an, true)
    notify(src, an and 'Testmodus an: Fachbehandlungen auch an dir selbst (F3). Job Rettungsdienst/Krankenhaus im Dienst nötig.' or 'Testmodus aus.', 'inform')
end)
