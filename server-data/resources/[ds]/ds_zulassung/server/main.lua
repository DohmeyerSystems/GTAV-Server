local STATE_LABELS = { [0] = 'Unterwegs', [1] = 'In der Garage', [2] = 'Abgeschleppt' }
local pendingOffers = {} -- Käufer-source -> true

---Mail ins Handy-Postfach (ds_handy), kommt auch offline an
local function mail(citizenid, von, betreff, text)
    if citizenid and GetResourceState('ds_handy') == 'started' then exports.ds_handy:Mail(citizenid, von, betreff, text) end
end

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
    -- Die Versicherung gehört zum Halter: der Käufer muss selbst eine abschließen
    MySQL.update.await('UPDATE ds_fahrzeugpapiere SET versicherung = NULL WHERE vehicle_id = ?', { vehicle.id })
    MySQL.insert.await('INSERT INTO ds_halterwechsel (vehicle_id, plate, von, an, preis) VALUES (?, ?, ?, ?, ?)',
        { vehicle.id, plate, seller.PlayerData.citizenid, buyer.PlayerData.citizenid, price })

    -- Schlüsselübergabe: Verkäufer gibt seine Schlüssel ab, Käufer bekommt einen
    exports.ds_vehiclekeys:RemoveKeyItems(src, plate)
    exports.ds_vehiclekeys:GiveKeyItem(targetId, plate, label)

    lib.notify(targetId, { title = Config.Office.label, description = ('Der %s (%s) gehört jetzt dir. Schließe hier am Schalter eine Versicherung ab – ohne Versicherung darfst du nicht fahren.'):format(label, plate), type = 'success', duration = 12000 })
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
        SELECT pv.id, pv.citizenid, pv.vehicle, pv.plate, p.charinfo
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
        papiere = row.id and PapiereInfo and PapiereInfo(row.id) or nil,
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


---------------------------------------------------------------------------
-- Fahrzeugpapiere: Zulassung, Versicherung, HU
---------------------------------------------------------------------------

local TARIFE = {}
for _, t in ipairs(Config.Versicherung.tarife) do TARIFE[t.key] = t end

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_fahrzeugpapiere` (
            `vehicle_id` int(11) NOT NULL,
            `zugelassen` tinyint(1) NOT NULL DEFAULT 0,
            `versicherung` varchar(20) DEFAULT NULL,
            `versicherung_bezahlt` timestamp NULL DEFAULT NULL,
            `hu_bis` timestamp NULL DEFAULT NULL,
            `kurzzeit_bis` timestamp NULL DEFAULT NULL,
            PRIMARY KEY (`vehicle_id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
end)

local function vehicleValue(model)
    if GetResourceState('ds_vehicleshop') == 'started' then
        local price = exports.ds_vehicleshop:GetPrice(model)
        if price then return price end
    end
    local v = exports.qbx_core:GetVehiclesByName()[model]
    return v and v.price or 0
end

local function beitrag(tarifKey, model)
    local t = TARIFE[tarifKey]
    return t and math.max(t.min, math.floor(vehicleValue(model) * t.rate)) or 0
end

---Papiere laden; Fahrzeuge von vor diesem System gelten als zugelassen, haftpflichtversichert, HU frisch
local function papiere(vehicleId)
    local row = MySQL.single.await([[
        SELECT zugelassen, versicherung, UNIX_TIMESTAMP(hu_bis) AS hu_bis, UNIX_TIMESTAMP(kurzzeit_bis) AS kurzzeit_bis
        FROM ds_fahrzeugpapiere WHERE vehicle_id = ?
    ]], { vehicleId })
    if row then
        row.zugelassen = row.zugelassen == 1 or row.zugelassen == true
        return row
    end
    MySQL.insert.await([[
        INSERT IGNORE INTO ds_fahrzeugpapiere (vehicle_id, zugelassen, versicherung, versicherung_bezahlt, hu_bis)
        VALUES (?, 1, 'haftpflicht', NOW(), NOW() + INTERVAL ? DAY)
    ]], { vehicleId, Config.HU.gueltigTage })
    return { zugelassen = true, versicherung = 'haftpflicht', hu_bis = os.time() + Config.HU.gueltigTage * 86400 }
