local STATE_LABELS = { [0] = 'Unterwegs', [1] = 'In der Garage', [2] = 'Abgeschleppt' }
local pendingOffers = {} -- Käufer-source -> true

local function log(category, message, opts)
    if GetResourceState('ds_logs') == 'started' then
        exports.ds_logs:Log(category, message, opts)
    else
        print(('[%s] %s'):format(category, message))
    end
end

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_halterwechsel` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `vehicle_id` int(11) NOT NULL,
            `plate` varchar(15) NOT NULL,
            `von` varchar(50) NOT NULL,
            `an` varchar(50) NOT NULL,
            `preis` int(11) NOT NULL DEFAULT 0,
            `datum` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`),
            KEY `plate` (`plate`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
end)

local function formatMoney(amount)
    return ('$%s'):format(lib.math.groupdigits(amount, '.'))
end

local function charName(player)
    local c = player.PlayerData.charinfo
    return ('%s %s'):format(c.firstname, c.lastname)
end

local function modelLabel(modelName)
    local v = exports.qbx_core:GetVehiclesByName()[modelName]
    if not v then return modelName end
    return (v.brand and v.brand ~= '') and ('%s %s'):format(v.brand, v.name) or v.name
end

local function nearOffice(src)
    return #(GetEntityCoords(GetPlayerPed(src)) - Config.Office.clerk.coords.xyz) <= Config.Office.radius
end

---Eigenes Fahrzeug laden (prüft Besitz)
local function getOwnedVehicle(src, vehicleId)
    local player = exports.qbx_core:GetPlayer(src)
    vehicleId = tonumber(vehicleId)
    if not player or not vehicleId then return nil end
    return exports.qbx_vehicles:GetPlayerVehicle(vehicleId, { citizenid = player.PlayerData.citizenid }), player
end

local function payFee(src, amount, reason)
    if amount <= 0 then return true end
    if exports.qbx_core:GetMoney(src, 'bank') < amount then return false end
    return exports.qbx_core:RemoveMoney(src, 'bank', amount, reason)
end

---------------------------------------------------------------------------
-- Übersicht
---------------------------------------------------------------------------

lib.callback.register('ds_zulassung:server:getVehicles', function(src)
    local player = exports.qbx_core:GetPlayer(src)
    if not player or not nearOffice(src) then return nil end
    local list = {}
    for _, v in ipairs(exports.qbx_vehicles:GetPlayerVehicles({ citizenid = player.PlayerData.citizenid })) do
        list[#list + 1] = {
            id = v.id,
            label = modelLabel(v.modelName),
            plate = v.props and v.props.plate or '?',
            state = STATE_LABELS[v.state] or '?',
            inGarage = v.state == 1,
        }
    end
    table.sort(list, function(a, b) return a.label < b.label end)
    return list, Config.Fees
end)

---------------------------------------------------------------------------
-- Wunschkennzeichen
---------------------------------------------------------------------------

---@return string? plate, string? err
local function validatePlate(value)
    if type(value) ~= 'string' then return nil, 'Ungültiges Kennzeichen.' end
    local plate = value:upper():gsub('^%s+', ''):gsub('%s+$', ''):gsub('%s+', ' ')
    if #plate < Config.PlateMin or #plate > Config.PlateMax then
        return nil, ('Kennzeichen muss %d–%d Zeichen haben.'):format(Config.PlateMin, Config.PlateMax)
    end
    if not plate:match('^[A-Z0-9 ]+$') then return nil, 'Nur Buchstaben A–Z, Ziffern und Leerzeichen.' end
    local compact = plate:gsub(' ', '')
    for _, blocked in ipairs(Config.BlockedPlates) do
        if compact:find(blocked, 1, true) then return nil, 'Dieses Kennzeichen ist nicht erlaubt.' end
    end
    return plate
end

