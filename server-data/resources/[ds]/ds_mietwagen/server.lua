-- Mietwagen: Abrechnung komplett auf dem Server.
-- Ablauf: Miete + Kaution zahlen -> Wagen + Schlüssel -> Rückgabe an einer Station oder Abholung nach Ablauf.
-- Bei Rückgabe/Abholung: Kaution - Reparaturkosten - Verspätung = Erstattung aufs Bankkonto.

local rentals = {} -- citizenid -> { id, plate, vehicle, model, label, deposit, ends, warned, overdueWarned }

local function started(resource) return GetResourceState(resource) == 'started' end

local function log(message, opts)
    if started('ds_logs') then exports.ds_logs:Log('fahrzeug', message, opts) else print(('[mietwagen] %s'):format(message)) end
end

local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end

local function notify(src, msg, kind, duration)
    lib.notify(src, { title = 'Mietwagen', description = msg, type = kind or 'inform', duration = duration or 10000 })
end

local function onlineSource(citizenid)
    local player = exports.qbx_core:GetPlayerByCitizenId(citizenid)
    return player and player.PlayerData.source or nil
end

local function nearStation(src, maxDistance)
    local coords = GetEntityCoords(GetPlayerPed(src))
    for index, station in ipairs(Config.Stations) do
        if #(coords - station.ped.coords.xyz) <= (maxDistance or 6.0) then return index, station end
    end
end

local function summary(rental)
    if not rental then return nil end
    return { plate = rental.plate, label = rental.label, deposit = rental.deposit, ends = rental.ends, remaining = rental.ends - os.time() }
end

local function pushState(citizenid)
    local src = onlineSource(citizenid)
    if src then TriggerClientEvent('ds_mietwagen:client:update', src, summary(rentals[citizenid])) end
end

---Bezahlen: erst Bank (Karte), dann Bargeld
local function pay(src, amount, reason)
    for _, kind in ipairs({ 'bank', 'cash' }) do
        if exports.qbx_core:GetMoney(src, kind) >= amount and exports.qbx_core:RemoveMoney(src, kind, amount, reason) then
            return kind
        end
    end
end

local function generatePlate()
    for _ = 1, 50 do
        local plate = ('%s%04d'):format(Config.PlatePrefix, math.random(0, 9999))
        local taken = started('qbx_vehicles') and exports.qbx_vehicles:DoesPlayerVehiclePlateExist(plate)
        for _, r in pairs(rentals) do if r.plate == plate then taken = true end end
        if not taken then return plate end
    end
end

local function freeSpawn(station)
    local vehicles = GetAllVehicles()
    for _, spawn in ipairs(station.spawns) do
        local free = true
        for _, vehicle in ipairs(vehicles) do
            if #(GetEntityCoords(vehicle) - spawn.xyz) < 3.5 then free = false break end
        end
        if free then return spawn end
    end
end

---Schaden als Anteil 0..1 (Karosserie + Motor)
local function damageShare(vehicle)
    local body = math.max(0.0, math.min(1000.0, GetVehicleBodyHealth(vehicle)))
    local engine = math.max(0.0, math.min(1000.0, GetVehicleEngineHealth(vehicle)))
    local share = ((1000.0 - body) + (1000.0 - engine)) / 2000.0
    if share < Config.MinDamage then return 0 end
    return math.min(1.0, share)
end

local function removeKeys(citizenid, plate)
    local src = onlineSource(citizenid)
    if src and started('ds_vehiclekeys') then exports.ds_vehiclekeys:RemoveKeyItems(src, plate) end
end

