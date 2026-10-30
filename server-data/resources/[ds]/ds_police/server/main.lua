-- Player-States am Zielspieler:
--   ds_cuffed      = true/false   (gefesselt)
--   ds_escortedBy  = Server-ID des Beamten oder false

local officerStatus = {}   -- source -> Statusnummer
local dutyVehicles = {}    -- source -> Fahrzeug-Entity
local dispatches = {}      -- neueste zuerst
local dispatchId = 0
local lastCall = {}        -- source -> os.time() (Bürger-Notruf)

local function log(category, message, opts)
    if GetResourceState('ds_logs') == 'started' then
        exports.ds_logs:Log(category, message, opts)
    else
        print(('[%s] %s'):format(category, message))
    end
end

local function notify(src, msg, kind, title)
    lib.notify(src, { title = title or 'Polizei', description = msg, type = kind or 'inform', duration = 8000 })
end

local function getPlayer(src)
    return exports.qbx_core:GetPlayer(src)
end

---@param src number
---@param requireDuty? boolean (Standard: true)
local function isCop(src, requireDuty)
    local player = getPlayer(src)
    local job = player and player.PlayerData.job
    if not job or job.type ~= Config.JobType then return false end
    return requireDuty == false or job.onduty == true
end

local function grade(src)
    local job = getPlayer(src).PlayerData.job
    return job.grade and job.grade.level or 0
end

local function charName(src)
    local c = getPlayer(src).PlayerData.charinfo
    return ('%s %s'):format(c.firstname, c.lastname)
end

local function distance(a, b)
    return #(GetEntityCoords(GetPlayerPed(a)) - GetEntityCoords(GetPlayerPed(b)))
end

---Gültiges Ziel in Reichweite?
local function validTarget(src, target, maxDist)
    target = tonumber(target)
    if not target or target == src or not getPlayer(target) then return nil end
    if distance(src, target) > maxDist then return nil end
    return target
end

local function isCuffed(target) return Player(target).state.ds_cuffed == true end
local function isDowned(target) return Player(target).state.dead == true end

local function setEscort(target, officer)
    Player(target).state:set('ds_escortedBy', officer or false, true)
end