lib.callback.register('ds_zulassung:server:changePlate', function(src, vehicleId, wish)
    if not nearOffice(src) then return false, 'Du bist nicht an der Zulassungsstelle.' end
    local vehicle, player = getOwnedVehicle(src, vehicleId)
    if not vehicle then return false, 'Fahrzeug nicht gefunden.' end
    if vehicle.state ~= 1 then return false, 'Das Fahrzeug muss in einer Garage stehen.' end

    local plate, err = validatePlate(wish)
    if not plate then return false, err end
    local oldPlate = vehicle.props.plate
    if exports.ds_vehiclekeys:NormalizePlate(oldPlate) == plate then return false, 'Das ist bereits das aktuelle Kennzeichen.' end
    if exports.qbx_vehicles:DoesPlayerVehiclePlateExist(plate) then return false, 'Dieses Kennzeichen ist bereits vergeben.' end

    if not payFee(src, Config.Fees.wunschkennzeichen, ('Wunschkennzeichen %s'):format(plate)) then
        return false, ('Nicht genug Geld (%s).'):format(formatMoney(Config.Fees.wunschkennzeichen))
    end

    local props = vehicle.props
    props.plate = plate
    local ok = pcall(MySQL.update.await, 'UPDATE player_vehicles SET plate = ?, mods = ? WHERE id = ? AND citizenid = ?',
        { plate, json.encode(props), vehicle.id, player.PlayerData.citizenid })
    if not ok then
        exports.qbx_core:AddMoney(src, 'bank', Config.Fees.wunschkennzeichen, 'Erstattung Wunschkennzeichen')
        return false, 'Kennzeichen konnte nicht gespeichert werden (schon vergeben?).'
    end

    -- Alte Schlüssel passen nicht mehr (neues Schloss), neuer Schlüssel für den Halter
    exports.ds_vehiclekeys:RemoveKeyItems(src, oldPlate)
    exports.ds_vehiclekeys:GiveKeyItem(src, plate, modelLabel(vehicle.modelName))

    log('fahrzeug', ('Wunschkennzeichen: %s → %s (%s)'):format(oldPlate, plate, modelLabel(vehicle.modelName)), { source = src })
    return true, plate
end)

---------------------------------------------------------------------------
-- Nachschlüssel
---------------------------------------------------------------------------

lib.callback.register('ds_zulassung:server:copyKey', function(src, vehicleId)
    if not nearOffice(src) then return false, 'Du bist nicht an der Zulassungsstelle.' end
    local vehicle = getOwnedVehicle(src, vehicleId)
    if not vehicle then return false, 'Fahrzeug nicht gefunden.' end
    if not payFee(src, Config.Fees.nachschluessel, ('Nachschlüssel %s'):format(vehicle.props.plate)) then
        return false, ('Nicht genug Geld (%s).'):format(formatMoney(Config.Fees.nachschluessel))
    end
    if not exports.ds_vehiclekeys:GiveKeyItem(src, vehicle.props.plate, modelLabel(vehicle.modelName)) then
        exports.qbx_core:AddMoney(src, 'bank', Config.Fees.nachschluessel, 'Erstattung Nachschlüssel')
        return false, 'Kein Platz im Inventar.'
    end
    log('fahrzeug', ('Nachschlüssel angefertigt (%s)'):format(vehicle.props.plate), { source = src })
    return true
end)

---------------------------------------------------------------------------
-- Halterwechsel (Privatverkauf)
---------------------------------------------------------------------------

