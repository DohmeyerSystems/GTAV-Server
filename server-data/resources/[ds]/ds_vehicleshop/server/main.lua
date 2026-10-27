local testDrives = {} -- source -> { vehicle, returnCoords }
local pendingOffers = {} -- Käufer-source -> true (eine offene Händler-Anfrage gleichzeitig)

local function log(category, message, opts)
    if GetResourceState('ds_logs') == 'started' then
        exports.ds_logs:Log(category, message, opts)
    else
        print(('[%s] %s'):format(category, message))
    end
end

local function notify(src, msg, kind)
    lib.notify(src, { title = Config.Shop.label, description = msg, type = kind or 'inform', duration = 8000 })
end

local function formatMoney(amount)
    return ('$%s'):format(lib.math.groupdigits(amount, '.'))
end

---------------------------------------------------------------------------
-- Katalog (serverseitig maßgeblich, Preise kommen NIE vom Client)
---------------------------------------------------------------------------

local catalog -- model -> { model, name, brand, price, category }

---Preis nach Rang innerhalb der Kategorie (geometrische Staffel zwischen von/bis)
local function tierPrice(rank, tier)
    local low, high = tier[1], tier[2]
    return math.floor(low * (high / low) ^ rank / 100 + 0.5) * 100
end

local function getCatalog()
    if catalog then return catalog end
    catalog = {}

    -- Verkäufliche Modelle je Kategorie sammeln und nach Qbox-Listenpreis sortieren
    local byCategory = {}
    for model, v in pairs(exports.qbx_core:GetVehiclesByName()) do
        if Config.Categories[v.category] and not Config.ExcludedModels[model] and (v.price or 0) > 0 then
            byCategory[v.category] = byCategory[v.category] or {}
            table.insert(byCategory[v.category], { model = model, data = v })
        end
    end

    for category, list in pairs(byCategory) do
        table.sort(list, function(a, b)
            if a.data.price == b.data.price then return a.model < b.model end
            return a.data.price < b.data.price
        end)
        local tier = Config.PriceTiers[category]
        for i, entry in ipairs(list) do
            local v = entry.data
            local price = Config.PriceOverrides[entry.model]
            if not price then
                price = tier and tierPrice(#list > 1 and (i - 1) / (#list - 1) or 0, tier) or v.price
            end
            catalog[entry.model] = {
                model = entry.model,
                name = v.name,
                brand = v.brand ~= '' and v.brand or nil,
                price = math.floor(price * Config.PriceMultiplier),
                category = category,
            }
        end
    end
    return catalog
end

---Verkaufspreis eines Modells (auch für Abschleppgebühr, Kfz-Steuer usw.)
exports('GetPrice', function(model)
    local entry = getCatalog()[model]
    return entry and entry.price or nil
end)

lib.callback.register('ds_vehicleshop:server:getCatalog', function()
    return getCatalog()
end)

-- Für das Dienst-Tablet (ds_diensttablet): Katalog und Verkaufsbuch
exports('GetCatalog', function() return getCatalog() end)

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_autohaus_verkaeufe` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `modell` varchar(60) NOT NULL,
            `fahrzeug` varchar(100) NOT NULL,
            `kennzeichen` varchar(12) DEFAULT NULL,
            `preis` int(11) NOT NULL,
            `rabatt` int(11) NOT NULL DEFAULT 0,
            `provision` int(11) NOT NULL DEFAULT 0,
            `haendler` varchar(50) DEFAULT NULL,
            `haendler_name` varchar(100) DEFAULT NULL,
            `kunde_name` varchar(100) DEFAULT NULL,
            `zeit` int(11) NOT NULL,
            PRIMARY KEY (`id`),
            KEY `zeit` (`zeit`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
end)

exports('GetVerkaeufe', function(limit)
    return MySQL.query.await('SELECT * FROM ds_autohaus_verkaeufe ORDER BY id DESC LIMIT ?', { math.min(200, tonumber(limit) or 50) }) or {}
end)

local function vehicleLabel(entry)
    return entry.brand and ('%s %s'):format(entry.brand, entry.name) or entry.name
end

local function nearShop(src, radius)
    return #(GetEntityCoords(GetPlayerPed(src)) - Config.Shop.blip.coords) <= (radius or Config.Shop.dealerRadius)
end

local function generatePlate()
    local plate
    repeat
        plate = qbx.generateRandomPlate(Config.PlatePattern)
    until not exports.qbx_vehicles:DoesPlayerVehiclePlateExist(plate)
    return plate
end

local function addSocietyMoney(amount, title, message, issuer)
    if amount <= 0 then return end
    local account = Config.Dealer.job
    if not exports['Renewed-Banking']:GetJobAccount(account) then
        exports['Renewed-Banking']:CreateJobAccount({ name = account, label = Config.Shop.label }, 0)
    end
    exports['Renewed-Banking']:addAccountMoney(account, amount)
    pcall(function()
        exports['Renewed-Banking']:handleTransaction(account, title, amount, message, issuer, Config.Shop.label, 'deposit')
    end)
end

---Fahrzeug anlegen, ausliefern und Schlüssel geben. Geld muss vorher abgebucht sein.
---@param ownerCid? string Halter (Firmenkauf: Inhaber der Firma), sonst der Käufer
---@return string? plate, integer? vehicleId
local function deliverVehicle(buyerSrc, entry, ownerCid)
    local player = exports.qbx_core:GetPlayer(buyerSrc)
    local plate = generatePlate()

    local vehicleId, err = exports.qbx_vehicles:CreatePlayerVehicle({
        model = entry.model,
        citizenid = ownerCid or player.PlayerData.citizenid,
        props = { plate = plate },
    })
    if not vehicleId then
        lib.print.error(('Fahrzeug konnte nicht angelegt werden: %s'):format(err and err.message or '?'))
        return nil
    end

    local ok, netId, vehicle = pcall(qbx.spawnVehicle, {
        model = entry.model,
        spawnSource = Config.Shop.delivery,
        props = { plate = plate },
        warp = GetPlayerPed(buyerSrc),
    })
    if ok and vehicle then
        Entity(vehicle).state:set('vehicleid', vehicleId, false)
        SetVehicleDoorsLocked(vehicle, 1)
    else
        notify(buyerSrc, 'Auslieferung fehlgeschlagen – dein Fahrzeug steht in der Garage.', 'error')
        MySQL.update.await('UPDATE player_vehicles SET state = 1, garage = ? WHERE id = ?', { 'pillboxgarage', vehicleId })
    end

    exports.ds_vehiclekeys:GiveKeyItem(buyerSrc, plate, vehicleLabel(entry))
    -- Neuwagen: Kurzzeitkennzeichen, Versicherung + Zulassung macht der Käufer an der Zulassungsstelle
    if GetResourceState('ds_zulassung') == 'started' then exports.ds_zulassung:Neuwagen(vehicleId) end
    return plate, vehicleId
end

---------------------------------------------------------------------------
-- Kauf beim NPC
---------------------------------------------------------------------------

lib.callback.register('ds_vehicleshop:server:buy', function(src, model)
    local entry = getCatalog()[model]
    local player = exports.qbx_core:GetPlayer(src)
    if not entry or not player then return false, 'Unbekanntes Fahrzeug.' end
    if not nearShop(src, 30.0) then return false, 'Du bist nicht im Autohaus.' end

    if exports.qbx_core:GetMoney(src, 'bank') < entry.price then
        return false, ('Nicht genug Geld auf dem Konto (%s).'):format(formatMoney(entry.price))
    end
    if not exports.qbx_core:RemoveMoney(src, 'bank', entry.price, ('Fahrzeugkauf %s'):format(vehicleLabel(entry))) then
        return false, 'Zahlung fehlgeschlagen.'
    end

    local plate = deliverVehicle(src, entry)
    if not plate then
        exports.qbx_core:AddMoney(src, 'bank', entry.price, 'Erstattung Fahrzeugkauf')
        return false, 'Kauf fehlgeschlagen, Geld wurde erstattet.'
    end

    addSocietyMoney(math.floor(entry.price * Config.NpcSaleToSociety), ('Verkauf %s'):format(plate), vehicleLabel(entry), 'Showroom')
    log('fahrzeug', ('Fahrzeugkauf: %s für %s (%s)'):format(vehicleLabel(entry), formatMoney(entry.price), plate), { source = src })
    return true, plate
end)

---------------------------------------------------------------------------
-- Kauf auf Firmenkosten (ds_firmen: Recht „Fuhrpark verwalten“, Firmenkonto, Tageslimit der Rolle)
---------------------------------------------------------------------------

lib.callback.register('ds_vehicleshop:server:buyFirma', function(src, model, firmaId, key)
    local entry = getCatalog()[model]
    if not entry or not exports.qbx_core:GetPlayer(src) then return false, 'Unbekanntes Fahrzeug.' end
    if not nearShop(src, 30.0) then return false, 'Du bist nicht im Autohaus.' end
    if GetResourceState('ds_firmen') ~= 'started' then return false, 'Das Firmensystem ist nicht erreichbar.' end

    local ok, err, buchung, halter = exports.ds_firmen:FahrzeugKaufBezahlen(src, firmaId, entry.price, vehicleLabel(entry), key)
    if not ok then return false, err or 'Zahlung fehlgeschlagen.' end

    local plate, vehicleId = deliverVehicle(src, entry, halter)
    if not plate then
        exports.ds_firmen:FahrzeugKaufErstatten(firmaId, buchung, entry.price)
        return false, 'Kauf fehlgeschlagen, der Betrag wurde dem Firmenkonto erstattet.'
    end
    exports.ds_firmen:FahrzeugKaufRegistrieren(src, firmaId, vehicleId, plate, entry.model, vehicleLabel(entry))

    addSocietyMoney(math.floor(entry.price * Config.NpcSaleToSociety), ('Verkauf %s'):format(plate), vehicleLabel(entry), 'Showroom (Firmenkunde)')
    log('fahrzeug', ('Firmenfahrzeug: %s für %s (%s, Firma #%s)'):format(vehicleLabel(entry), formatMoney(entry.price), plate, tostring(firmaId)), { source = src })
    return true, plate
end)

---------------------------------------------------------------------------
-- Verkauf durch Händler
---------------------------------------------------------------------------

local function isDealerOnDuty(src)
    local player = exports.qbx_core:GetPlayer(src)
    local job = player and player.PlayerData.job
    return job and job.name == Config.Dealer.job and job.onduty
end

lib.callback.register('ds_vehicleshop:server:dealerSell', function(src, targetId, model, discount)
    targetId = tonumber(targetId)
    discount = math.floor(tonumber(discount) or 0)
    local entry = getCatalog()[model]

    if not isDealerOnDuty(src) then return false, 'Nur Autohändler im Dienst.' end
    if not entry or not targetId or targetId == src or not exports.qbx_core:GetPlayer(targetId) then return false, 'Ungültige Angaben.' end
    if discount < 0 or discount > Config.Dealer.maxDiscount then return false, ('Rabatt max. %d %%.'):format(Config.Dealer.maxDiscount) end
    if not nearShop(src) or not nearShop(targetId) then return false, 'Beide müssen im Autohaus sein.' end
    if #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(GetPlayerPed(targetId))) > 5.0 then return false, 'Kunde ist zu weit weg.' end
    if pendingOffers[targetId] then return false, 'Der Kunde hat schon ein offenes Angebot.' end

    local price = math.floor(entry.price * (100 - discount) / 100)
    local dealer = exports.qbx_core:GetPlayer(src)
    local dealerName = ('%s %s'):format(dealer.PlayerData.charinfo.firstname, dealer.PlayerData.charinfo.lastname)

    pendingOffers[targetId] = true
    local accepted = lib.callback.await('ds_vehicleshop:client:offer', targetId, {
        label = vehicleLabel(entry), price = price, listPrice = entry.price, dealer = dealerName,
    })
    pendingOffers[targetId] = nil

    if not accepted then return false, 'Der Kunde hat abgelehnt.' end
    if exports.qbx_core:GetMoney(targetId, 'bank') < price then return false, 'Der Kunde hat nicht genug Geld.' end
    if not exports.qbx_core:RemoveMoney(targetId, 'bank', price, ('Fahrzeugkauf %s'):format(vehicleLabel(entry))) then
        return false, 'Zahlung fehlgeschlagen.'
    end

    local plate = deliverVehicle(targetId, entry)
    if not plate then
        exports.qbx_core:AddMoney(targetId, 'bank', price, 'Erstattung Fahrzeugkauf')
        return false, 'Auslieferung fehlgeschlagen, Geld erstattet.'
    end

    local commission = math.floor(price * Config.Dealer.commission)
    if commission > 0 then exports.qbx_core:AddMoney(src, 'bank', commission, ('Provision %s'):format(plate)) end
    addSocietyMoney(math.floor((price - commission) * Config.Dealer.toSociety), ('Verkauf %s'):format(plate), vehicleLabel(entry), dealerName)

    local kunde = exports.qbx_core:GetPlayer(targetId)
    MySQL.insert('INSERT INTO ds_autohaus_verkaeufe (modell, fahrzeug, kennzeichen, preis, rabatt, provision, haendler, haendler_name, kunde_name, zeit) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)', {
        entry.model, vehicleLabel(entry), plate, price, discount, commission, dealer.PlayerData.citizenid, dealerName,
        kunde and ('%s %s'):format(kunde.PlayerData.charinfo.firstname, kunde.PlayerData.charinfo.lastname) or '?', os.time(),
    })
    notify(targetId, ('Glückwunsch zu deinem %s! Kennzeichen: %s'):format(vehicleLabel(entry), plate), 'success')
    log('fahrzeug', ('Händlerverkauf: %s für %s (%d %% Rabatt, %s)'):format(vehicleLabel(entry), formatMoney(price), discount, plate), {
        source = src, target = targetId, fields = { { name = 'Provision', value = formatMoney(commission), inline = true } },
    })
    return true, ('Verkauft für %s – Provision %s.'):format(formatMoney(price), formatMoney(commission))
end)

---------------------------------------------------------------------------
-- Probefahrt
---------------------------------------------------------------------------

local function endTestDrive(src, reason)
    local drive = testDrives[src]
    if not drive then return end
    testDrives[src] = nil
    if DoesEntityExist(drive.vehicle) then DeleteEntity(drive.vehicle) end
    if GetPlayerName(src) then
        SetEntityCoords(GetPlayerPed(src), drive.returnCoords.x, drive.returnCoords.y, drive.returnCoords.z, false, false, false, false)
        TriggerClientEvent('ds_vehicleshop:client:testDriveEnded', src, reason)
    end
end

lib.callback.register('ds_vehicleshop:server:testDrive', function(src, model)
    local entry = getCatalog()[model]
    if not entry or testDrives[src] or not nearShop(src, 30.0) then return false end

    local returnCoords = GetEntityCoords(GetPlayerPed(src))
    local ok, _, vehicle = pcall(qbx.spawnVehicle, {
        model = entry.model,
        spawnSource = Config.Shop.testDrive,
        props = { plate = 'PROBE' .. math.random(100, 999) },
        warp = GetPlayerPed(src),
    })
    if not ok or not vehicle then return false end

    testDrives[src] = { vehicle = vehicle, returnCoords = returnCoords }
    exports.ds_vehiclekeys:GiveTempKey(src, GetVehicleNumberPlateText(vehicle))
    SetTimeout(Config.TestDrive.duration * 1000, function() endTestDrive(src, 'Zeit abgelaufen') end)
    return true, Config.TestDrive.duration
end)

RegisterNetEvent('ds_vehicleshop:server:endTestDrive', function()
    endTestDrive(source, 'beendet')
end)

AddEventHandler('playerDropped', function()
    local src = source
    pendingOffers[src] = nil
    local drive = testDrives[src]
    if drive then
        testDrives[src] = nil
        if DoesEntityExist(drive.vehicle) then DeleteEntity(drive.vehicle) end
    end
end)