---@return number[]
local function copsOnDuty()
    local list = {}
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id) --[[@as number]]
        if isCop(src) then list[#list + 1] = src end
    end
    return list
end

exports('IsCop', isCop)
exports('CopsOnDuty', function() return #copsOnDuty() end)

---------------------------------------------------------------------------
-- Festnahme
---------------------------------------------------------------------------

lib.callback.register('ds_police:server:cuff', function(src, target)
    if not isCop(src) then return false end
    target = validTarget(src, target, 2.5)
    if not target then return false, 'Zu weit entfernt.' end
    if isCuffed(target) then return false, 'Bereits gefesselt.' end
    if Config.Cuffs.item and exports.ox_inventory:Search(src, 'count', Config.Cuffs.item) < 1 then
        return false, 'Du hast keine Handschellen.'
    end

    TriggerClientEvent('ds_police:client:getCuffed', target, src)
    SetTimeout(Config.Cuffs.duration, function()
        if getPlayer(target) then Player(target).state:set('ds_cuffed', true, true) end
    end)
    log('team', 'Handschellen angelegt', { source = src, target = target })
    return true
end)

lib.callback.register('ds_police:server:uncuff', function(src, target)
    if not isCop(src) then return false end
    target = validTarget(src, target, 2.5)
    if not target or not isCuffed(target) then return false end
    Player(target).state:set('ds_cuffed', false, true)
    setEscort(target, false)
    return true
end)

lib.callback.register('ds_police:server:escort', function(src, target)
    if not isCop(src) then return false end
    target = validTarget(src, target, 3.0)
    if not target or not (isCuffed(target) or isDowned(target)) then return false end
    local current = Player(target).state.ds_escortedBy
    setEscort(target, (current and current ~= false) and false or src)
    return true
end)

lib.callback.register('ds_police:server:putInVehicle', function(src, target, netId)
    if not isCop(src) then return false end
    target = validTarget(src, target, 5.0)
    if not target or not (isCuffed(target) or isDowned(target)) then return false end
    local vehicle = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
    if not vehicle or vehicle == 0 or #(GetEntityCoords(vehicle) - GetEntityCoords(GetPlayerPed(src))) > 6.0 then return false end
    setEscort(target, false)
    TriggerClientEvent('ds_police:client:putInVehicle', target, netId)
    return true
end)

lib.callback.register('ds_police:server:takeOutOfVehicle', function(src, target)
    if not isCop(src) then return false end
    target = validTarget(src, target, 6.0)
    if not target or not (isCuffed(target) or isDowned(target)) then return false end
    TriggerClientEvent('ds_police:client:leaveVehicle', target)
    return true
end)

---------------------------------------------------------------------------
-- Kontrolle
---------------------------------------------------------------------------

lib.callback.register('ds_police:server:checkId', function(src, target)
    if not isCop(src) then return nil end
    target = validTarget(src, target, 3.0)
    if not target then return nil end
    local pd = getPlayer(target).PlayerData
    local info = {
        name = ('%s %s'):format(pd.charinfo.firstname, pd.charinfo.lastname),
        birthdate = pd.charinfo.birthdate,
        nationality = pd.charinfo.nationality,
        citizenid = pd.citizenid,
        licences = pd.metadata.licences or {},
        klassen = GetResourceState('ds_dokumente') == 'started' and exports.ds_dokumente:KlassenText(pd.metadata) or nil,
    }
    if GetResourceState('ds_mdt') == 'started' then
        info.warrant = exports.ds_mdt:GetActiveWarrant('person', pd.citizenid)
    end
    return info
end)

lib.callback.register('ds_police:server:revokeLicence', function(src, target, licence)
    if not isCop(src) or (licence ~= 'driver' and licence ~= 'weapon') then return false end
    target = validTarget(src, target, 3.0)
    if not target then return false end
    local licences = getPlayer(target).PlayerData.metadata.licences or {}
    if not licences[licence] then return false, 'Lizenz ist nicht vorhanden.' end
    licences[licence] = false
    exports.qbx_core:SetMetadata(target, 'licences', licences)
    local label = licence == 'driver' and 'Führerschein' or 'Waffenschein'
    notify(target, ('Dein %s wurde von %s eingezogen.'):format(label, charName(src)), 'error')
    log('team', ('%s eingezogen'):format(label), { source = src, target = target })
    return true
end)

---------------------------------------------------------------------------
-- Haft (xt-prison)
---------------------------------------------------------------------------

---Spieler ins Gefängnis schicken. Wird auch von ds_mdt genutzt.
---@return boolean ok, string? err
local function jail(src, target, minutes, reason)
    minutes = math.floor(tonumber(minutes) or 0)
    if minutes < 1 or minutes > Config.MaxJailMinutes then
        return false, ('Haftzeit 1–%d Minuten.'):format(Config.MaxJailMinutes)
    end
    if GetResourceState('xt-prison') ~= 'started' then return false, 'Gefängnis-System nicht aktiv.' end

    Player(target).state:set('ds_cuffed', false, true)
    setEscort(target, false)
    lib.callback.await('xt-prison:client:enterJail', target, minutes)
    notify(target, ('Du wurdest zu %d Minuten Haft verurteilt. Grund: %s'):format(minutes, reason or '-'), 'error', 'Haft')
    log('team', ('Haft: %d Minuten'):format(minutes), { source = src, target = target, fields = { { name = 'Grund', value = reason or '-' } } })
    return true
end

exports('Jail', jail)

lib.callback.register('ds_police:server:jail', function(src, target, minutes, reason)
    if not isCop(src) then return false end
    target = validTarget(src, target, 5.0)
    if not target then return false, 'Zu weit entfernt.' end
    if not isCuffed(target) then return false, 'Die Person muss gefesselt sein.' end
    local ok, err = jail(src, target, minutes, reason)
    if ok then if GetResourceState('ds_karriere') == 'started' then exports.ds_karriere:Aufgabe(src, 'festnahme') end end
    if ok and GetResourceState('ds_mdt') == 'started' then
        exports.ds_mdt:AddRecord({
            citizenid = getPlayer(target).PlayerData.citizenid,
            charges = { { label = reason or 'Haft vor Ort', fine = 0, jail = math.floor(minutes) } },
            fine = 0, jail = math.floor(minutes), officerSrc = src, note = 'Haft vor Ort verhängt',
        })
    end
    return ok, err
end)

---------------------------------------------------------------------------
-- Fahrzeuge: Halter, Beschlagnahmen
---------------------------------------------------------------------------

local function nearVehicle(src, netId, maxDist)
    local vehicle = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then return nil end
    if #(GetEntityCoords(vehicle) - GetEntityCoords(GetPlayerPed(src))) > maxDist then return nil end
    return vehicle
end

lib.callback.register('ds_police:server:vehicleOwner', function(src, netId)
    if not isCop(src) then return nil end
    local vehicle = nearVehicle(src, netId, 8.0)
    if not vehicle then return nil end
    local plate = GetVehicleNumberPlateText(vehicle)
    local owner = GetResourceState('ds_zulassung') == 'started' and exports.ds_zulassung:GetVehicleOwner(plate) or nil
    if not owner and GetResourceState('ds_uebung') == 'started' then owner = exports.ds_uebung:Fahrzeug(plate) end -- Übungskennzeichen (UEB…)
    local warrant = GetResourceState('ds_mdt') == 'started' and exports.ds_mdt:GetActiveWarrant('fahrzeug', plate) or nil
    return { plate = plate, owner = owner, warrant = warrant }
end)

lib.callback.register('ds_police:server:impound', function(src, netId)
    if not isCop(src) then return false end
    local vehicle = nearVehicle(src, netId, 6.0)
    if not vehicle then return false end
    if GetPedInVehicleSeat(vehicle, -1) ~= 0 then return false, 'Im Fahrzeug sitzt noch jemand.' end

    local plate = GetVehicleNumberPlateText(vehicle)
    local vehicleId = Entity(vehicle).state.vehicleid or exports.qbx_vehicles:GetVehicleIdByPlate(plate)
    if vehicleId then
        MySQL.update.await('UPDATE player_vehicles SET state = 2, garage = ?, depotprice = ? WHERE id = ?',
            { Config.Impound.depot, Config.Impound.fee, vehicleId })
    end
    DeleteEntity(vehicle)
    log('team', ('Fahrzeug %s %s'):format(qbx.string.trim(plate), vehicleId and 'beschlagnahmt (Abschlepphof)' or 'entfernt (NPC)'), { source = src })
    return true, vehicleId ~= nil
end)

---------------------------------------------------------------------------
-- Revier-Punkte ingame setzen (/pdpunkt): gespeichert in KVP, für alle Resources über GlobalState
---------------------------------------------------------------------------

local punkte = {}
do
    local ok, t = pcall(json.decode, GetResourceKvpString('pd_punkte') or '')
    if ok and type(t) == 'table' then punkte = t end
    PunkteAnwenden(punkte)
    GlobalState.ds_pd_punkte = punkte
end

-- Waffenkammer, Spinde, Asservatenkammer haben in ox_inventory keinen festen Ort mehr:
-- öffnen nur, wenn man am jeweiligen Revier-Punkt steht (Schutz gegen Öffnen per Cheat von überall)
local function amPunkt(src, key, maxDist)
    local c = GetEntityCoords(GetPlayerPed(src))
    for _, station in ipairs(Config.Stations) do
        if station[key] and #(c - station[key].xyz) <= (maxDist or 4.0) then return true end
    end
    return false
end

CreateThread(function()
    while GetResourceState('ox_inventory') ~= 'started' do Wait(500) end
    local ox = exports.ox_inventory
    ox:registerHook('openShop', function(p) return amPunkt(p.source, 'waffenkammer') end, { typeFilter = { PoliceArmoury = true } })
    ox:registerHook('openInventory', function(p)
        if p.inventoryType == 'policeevidence' then return amPunkt(p.source, 'asservaten') end
        if type(p.inventoryId) == 'string' and p.inventoryId:find('^policelocker') then return amPunkt(p.source, 'spind') end
    end, { inventoryFilter = { '^evidence%-', '^policelocker' } })
end)

lib.addCommand('pdpunkt', {
    help = 'Punkte im Polizeirevier setzen (Dienst, Umkleide, Waffenkammer, MDT, Empfang, Fuhrpark …)',
    restricted = Config.PunktRecht,
}, function(src)
    if src == 0 then return end
    TriggerClientEvent('ds_police:client:punktMenue', src)
end)

lib.callback.register('ds_police:server:punktSetzen', function(src, index, key)
    if not IsPlayerAceAllowed(src, 'command.pdpunkt') then return false end
    index = tonumber(index) or 1
    local gueltig = false
    for _, p in ipairs(Config.Punkte) do if p.key == key then gueltig = true end end
    if not gueltig or not Config.Stations[index] then return false end
    local ped = GetPlayerPed(src)
    local veh = GetVehiclePedIsIn(ped, false)
    local ent = key == 'garagenSpawn' and veh ~= 0 and veh or ped
    local c = GetEntityCoords(ent)
    -- Fußpunkte auf Bodenhöhe der Hüfte belassen (wie bisherige Config-Werte)
    punkte[tostring(index)] = punkte[tostring(index)] or {}
    punkte[tostring(index)][key] = { x = c.x, y = c.y, z = c.z, w = GetEntityHeading(ent) }
    SetResourceKvp('pd_punkte', json.encode(punkte))
    PunkteAnwenden(punkte)
    GlobalState.ds_pd_punkte = punkte
    log('support', ('Revier-Punkt „%s“ (Station %d) gesetzt: %.2f, %.2f, %.2f'):format(key, index, c.x, c.y, c.z), { source = src })
    return true
end)

lib.callback.register('ds_police:server:punktZuruecksetzen', function(src, index, key)
    if not IsPlayerAceAllowed(src, 'command.pdpunkt') then return false end
    local idx = tostring(tonumber(index) or 1)
    if key == '*' then punkte[idx] = nil elseif punkte[idx] then punkte[idx][key] = nil end
    SetResourceKvp('pd_punkte', json.encode(punkte))
    PunkteAnwenden(punkte)
    GlobalState.ds_pd_punkte = punkte
    log('support', ('Revier-Punkt „%s“ (Station %s) auf Standard zurückgesetzt'):format(key == '*' and 'alle' or key, idx), { source = src })
    return true
end)

---------------------------------------------------------------------------
-- Dienst, Fahrzeuge, Status
---------------------------------------------------------------------------

local function nearStationPoint(src, stationIndex, key, maxDist)
    local station = Config.Stations[tonumber(stationIndex) or 0]
    if not station then return nil end
    local point = key == 'garage' and station.garage.menu or station[key]
    if #(GetEntityCoords(GetPlayerPed(src)) - point.xyz) > maxDist then return nil end
    return station
end

---Dienst setzen (Dienstpunkt in der Wache oder MDT); nil = umschalten
local function setDienst(src, onDuty)
    if not isCop(src, false) then return false end
    if onDuty == nil then onDuty = not getPlayer(src).PlayerData.job.onduty end
    exports.qbx_core:SetJobDuty(src, onDuty)
    if onDuty then officerStatus[src] = 2 else officerStatus[src] = nil end
    notify(src, onDuty and 'Dienst begonnen.' or 'Dienst beendet.')
    log('team', onDuty and 'Polizei: Dienstbeginn' or 'Polizei: Dienstende', { source = src })
    return true, onDuty
end
exports('SetDienst', setDienst)

RegisterNetEvent('ds_police:server:toggleDuty', function(stationIndex)
    local src = source
    if not isCop(src, false) or not nearStationPoint(src, stationIndex, 'duty', 4.0) then return end
    setDienst(src)
end)

lib.callback.register('ds_police:server:spawnVehicle', function(src, stationIndex, model)
    if not isCop(src) then return false end
    local station = nearStationPoint(src, stationIndex, 'garage', 5.0)
    if not station then return false end

    local entry
    for _, v in ipairs(Config.Vehicles) do
        if v.model == model then entry = v break end
    end
    if not entry or grade(src) < entry.grade then return false, 'Dafür reicht dein Rang nicht.' end

    local old = dutyVehicles[src]
    if old and DoesEntityExist(old) then DeleteEntity(old) end

    local plate = ('LSPD%04d'):format(math.random(0, 9999))
    local ok, _, vehicle = pcall(qbx.spawnVehicle, { model = model, spawnSource = station.garage.spawn, props = { plate = plate } })
    if not ok or not vehicle then return false, 'Ausparken fehlgeschlagen (Platz frei?).' end

    dutyVehicles[src] = vehicle
    Entity(vehicle).state:set('ds_dutyVehicle', true, true)
    exports.ds_vehiclekeys:GiveTempKey(src, plate)
    return true, entry.label
end)

lib.callback.register('ds_police:server:returnVehicle', function(src, stationIndex)
    local station = nearStationPoint(src, stationIndex, 'garage', 25.0)
    local vehicle = dutyVehicles[src]
    if not station or not vehicle or not DoesEntityExist(vehicle) then return false end
    if #(GetEntityCoords(vehicle) - station.garage.menu.xyz) > 30.0 then return false end
    -- ds_streife: Waffen aus der Halterung müssen zurück ins Fahrzeug
    local fehlt = GetResourceState('ds_streife') == 'started' and exports.ds_streife:HalterungFehlt(vehicle) or nil
    if fehlt then return false, ('Die %s fehlt noch in der Halterung – erst zurücklegen (im Fahrzeug: Y → Streife → Waffenhalterung).'):format(fehlt) end
    DeleteEntity(vehicle)
    dutyVehicles[src] = nil
    return true
end)

local function setStatus(src, status)
    status = tonumber(status)
    if not isCop(src) or not Config.Statuses[status] then return false end
    officerStatus[src] = status
    return true
end

exports('SetStatus', setStatus)

---Liegt die Position an einer Wache (Fuhrpark)? Für ds_streife (Ausrüstung auffüllen)
exports('NaheWache', function(coords, radius)
    for _, st in ipairs(Config.Stations) do
        if st.garage and #(coords - st.garage.menu.xyz) <= (radius or 40.0) then return st.label end
    end
end)
exports('GetStatuses', function() return Config.Statuses end)
exports('GetMaxJail', function() return Config.MaxJailMinutes end)

---Für das MDT: alle Beamten im Dienst
exports('GetOfficers', function()
    local list = {}
    for _, src in ipairs(copsOnDuty()) do
        local pd = getPlayer(src).PlayerData
        list[#list + 1] = {
            source = src,
            name = ('%s %s'):format(pd.charinfo.firstname, pd.charinfo.lastname),
            callsign = pd.metadata.callsign ~= 'NO CALLSIGN' and pd.metadata.callsign or nil,
            job = pd.job.label,
            grade = pd.job.grade and pd.job.grade.name or '',
            status = officerStatus[src] or 1,
            statusLabel = Config.Statuses[officerStatus[src] or 1],
            radio = Player(src).state.radioChannel or 0,
        }
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end)

---------------------------------------------------------------------------
-- Leitstelle: Notrufe und Notfallknopf
---------------------------------------------------------------------------

local function addDispatch(data)
    dispatchId = dispatchId + 1
    data.id = dispatchId
    data.time = os.date('%H:%M')
    table.insert(dispatches, 1, data)
    if #dispatches > Config.Dispatch.keep then table.remove(dispatches) end
    for _, cop in ipairs(copsOnDuty()) do
        TriggerClientEvent('ds_police:client:dispatch', cop, data)
    end
    return data
end

exports('AddDispatch', addDispatch)
exports('GetDispatches', function() return dispatches end)

exports('AssignDispatch', function(src, id)
    for _, d in ipairs(dispatches) do
        if d.id == tonumber(id) then
            d.assigned = charName(src)
            return d
        end
    end
end)

RegisterNetEvent('ds_police:server:citizenCall', function(text, street)
    local src = source
    if not getPlayer(src) or type(text) ~= 'string' then return end
    text = text:gsub('^%s+', ''):gsub('%s+$', '')
    if #text < 3 or #text > 300 then return notify(src, 'Bitte beschreibe den Notfall (3–300 Zeichen).', 'error', 'Notruf') end

    local now = os.time()
    if lastCall[src] and now - lastCall[src] < Config.Dispatch.cooldown then
        return notify(src, 'Du hast gerade erst einen Notruf abgesetzt.', 'error', 'Notruf')
    end
    lastCall[src] = now

    local data = addDispatch({
        type = 'notruf',
        title = 'Notruf',
        text = text,
        caller = charName(src),
        phone = getPlayer(src).PlayerData.charinfo.phone,
        street = type(street) == 'string' and street:sub(1, 120) or '',
        coords = GetEntityCoords(GetPlayerPed(src)),
    })
    local count = #copsOnDuty()
    notify(src, count > 0 and 'Dein Notruf wurde an die Polizei weitergeleitet.' or 'Notruf abgesetzt – aktuell ist keine Streife im Dienst.', count > 0 and 'success' or 'warning', 'Notruf')
    log('support', ('Notruf #%d an die Polizei'):format(data.id), { source = src, fields = { { name = 'Text', value = text } } })
end)

RegisterNetEvent('ds_police:server:panic', function(street)
    local src = source
    if not isCop(src) then return end
    local data = addDispatch({
        type = 'panik',
        title = '!!! NOTFALLKNOPF !!!',
        text = ('%s braucht sofort Unterstützung!'):format(charName(src)),
        caller = charName(src),
        street = type(street) == 'string' and street:sub(1, 120) or '',
        coords = GetEntityCoords(GetPlayerPed(src)),
    })
    log('team', ('Notfallknopf ausgelöst (#%d)'):format(data.id), { source = src })
end)

---------------------------------------------------------------------------
-- Kollegen auf der Karte
---------------------------------------------------------------------------

if Config.DutyBlips.enabled then
    CreateThread(function()
        while true do
            Wait(Config.DutyBlips.interval)
            local cops = copsOnDuty()
            if #cops > 0 then
                local list = {}
                for _, cop in ipairs(cops) do
                    local ped = GetPlayerPed(cop)
                    local pd = getPlayer(cop).PlayerData
                    list[#list + 1] = {
                        source = cop,
                        coords = GetEntityCoords(ped),
                        heading = GetEntityHeading(ped),
                        inVehicle = GetVehiclePedIsIn(ped, false) ~= 0,
                        label = ('%s %s'):format(pd.metadata.callsign ~= 'NO CALLSIGN' and (pd.metadata.callsign .. ' |') or '', pd.charinfo.lastname),
                    }
                end
                for _, cop in ipairs(cops) do
                    TriggerClientEvent('ds_police:client:dutyBlips', cop, list)
                end
            end
        end
    end)
end

AddEventHandler('playerDropped', function()
    local src = source
    officerStatus[src] = nil
    lastCall[src] = nil
    local vehicle = dutyVehicles[src]
    if vehicle and DoesEntityExist(vehicle) then DeleteEntity(vehicle) end
    dutyVehicles[src] = nil
    -- Wer gefesselt ausloggt, bleibt es beim nächsten Login nicht (State gehört zur Session).
    -- Combat-Logging wird über die Logs sichtbar:
    if Player(src).state.ds_cuffed then
        log('team', 'Gefesselter Spieler hat die Verbindung getrennt', { fields = { { name = 'Spieler', value = ('%s [%d]'):format(GetPlayerName(src) or '?', src) } } })
    end
end)
