-- Arbeitsamt + Schichten. Der Server verwaltet Fahrzeug, Ziele und Lohn; der Client meldet nur,
-- welchen Straßenpunkt er im vorgegebenen Gebiet gewählt hat und wann ein Ziel erledigt ist.

local shifts = {} -- source -> { job, vehicle, trailer, stop, assignedAt, lastStop, count, earned, line, packages, phase, deposit }

local function started(resource) return GetResourceState(resource) == 'started' end
local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end

local function log(message, opts)
    if started('ds_logs') then exports.ds_logs:Log('arbeit', message, opts) else print(('[arbeit] %s'):format(message)) end
end

local function notify(src, msg, kind)
    lib.notify(src, { title = 'Arbeit', description = msg, type = kind or 'inform', duration = 8000 })
end

local function getPlayer(src) return exports.qbx_core:GetPlayer(src) end
local function coordsOf(src) return GetEntityCoords(GetPlayerPed(src)) end
local function near(src, coords, dist) return #(coordsOf(src) - vec3(coords.x, coords.y, coords.z)) <= dist end

-- Ort des Arbeitsamts: ingame per /arbeitsamtsetzen (KVP), sonst Config.Office.npc.coords
local function amtOrt()
    local ok, v = pcall(json.decode, GetResourceKvpString('ort') or '')
    if ok and type(v) == 'table' and v.x then return vec4(v.x, v.y, v.z, v.w or 0.0) end
    return Config.Office.npc.coords
end
do
    local o = amtOrt()
    GlobalState.ds_arbeitsamt_ort = { x = o.x, y = o.y, z = o.z, w = o.w }
end

lib.addCommand('arbeitsamtsetzen', { help = 'Arbeitsamt (NPC) an deine Position stellen, Blick in deine Richtung', restricted = 'group.admin' }, function(src)
    local ped = GetPlayerPed(src)
    local c = GetEntityCoords(ped)
    local o = { x = c.x, y = c.y, z = c.z, w = GetEntityHeading(ped) }
    SetResourceKvp('ort', json.encode(o))
    GlobalState.ds_arbeitsamt_ort = o
    notify(src, 'Arbeitsamt hierher verlegt.', 'success')
    log(('%s verlegt das Arbeitsamt nach %.1f, %.1f, %.1f'):format(GetPlayerName(src), o.x, o.y, o.z), { source = src })
end)

local function hasLicence(player, klasse)
    if not klasse then return true end
    if GetResourceState('ds_dokumente') == 'started' then
        return exports.ds_dokumente:HasKlasse(player.PlayerData.source, klasse)
    end
    return (player.PlayerData.metadata.licences or {}).driver == true
end

local function pay(src, amount, reason)
    amount = math.floor(amount)
    if amount <= 0 then return 0 end
    exports.qbx_core:AddMoney(src, 'bank', amount, reason)
    local shift = shifts[src]
    if shift then shift.earned = shift.earned + amount end
    return amount
end

local function deleteEntity(entity)
    if entity and DoesEntityExist(entity) then DeleteEntity(entity) end
end

local function spawnFree(coords)
    for _, vehicle in ipairs(GetAllVehicles()) do
        if #(GetEntityCoords(vehicle) - coords.xyz) < 4.0 then return false end
    end
    return true
end

local function spawnVehicle(src, model, coords, platePrefix)
    local plate = ('%s%03d'):format(platePrefix, math.random(0, 999)):sub(1, 8)
    local ok, netId, vehicle = pcall(qbx.spawnVehicle, { model = model, spawnSource = coords, props = { plate = plate, fuelLevel = 100.0 } })
    if not ok or not netId then return nil end
    Entity(vehicle).state:set('ds_init', true, true)   -- nicht als NPC-Auto zufällig abschließen
    Entity(vehicle).state:set('fuel', 100.0, true)
    Entity(vehicle).state:set('ds_firmenfahrzeug', true, true)
    SetEntityOrphanMode(vehicle, 2)
    if started('ds_vehiclekeys') then
        exports.ds_vehiclekeys:GiveTempKey(src, plate)
        exports.ds_vehiclekeys:SetLockState(vehicle, 'unlock')
    end
    return vehicle, netId
end