---Miete abschließen und Kaution verrechnen
---@param reason 'zurueck'|'abgeholt'|'verloren'
local function settle(citizenid, reason)
    local rental = rentals[citizenid]
    if not rental then return end
    rentals[citizenid] = nil

    local vehicle = rental.vehicle
    local exists = vehicle and DoesEntityExist(vehicle)
    local damage = rental.deposit
    if exists then
        damage = math.floor(rental.deposit * damageShare(vehicle))
        DeleteEntity(vehicle)
    end
    local overdue = os.time() - rental.ends
    local late = overdue > 0 and math.ceil(overdue / 600) * Config.LateFeePer10Min or 0
    local refund = math.max(0, rental.deposit - damage - late)
    if not exists then reason = 'verloren' end

    if refund > 0 then exports.qbx_core:AddMoney(citizenid, 'bank', refund, ('Mietwagen %s: Kaution'):format(rental.plate)) end
    removeKeys(citizenid, rental.plate)
    MySQL.update('UPDATE ds_mietwagen SET status = ?, schaden = ?, verspaetung = ?, erstattet = ?, beendet = NOW() WHERE id = ?', {
        reason, math.min(damage, rental.deposit), late, refund, rental.id,
    })

    local src = onlineSource(citizenid)
    if src then
        local title = reason == 'zurueck' and 'Mietwagen zurückgegeben.' or reason == 'abgeholt' and 'Dein Mietwagen wurde abgeholt.' or 'Dein Mietwagen ist verschwunden oder zerstört.'
        local lines = { title, ('Kaution: %s'):format(money(rental.deposit)) }
        if exists and damage > 0 then lines[#lines + 1] = ('Reparatur: -%s'):format(money(damage)) end
        if not exists then lines[#lines + 1] = 'Fahrzeug nicht auffindbar: Kaution einbehalten' end
        if late > 0 then lines[#lines + 1] = ('Verspätung: -%s'):format(money(late)) end
        lines[#lines + 1] = ('Erstattet aufs Konto: %s'):format(money(refund))
        notify(src, table.concat(lines, '\n'), refund == rental.deposit and 'success' or 'warning', 15000)
        TriggerClientEvent('ds_mietwagen:client:update', src, nil)
    end
    log(('Mietwagen %s (%s) beendet: %s – Schaden %s, Verspätung %s, erstattet %s'):format(
        rental.plate, rental.model, reason, money(math.min(damage, rental.deposit)), money(late), money(refund)), { source = src })
end

lib.callback.register('ds_mietwagen:server:info', function(src)
    local player = exports.qbx_core:GetPlayer(src)
    if not player then return nil end
    local klassen = {}
    if GetResourceState('ds_dokumente') == 'started' then
        klassen = exports.ds_dokumente:GetKlassen(src)
    elseif (player.PlayerData.metadata.licences or {}).driver then
        klassen = { B = true }
    end
    return { rental = summary(rentals[player.PlayerData.citizenid]), klassen = klassen }
end)

lib.callback.register('ds_mietwagen:server:rent', function(src, vehicleIndex, durationIndex)
    local player = exports.qbx_core:GetPlayer(src)
    local stationIndex, station = nearStation(src)
    local offer, duration = Config.Vehicles[tonumber(vehicleIndex)], Config.Durations[tonumber(durationIndex)]
    if not player or not station or not offer or not duration then return false, 'Ungültige Anfrage.' end

    local citizenid = player.PlayerData.citizenid
    if rentals[citizenid] then return false, 'Du hast bereits einen Mietwagen. Bitte zuerst zurückgeben.' end
    if offer.klasse then
        local ok = GetResourceState('ds_dokumente') == 'started' and exports.ds_dokumente:HasKlasse(src, offer.klasse)
            or (GetResourceState('ds_dokumente') ~= 'started' and (player.PlayerData.metadata.licences or {}).driver)
        if not ok then return false, ('Für dieses Fahrzeug brauchst du den Führerschein Klasse %s – oder nimm Taxi/Bus.'):format(offer.klasse) end
    end

    local spawn = freeSpawn(station)
    if not spawn then return false, 'Gerade ist kein Stellplatz frei. Bitte kurz warten.' end
    local plate = generatePlate()
    if not plate then return false, 'Kein Kennzeichen verfügbar.' end

    local fee = math.floor(offer.price * duration.factor)
    local total = fee + offer.deposit
    local paidWith = pay(src, total, ('Mietwagen %s (%d Min.) + Kaution'):format(offer.label, duration.minutes))
    if not paidWith then return false, ('Nicht genug Geld: %s nötig (Miete %s + Kaution %s).'):format(money(total), money(fee), money(offer.deposit)) end

    local ok, netId, vehicle = pcall(qbx.spawnVehicle, { model = offer.model, spawnSource = spawn, props = { plate = plate, fuelLevel = 100.0 } })
    if not ok or not netId then
        exports.qbx_core:AddMoney(src, paidWith, total, 'Mietwagen: Erstattung (Bereitstellung fehlgeschlagen)')
        return false, 'Fahrzeug konnte nicht bereitgestellt werden. Geld wurde erstattet.'
    end
    SetEntityOrphanMode(vehicle, 2) -- bleibt bestehen, auch wenn der Mieter die Verbindung trennt
    Entity(vehicle).state:set('ds_mietwagen', true, true)
    Entity(vehicle).state:set('ds_init', true, true) -- nicht wie ein geparktes NPC-Auto zufällig abschließen
    Entity(vehicle).state:set('fuel', 100.0, true)
    if started('ds_vehiclekeys') then
        exports.ds_vehiclekeys:GiveKeyItem(src, plate, ('%s – %s'):format(Config.KeyLabel, offer.label))
        exports.ds_vehiclekeys:SetLockState(vehicle, 'unlock')
    end

    local ends = os.time() + duration.minutes * 60
    local id = MySQL.insert.await('INSERT INTO ds_mietwagen (citizenid, kennzeichen, modell, station, miete, kaution, ende) VALUES (?, ?, ?, ?, ?, ?, FROM_UNIXTIME(?))', {
        citizenid, plate, offer.model, station.label, fee, offer.deposit, ends,
    })
    rentals[citizenid] = { id = id, plate = plate, vehicle = vehicle, model = offer.model, label = offer.label, deposit = offer.deposit, ends = ends }
    pushState(citizenid)
    log(('Mietwagen %s (%s) für %d Min. an %s – Miete %s, Kaution %s'):format(plate, offer.model, duration.minutes, station.label, money(fee), money(offer.deposit)), { source = src })
    return true, { plate = plate, netId = netId, minutes = duration.minutes, fee = fee, deposit = offer.deposit, station = stationIndex }
end)

lib.callback.register('ds_mietwagen:server:extend', function(src, durationIndex)
    local player = exports.qbx_core:GetPlayer(src)
    local duration = Config.Durations[tonumber(durationIndex)]
    if not player or not duration or not nearStation(src) then return false, 'Ungültige Anfrage.' end
    local rental = rentals[player.PlayerData.citizenid]
    if not rental then return false, 'Du hast keinen Mietwagen.' end
    if os.time() > rental.ends then return false, 'Die Mietzeit ist bereits abgelaufen – bitte zurückgeben.' end
    local offer
    for _, v in ipairs(Config.Vehicles) do if v.model == rental.model then offer = v end end
    local fee = math.floor((offer and offer.price or 100) * duration.factor)
    if not pay(src, fee, ('Mietwagen %s: Verlängerung %d Min.'):format(rental.plate, duration.minutes)) then
        return false, ('Nicht genug Geld (%s).'):format(money(fee))
    end
    rental.ends = rental.ends + duration.minutes * 60
    rental.warned = nil
    MySQL.update('UPDATE ds_mietwagen SET ende = FROM_UNIXTIME(?), miete = miete + ? WHERE id = ?', { rental.ends, fee, rental.id })
    pushState(player.PlayerData.citizenid)
    return true, ('Verlängert um %d Min. für %s.'):format(duration.minutes, money(fee))
end)

lib.callback.register('ds_mietwagen:server:return', function(src)
    local player = exports.qbx_core:GetPlayer(src)
    if not player then return false end
    local rental = rentals[player.PlayerData.citizenid]
    if not rental then return false, 'Du hast keinen Mietwagen.' end
    if not DoesEntityExist(rental.vehicle) then
        settle(player.PlayerData.citizenid, 'verloren')
        return true
    end
    local vehicleCoords = GetEntityCoords(rental.vehicle)
    local atStation = false
    for _, station in ipairs(Config.Stations) do
        if #(vehicleCoords - station.dropoff) <= 20.0 or #(vehicleCoords - station.ped.coords.xyz) <= 25.0 then atStation = true end
    end
    if not atStation then return false, 'Der Mietwagen muss an einer Mietstation stehen.' end
    settle(player.PlayerData.citizenid, 'zurueck')
    return true
end)

-- Ablauf überwachen: erinnern, Verspätung, abholen
CreateThread(function()
    while true do
        Wait(15000)
        local now = os.time()
        for citizenid, rental in pairs(rentals) do
            local src = onlineSource(citizenid)
            local remaining = rental.ends - now
            if not DoesEntityExist(rental.vehicle) then
                settle(citizenid, 'verloren')
            elseif remaining <= Config.WarnMinutes * 60 and remaining > 0 and not rental.warned then
                rental.warned = true
                if src then notify(src, ('Deine Mietzeit (%s) endet in %d Minuten. Zurückgeben oder an einer Station verlängern.'):format(rental.plate, math.ceil(remaining / 60)), 'warning', 15000) end
            elseif remaining <= 0 then
                local occupied = false
                for seat = -1, 6 do if GetPedInVehicleSeat(rental.vehicle, seat) ~= 0 then occupied = true end end
                if not occupied or -remaining >= Config.MaxOverdueMinutes * 60 then
                    settle(citizenid, 'abgeholt')
                elseif not rental.overdueWarned then
                    rental.overdueWarned = true
                    if src then notify(src, ('Mietzeit abgelaufen! Pro angefangene 10 Minuten werden %s von der Kaution abgezogen. Sobald der Wagen abgestellt ist, wird er abgeholt.'):format(money(Config.LateFeePer10Min)), 'error', 20000) end
                end
            end
        end
    end
end)

-- Resource-Neustart: Mietwagen entfernen, damit keine verwaisten Fahrzeuge herumstehen
AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, rental in pairs(rentals) do
        if rental.vehicle and DoesEntityExist(rental.vehicle) then DeleteEntity(rental.vehicle) end
    end
end)

-- Für ds_admin / andere Resources
exports('GetRental', function(citizenid) return summary(rentals[citizenid]) end)
exports('EndRental', function(citizenid) settle(citizenid, 'abgeholt') end)
---Miete zu einem Kennzeichen regulär abrechnen (z. B. Admin löscht den Wagen). Gibt true zurück, wenn es ein Mietwagen war.
exports('EndRentalByPlate', function(plate)
    plate = plate and plate:gsub('%s+', '')
    for citizenid, rental in pairs(rentals) do
        if rental.plate == plate then settle(citizenid, 'abgeholt') return true end
    end
    return false
end)

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_mietwagen` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `citizenid` varchar(50) NOT NULL,
            `kennzeichen` varchar(8) NOT NULL,
            `modell` varchar(50) NOT NULL,
            `station` varchar(100) NOT NULL,
            `miete` int(11) NOT NULL DEFAULT 0,
            `kaution` int(11) NOT NULL DEFAULT 0,
            `schaden` int(11) NOT NULL DEFAULT 0,
            `verspaetung` int(11) NOT NULL DEFAULT 0,
            `erstattet` int(11) NOT NULL DEFAULT 0,
            `status` varchar(20) NOT NULL DEFAULT 'aktiv',
            `beginn` timestamp NOT NULL DEFAULT current_timestamp(),
            `ende` timestamp NULL DEFAULT NULL,
            `beendet` timestamp NULL DEFAULT NULL,
            PRIMARY KEY (`id`),
            KEY `citizenid` (`citizenid`),
            KEY `status` (`status`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    -- Nach einem Neustart sind alle Mietwagen weg (nicht Schuld der Spieler): Kaution voll erstatten
    local open = MySQL.query.await("SELECT id, citizenid, kaution FROM ds_mietwagen WHERE status = 'aktiv'") or {}
    for _, row in ipairs(open) do
        exports.qbx_core:AddMoney(row.citizenid, 'bank', row.kaution, 'Mietwagen: Kaution (Serverneustart)')
        MySQL.update.await("UPDATE ds_mietwagen SET status = 'neustart', erstattet = ?, beendet = NOW() WHERE id = ?", { row.kaution, row.id })
    end
    if #open > 0 then print(('[ds_mietwagen] %d offene Mieten nach Neustart erstattet.'):format(#open)) end
end)