lib.callback.register('ds_zulassung:server:transfer', function(src, vehicleId, targetId, price)
    targetId = tonumber(targetId)
    price = math.floor(tonumber(price) or -1)
    if not nearOffice(src) then return false, 'Du bist nicht an der Zulassungsstelle.' end
    if not targetId or targetId == src or not exports.qbx_core:GetPlayer(targetId) then return false, 'Käufer nicht gefunden.' end
    if not nearOffice(targetId) then return false, 'Der Käufer muss mit an den Schalter kommen.' end
    if price < 0 or price > 50000000 then return false, 'Ungültiger Preis.' end
    if pendingOffers[targetId] then return false, 'Der Käufer hat schon ein offenes Angebot.' end

    local vehicle, seller = getOwnedVehicle(src, vehicleId)
    if not vehicle then return false, 'Fahrzeug nicht gefunden.' end
    local buyer = exports.qbx_core:GetPlayer(targetId)
    local plate = vehicle.props.plate
    local label = modelLabel(vehicle.modelName)
    local total = price + Config.Fees.halterwechsel

    pendingOffers[targetId] = true
    local accepted = lib.callback.await('ds_zulassung:client:offer', targetId, {
        seller = charName(seller), label = label, plate = plate, price = price, fee = Config.Fees.halterwechsel,
    })
    pendingOffers[targetId] = nil
    if not accepted then return false, 'Der Käufer hat abgelehnt.' end

    -- Besitz erneut prüfen (Fahrzeug könnte inzwischen verkauft sein)
    if not getOwnedVehicle(src, vehicleId) then return false, 'Fahrzeug gehört dir nicht mehr.' end
    if exports.qbx_core:GetMoney(targetId, 'bank') < total then return false, 'Der Käufer hat nicht genug Geld.' end
    if not exports.qbx_core:RemoveMoney(targetId, 'bank', total, ('Fahrzeugkauf %s inkl. Ummeldung'):format(plate)) then
        return false, 'Zahlung fehlgeschlagen.'
    end
    if price > 0 then exports.qbx_core:AddMoney(src, 'bank', price, ('Fahrzeugverkauf %s'):format(plate)) end

    exports.qbx_vehicles:SetPlayerVehicleOwner(vehicle.id, buyer.PlayerData.citizenid)
    MySQL.insert.await('INSERT INTO ds_halterwechsel (vehicle_id, plate, von, an, preis) VALUES (?, ?, ?, ?, ?)',
        { vehicle.id, plate, seller.PlayerData.citizenid, buyer.PlayerData.citizenid, price })

    -- Schlüsselübergabe: Verkäufer gibt seine Schlüssel ab, Käufer bekommt einen
    exports.ds_vehiclekeys:RemoveKeyItems(src, plate)
    exports.ds_vehiclekeys:GiveKeyItem(targetId, plate, label)

    lib.notify(targetId, { title = Config.Office.label, description = ('Der %s (%s) ist jetzt auf dich zugelassen.'):format(label, plate), type = 'success' })
    log('fahrzeug', ('Halterwechsel %s (%s) für %s'):format(label, plate, formatMoney(price)), { source = src, target = targetId })
    return true, ('Verkauft an %s für %s.'):format(charName(buyer), formatMoney(price))
end)

---------------------------------------------------------------------------
-- Halterabfrage (für Polizei/MDT und Team)
---------------------------------------------------------------------------

---@param plate string
---@return { citizenid: string, name: string, vehicle: string, plate: string }?
local function getVehicleOwner(plate)
    plate = exports.ds_vehiclekeys:NormalizePlate(plate)
    local row = MySQL.single.await([[
        SELECT pv.citizenid, pv.vehicle, pv.plate, p.charinfo
        FROM player_vehicles pv LEFT JOIN players p ON p.citizenid = pv.citizenid
        WHERE UPPER(TRIM(pv.plate)) = ? LIMIT 1
    ]], { plate })
    if not row then return nil end
    local c = row.charinfo and json.decode(row.charinfo) or {}
    return {
        citizenid = row.citizenid,
        name = c.firstname and ('%s %s'):format(c.firstname, c.lastname) or 'Unbekannt',
        vehicle = modelLabel(row.vehicle),
        plate = row.plate,
    }
end

exports('GetVehicleOwner', getVehicleOwner)

lib.addCommand('halterabfrage', {
    help = 'Halter zu einem Kennzeichen anzeigen (Team)',
    params = { { name = 'kennzeichen', type = 'longString', help = 'Kennzeichen' } },
    restricted = 'group.support',
}, function(src, args)
    local owner = getVehicleOwner(args.kennzeichen)
    local msg = owner and ('%s – %s, Halter: %s (%s)'):format(owner.plate, owner.vehicle, owner.name, owner.citizenid)
        or 'Kein zugelassenes Fahrzeug mit diesem Kennzeichen (NPC-Fahrzeug?).'
    if src == 0 then return print(msg) end
    lib.notify(src, { title = 'Halterabfrage', description = msg, type = owner and 'inform' or 'error', duration = 12000 })
end)

AddEventHandler('playerDropped', function()
    pendingOffers[source] = nil
end)