local function endShift(src, refund)
    local shift = shifts[src]
    if not shift then return end
    shifts[src] = nil
    deleteEntity(shift.vehicle)
    deleteEntity(shift.trailer)
    if refund and shift.deposit > 0 then exports.qbx_core:AddMoney(src, 'bank', shift.deposit, 'Kaution Firmenfahrzeug') end
    if getPlayer(src) then exports.qbx_core:SetJobDuty(src, false) end
    TriggerClientEvent('ds_arbeitsamt:client:shiftEnded', src)
    log(('Schicht beendet (%s): %d Ziele, %s verdient'):format(shift.job, shift.count, money(shift.earned)), { source = src })
    return shift
end

---------------------------------------------------------------------------
-- Arbeitsamt
---------------------------------------------------------------------------

lib.callback.register('ds_arbeitsamt:server:office', function(src)
    local player = getPlayer(src)
    if not player then return nil end
    local list = {}
    for name, job in pairs(Config.Jobs) do
        list[#list + 1] = { name = name, label = job.label, icon = job.icon, description = job.description, licenceOk = hasLicence(player, job.klasse), klasse = job.klasse }
    end
    table.sort(list, function(a, b) return a.label < b.label end)
    local job = player.PlayerData.job
    return { current = { name = job.name, label = job.label }, jobs = list }
end)

lib.callback.register('ds_arbeitsamt:server:take', function(src, name)
    local player = getPlayer(src)
    local job = Config.Jobs[name]
    if not player or not job or not near(src, amtOrt(), 6.0) then return false, 'Ungültige Anfrage.' end
    if not hasLicence(player, job.klasse) then return false, ('Für diesen Job brauchst du den Führerschein Klasse %s (Fahrschule in Strawberry).'):format(job.klasse) end
    local current = player.PlayerData.job
    if current.name == name then return false, 'Diesen Job hast du bereits.' end
    if current.type == 'leo' or current.type == 'ems' then return false, 'Als Polizei/Rettungsdienst bitte zuerst bei deiner Dienststelle kündigen.' end
    endShift(src, true)
    local ok, err = exports.qbx_core:SetJob(src, name, 0)
    if ok == false then return false, err and err.message or 'Job konnte nicht vergeben werden.' end
    exports.qbx_core:SetJobDuty(src, false)
    log(('Job angenommen: %s'):format(job.label), { source = src })
    return true, ('Willkommen bei der %s! Dein Depot ist auf der Karte markiert – dort startest du deine Schicht.'):format(job.label)
end)

lib.callback.register('ds_arbeitsamt:server:quit', function(src)
    local player = getPlayer(src)
    if not player or not Config.Jobs[player.PlayerData.job.name] then return false, 'Du hast keinen Job über das Arbeitsamt.' end
    endShift(src, true)
    exports.qbx_core:SetJob(src, 'unemployed', 0)
    log('Job gekündigt', { source = src })
    return true, 'Du hast gekündigt.'
end)

---------------------------------------------------------------------------
-- Schicht
---------------------------------------------------------------------------

lib.callback.register('ds_arbeitsamt:server:startShift', function(src, name)
    local player = getPlayer(src)
    local job = Config.Jobs[name]
    if not player or not job or player.PlayerData.job.name ~= name then return false, 'Das ist nicht dein Job.' end
    if not near(src, job.depot.coords, 8.0) then return false, 'Du bist nicht am Depot.' end
    if shifts[src] then return false, 'Deine Schicht läuft bereits.' end
    if not hasLicence(player, job.klasse) then return false, ('Ohne Führerschein Klasse %s keine Schicht.'):format(job.klasse) end
    if not spawnFree(job.depot.spawn) or (job.depot.trailer and not spawnFree(job.depot.trailer)) then
        return false, 'Der Stellplatz ist belegt. Bitte kurz warten.'
    end
    if not exports.qbx_core:RemoveMoney(src, 'bank', Config.Deposit, 'Kaution Firmenfahrzeug') then
        return false, ('Für das Firmenfahrzeug brauchst du %s Kaution auf dem Konto.'):format(money(Config.Deposit))
    end

    local vehicle, netId = spawnVehicle(src, job.vehicle, job.depot.spawn, job.plate)
    if not vehicle then
        exports.qbx_core:AddMoney(src, 'bank', Config.Deposit, 'Kaution Firmenfahrzeug (Erstattung)')
        return false, 'Fahrzeug konnte nicht bereitgestellt werden.'
    end
    local shift = { job = name, vehicle = vehicle, count = 0, earned = 0, deposit = Config.Deposit, lastStop = job.depot.coords, line = 1 }
    if name == 'paketdienst' then shift.packages = job.packages end
    local trailerNet
    if name == 'trucker' then
        shift.trailer, trailerNet = spawnVehicle(src, job.trailer, job.depot.trailer, 'AUF')
        shift.phase = 'pickup'
    end
    shifts[src] = shift
    exports.qbx_core:SetJobDuty(src, true)
    log(('Schicht gestartet: %s'):format(job.label), { source = src })
    return true, { netId = netId, trailerNetId = trailerNet, packages = shift.packages }
end)

lib.callback.register('ds_arbeitsamt:server:endShift', function(src)
    local shift = shifts[src]
    if not shift then return false, 'Keine Schicht aktiv.' end
    local job = Config.Jobs[shift.job]
    if not near(src, job.depot.coords, 25.0) then return false, 'Schicht beenden geht nur am Depot.' end
    local back = DoesEntityExist(shift.vehicle) and #(GetEntityCoords(shift.vehicle) - job.depot.coords) < 40.0
    endShift(src, back)
    return true, back and ('Schicht beendet. Verdient: %s · Kaution zurück.'):format(money(shift.earned))
        or ('Schicht beendet. Verdient: %s · Fahrzeug nicht am Depot, Kaution einbehalten.'):format(money(shift.earned))
end)

lib.callback.register('ds_arbeitsamt:server:reload', function(src)
    local shift = shifts[src]
    if not shift or shift.job ~= 'paketdienst' then return false end
    local job = Config.Jobs.paketdienst
    if not near(src, job.depot.coords, 25.0) or not DoesEntityExist(shift.vehicle) or #(GetEntityCoords(shift.vehicle) - job.depot.coords) > 40.0 then
        return false, 'Mit dem Transporter zum Depot fahren.'
    end
    shift.packages = job.packages
    return true, shift.packages
end)

-- Nächstes Ziel: Server gibt Gebiet vor (bzw. beim LKW das Depot), Client sucht den Straßenpunkt
lib.callback.register('ds_arbeitsamt:server:nextStop', function(src)
    local shift = shifts[src]
    if not shift then return nil end
    local job = Config.Jobs[shift.job]
    shift.stop = nil

    if shift.job == 'paketdienst' and shift.packages <= 0 then
        return { reload = true, coords = job.depot.coords }
    elseif shift.job == 'trucker' then
        if shift.phase == 'pickup' then return { pickup = true } end
        if shift.phase == 'return' then
            shift.stop = { coords = job.depot.coords, district = 'depot' }
            shift.assignedAt = os.time()
            return { fixed = true, coords = job.depot.coords, label = 'Depot (Rückmeldung)' }
        end
    end

    local key
    if shift.job == 'bus' then
        key = job.line[shift.line]
    else
        repeat key = job.districts[math.random(#job.districts)] until #job.districts == 1 or key ~= shift.lastDistrict
    end
    shift.pendingDistrict = key
    local d = Config.Districts[key]
    local stop = { district = key, label = d.label, coords = d.coords }
    if shift.job == 'garbage' then stop.bags = math.random(job.bags[1], job.bags[2]) end
    shift.pendingBags = stop.bags
    return stop
end)

lib.callback.register('ds_arbeitsamt:server:setStop', function(src, coords)
    local shift = shifts[src]
    if not shift or not shift.pendingDistrict or type(coords) ~= 'table' then return false end
    local point = vec3(tonumber(coords.x) or 0, tonumber(coords.y) or 0, tonumber(coords.z) or 0)
    local district = Config.Districts[shift.pendingDistrict]
    local job = Config.Jobs[shift.job]
    local maxRadius = shift.job == 'bus' and 250.0 or 650.0
    if #(point - district.coords) > maxRadius then return false end
    if #(point - vec3(shift.lastStop.x, shift.lastStop.y, shift.lastStop.z)) < Config.StopMinDistance then return false end
    shift.stop = { coords = point, district = shift.pendingDistrict, bags = shift.pendingBags }
    shift.assignedAt = os.time()
    shift.pendingDistrict = nil
    return true, job.stopRadius
end)

-- LKW: Auflieger angekuppelt -> Lieferziel freigeben
lib.callback.register('ds_arbeitsamt:server:trailerHitched', function(src)
    local shift = shifts[src]
    if not shift or shift.job ~= 'trucker' or shift.phase ~= 'pickup' then return false end
    if not DoesEntityExist(shift.trailer) or #(GetEntityCoords(shift.trailer) - GetEntityCoords(shift.vehicle)) > 15.0 then return false end
    shift.phase = 'deliver'
    return true
end)

lib.callback.register('ds_arbeitsamt:server:completeStop', function(src)
    local shift = shifts[src]
    if not shift or not shift.stop then return false end
    local job = Config.Jobs[shift.job]
    local stop = shift.stop
    if os.time() - (shift.assignedAt or 0) < Config.StopMinSeconds then return false, 'Zu schnell.' end
    if not DoesEntityExist(shift.vehicle) then return false, 'Dein Firmenfahrzeug ist weg.' end
    local playerPos = coordsOf(src)
    local vehiclePos = GetEntityCoords(shift.vehicle)
    if #(playerPos - stop.coords) > (job.stopRadius or 20.0) + 5.0 then return false, 'Du bist nicht am Ziel.' end

    local earned, text = 0, nil
    if shift.job == 'garbage' then
        if #(vehiclePos - playerPos) > job.vehicleRadius then return false, 'Der Müllwagen ist zu weit weg.' end
        earned = pay(src, job.payPerBag * (stop.bags or 1), 'Lohn Müllabfuhr')
    elseif shift.job == 'paketdienst' then
        if #(vehiclePos - playerPos) > job.vehicleRadius then return false, 'Der Transporter ist zu weit weg.' end
        if shift.packages <= 0 then return false, 'Keine Pakete mehr geladen.' end
        shift.packages = shift.packages - 1
        earned = pay(src, job.payPerPackage, 'Lohn Paketdienst')
        text = ('Noch %d Pakete im Wagen.'):format(shift.packages)
    elseif shift.job == 'bus' then
        if GetVehiclePedIsIn(GetPlayerPed(src), false) ~= shift.vehicle then return false, 'Du musst im Bus sitzen.' end
        earned = pay(src, job.payPerStop, 'Lohn Busfahrer')
        if shift.line >= #job.line then
            shift.line = 1
            earned = earned + pay(src, job.lineBonus, 'Bonus Buslinie')
            text = 'Linie komplett – Bonus!'
        else
            shift.line = shift.line + 1
        end
    elseif shift.job == 'trucker' then
        if stop.district == 'depot' then
            if #(vehiclePos - job.depot.coords) > 40.0 then return false, 'Mit dem LKW zum Depot.' end
            if not spawnFree(job.depot.trailer) then return false, 'Der Auflieger-Platz ist belegt – kurz warten.' end
            earned = pay(src, job.returnPay, 'Lohn LKW-Fahrer (Rückfahrt)')
            local trailerNet
            shift.trailer, trailerNet = spawnVehicle(src, job.trailer, job.depot.trailer, 'AUF')
            shift.phase = 'pickup'
            text = 'Neuer Auflieger steht bereit.'
            TriggerClientEvent('ds_arbeitsamt:client:newTrailer', src, trailerNet)
        else
            if not DoesEntityExist(shift.trailer) or #(GetEntityCoords(shift.trailer) - stop.coords) > 40.0 then
                return false, 'Der Auflieger muss mit am Ziel sein.'
            end
            deleteEntity(shift.trailer)
            shift.trailer = nil
            local distance = #(stop.coords - job.depot.coords)
            earned = pay(src, job.payBase + distance * job.payPerMeter, 'Lohn LKW-Fahrer')
            shift.phase = 'return'
            text = 'Ware abgeliefert. Zurück zum Depot im Hafen.'
        end
    end

    shift.count = shift.count + 1
    shift.lastStop = stop.coords
    shift.lastDistrict = stop.district
    shift.stop = nil
    return true, { earned = earned, text = text, total = shift.earned }
end)

AddEventHandler('playerDropped', function()
    endShift(source, true) -- Absturz/Verbindung weg: Kaution nicht verlieren
end)

-- Job geändert (z. B. durch Admin) -> laufende Schicht beenden
AddEventHandler('QBCore:Server:OnJobUpdate', function(src, job)
    local shift = shifts[src]
    if shift and job and job.name ~= shift.job then endShift(src, true) end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for src in pairs(shifts) do endShift(src, true) end
end)