end

local function datum(ts) return ts and os.date('%d.%m.%Y', math.floor(ts)) or '–' end

---Lesbarer Status (für Spieler, Polizei, MDT)
local function papiereInfo(p)
    local now = os.time()
    return {
        zugelassen = p.zugelassen,
        kurzzeit = not p.zugelassen and p.kurzzeit_bis and p.kurzzeit_bis > now and datum(p.kurzzeit_bis) or nil,
        versicherung = p.versicherung and TARIFE[p.versicherung] and TARIFE[p.versicherung].label or nil,
        hu = datum(p.hu_bis),
        huGueltig = p.hu_bis ~= nil and p.hu_bis > now,
    }
end

-- Neuwagen vom Autohaus: nicht zugelassen, Kurzzeitkennzeichen, HU für Neuwagen
exports('Neuwagen', function(vehicleId)
    MySQL.insert.await([[
        INSERT INTO ds_fahrzeugpapiere (vehicle_id, zugelassen, versicherung, hu_bis, kurzzeit_bis)
        VALUES (?, 0, NULL, NOW() + INTERVAL ? DAY, NOW() + INTERVAL ? DAY)
        ON DUPLICATE KEY UPDATE zugelassen = 0, versicherung = NULL, hu_bis = VALUES(hu_bis), kurzzeit_bis = VALUES(kurzzeit_bis)
    ]], { vehicleId, Config.HU.neuwagenTage, Config.Zulassung.kurzzeitTage })
end)

-- HU bestanden (ds_mechaniker)
exports('SetHU', function(vehicleId)
    papiere(vehicleId)
    MySQL.update.await('UPDATE ds_fahrzeugpapiere SET hu_bis = NOW() + INTERVAL ? DAY WHERE vehicle_id = ?', { Config.HU.gueltigTage, vehicleId })
    return datum(os.time() + Config.HU.gueltigTage * 86400)
end)

function PapiereInfo(vehicleId) return papiereInfo(papiere(vehicleId)) end
exports('GetPapiere', PapiereInfo)
exports('GetTarif', function(vehicleId) return papiere(vehicleId).versicherung end)
exports('IsZugelassen', function(vehicleId) return papiere(vehicleId).zugelassen end)

lib.callback.register('ds_zulassung:server:papiere', function(src, vehicleId)
    local vehicle = getOwnedVehicle(src, vehicleId)
    if not vehicle or not nearOffice(src) then return nil end
    local tarife = {}
    for _, t in ipairs(Config.Versicherung.tarife) do
        tarife[#tarife + 1] = { key = t.key, label = t.label, leistung = t.leistung, beitrag = beitrag(t.key, vehicle.modelName) }
    end
    local p = papiere(vehicle.id)
    local info = papiereInfo(p)
    info.tarif = p.versicherung
    return info, tarife, Config.Zulassung.gebuehr, Config.Versicherung.intervalDays
end)

lib.callback.register('ds_zulassung:server:versichern', function(src, vehicleId, tarifKey)
    if not nearOffice(src) then return false, 'Du bist nicht an der Zulassungsstelle.' end
    local vehicle = getOwnedVehicle(src, vehicleId)
    local tarif = TARIFE[tarifKey]
    if not vehicle or not tarif then return false, 'Ungültige Anfrage.' end
    local p = papiere(vehicle.id)
    if p.versicherung == tarifKey then return false, 'Diesen Tarif hast du schon.' end
    local preis = beitrag(tarifKey, vehicle.modelName)
    if not payFee(src, preis, ('Kfz-Versicherung %s (%s)'):format(tarif.label, vehicle.props.plate)) then
        return false, ('Nicht genug Geld für den ersten Beitrag (%s).'):format(formatMoney(preis))
    end
    MySQL.update.await('UPDATE ds_fahrzeugpapiere SET versicherung = ?, versicherung_bezahlt = NOW() WHERE vehicle_id = ?', { tarifKey, vehicle.id })
    log('fahrzeug', ('Versicherung %s für %s abgeschlossen (%s je %d Tage)'):format(tarif.label, vehicle.props.plate, formatMoney(preis), Config.Versicherung.intervalDays), { source = src })
    return true, ('%s abgeschlossen. Beitrag %s alle %d Tage vom Bankkonto.'):format(tarif.label, formatMoney(preis), Config.Versicherung.intervalDays)
end)

lib.callback.register('ds_zulassung:server:kuendigen', function(src, vehicleId)
    if not nearOffice(src) then return false end
    local vehicle = getOwnedVehicle(src, vehicleId)
    if not vehicle then return false, 'Fahrzeug nicht gefunden.' end
    if papiere(vehicle.id).zugelassen then return false, 'Ein zugelassenes Fahrzeug muss versichert sein. Erst abmelden.' end
    MySQL.update.await('UPDATE ds_fahrzeugpapiere SET versicherung = NULL WHERE vehicle_id = ?', { vehicle.id })
    return true, 'Versicherung gekündigt.'
end)

lib.callback.register('ds_zulassung:server:zulassen', function(src, vehicleId)
    if not nearOffice(src) then return false, 'Du bist nicht an der Zulassungsstelle.' end
    local vehicle = getOwnedVehicle(src, vehicleId)
    if not vehicle then return false, 'Fahrzeug nicht gefunden.' end
    local p = papiere(vehicle.id)
    if p.zugelassen then return false, 'Das Fahrzeug ist bereits zugelassen.' end
    if not p.versicherung then return false, 'Ohne Versicherung keine Zulassung – schließe zuerst eine Versicherung ab (eVB).' end
    if not (p.hu_bis and p.hu_bis > os.time()) then return false, 'Die HU ist abgelaufen – erst zur Hauptuntersuchung (Werkstatt oder Prüfstelle in LS Customs).' end
    if not payFee(src, Config.Zulassung.gebuehr, ('Zulassung %s'):format(vehicle.props.plate)) then
        return false, ('Nicht genug Geld (%s).'):format(formatMoney(Config.Zulassung.gebuehr))
    end
    MySQL.update.await('UPDATE ds_fahrzeugpapiere SET zugelassen = 1, kurzzeit_bis = NULL WHERE vehicle_id = ?', { vehicle.id })
    log('fahrzeug', ('Fahrzeug zugelassen: %s'):format(vehicle.props.plate), { source = src })
    return true, ('%s ist zugelassen. Fahrzeugschein und Kennzeichen sind gültig.'):format(vehicle.props.plate)
end)

lib.callback.register('ds_zulassung:server:abmelden', function(src, vehicleId)
    if not nearOffice(src) then return false end
    local vehicle = getOwnedVehicle(src, vehicleId)
    if not vehicle then return false, 'Fahrzeug nicht gefunden.' end
    MySQL.update.await('UPDATE ds_fahrzeugpapiere SET zugelassen = 0, kurzzeit_bis = NULL WHERE vehicle_id = ?', { vehicle.id })
    log('fahrzeug', ('Fahrzeug abgemeldet: %s'):format(vehicle.props.plate), { source = src })
    return true, 'Abgemeldet. Keine Kfz-Steuer mehr – fahren darfst du damit aber nicht. Versicherung kannst du jetzt kündigen.'
end)

-- Polizei: Papiere am Fahrzeug prüfen
lib.callback.register('ds_zulassung:server:kontrolle', function(src, netId)
    if GetResourceState('ds_police') ~= 'started' or not exports.ds_police:IsCop(src) then return nil end
    local veh = NetworkGetEntityFromNetworkId(netId or 0)
    if veh == 0 or not DoesEntityExist(veh) or #(GetEntityCoords(veh) - GetEntityCoords(GetPlayerPed(src))) > 6.0 then return nil end
    local plate = GetVehicleNumberPlateText(veh)
    local owner = getVehicleOwner(plate)
    return { plate = plate, owner = owner }
end)

-- Versicherungsbeiträge einziehen (auch offline, außer Inaktive)
local function beitraegeEinziehen()
    local V = Config.Versicherung
    local due = MySQL.query.await([[
        SELECT f.vehicle_id, f.versicherung, pv.citizenid, pv.vehicle, pv.plate,
               (p.last_logged_out IS NOT NULL AND p.last_logged_out < NOW() - INTERVAL ? DAY) AS inaktiv
        FROM ds_fahrzeugpapiere f
        JOIN player_vehicles pv ON pv.id = f.vehicle_id
        JOIN players p ON p.citizenid = pv.citizenid
        WHERE f.versicherung IS NOT NULL AND (f.versicherung_bezahlt IS NULL OR f.versicherung_bezahlt <= NOW() - INTERVAL ? DAY)
    ]], { V.inactiveDays, V.intervalDays }) or {}
    for _, row in ipairs(due) do
        local online = exports.qbx_core:GetPlayerByCitizenId(row.citizenid)
        if tonumber(row.inaktiv) == 1 and not online then
            MySQL.update.await('UPDATE ds_fahrzeugpapiere SET versicherung_bezahlt = NOW() WHERE vehicle_id = ?', { row.vehicle_id })
        else
            local preis = beitrag(row.versicherung, row.vehicle)
            local plate = qbx.string.trim(row.plate)
            local paid = exports.qbx_core:GetMoney(row.citizenid, 'bank') ~= nil
                and (exports.qbx_core:GetMoney(row.citizenid, 'bank') or 0) >= preis
                and exports.qbx_core:RemoveMoney(row.citizenid, 'bank', preis, ('Kfz-Versicherung (%s)'):format(plate))
            if paid then
                MySQL.update.await('UPDATE ds_fahrzeugpapiere SET versicherung_bezahlt = NOW() WHERE vehicle_id = ?', { row.vehicle_id })
            else
                MySQL.update.await('UPDATE ds_fahrzeugpapiere SET versicherung = NULL WHERE vehicle_id = ?', { row.vehicle_id })
                log('fahrzeug', ('Versicherung für %s wegen Nichtzahlung gekündigt'):format(plate))
            end
            mail(row.citizenid, 'Los Santos Versicherung', paid and ('Beitragsrechnung %s'):format(plate) or ('Kündigung Kfz-Versicherung %s'):format(plate),
                paid and ('Sehr geehrte Kundin, sehr geehrter Kunde,\n\nfür Ihr Fahrzeug %s haben wir den Beitrag von %s von Ihrem Konto abgebucht.\n\nIhr Versicherungsschutz besteht weiter.\n\nMit freundlichen Grüßen\nLos Santos Versicherung'):format(plate, formatMoney(preis))
                    or ('Sehr geehrte Kundin, sehr geehrter Kunde,\n\nder Beitrag von %s für Ihr Fahrzeug %s konnte nicht abgebucht werden. Der Versicherungsvertrag ist damit beendet – ohne Versicherung darf das Fahrzeug nicht bewegt werden.\n\nEinen neuen Vertrag schließen Sie bei der Zulassungsstelle ab.\n\nMit freundlichen Grüßen\nLos Santos Versicherung'):format(formatMoney(preis), plate))
            if online then
                lib.notify(online.PlayerData.source, {
                    title = 'Kfz-Versicherung', duration = 12000, type = paid and 'inform' or 'error',
                    description = paid and ('Beitrag für %s abgebucht: %s.'):format(plate, formatMoney(preis))
                        or ('Beitrag für %s konnte nicht abgebucht werden – Versicherungsschutz erloschen!'):format(plate),
                })
            end
        end
    end
end

CreateThread(function()
    Wait(90000)
    while true do
        local ok, err = pcall(beitraegeEinziehen)
        if not ok then print(('^1[ds_zulassung] Versicherung: %s^7'):format(err)) end
        Wait(Config.Versicherung.checkMinutes * 60000)
    end
end)

AddEventHandler('playerDropped', function()
    pendingOffers[source] = nil
end)
