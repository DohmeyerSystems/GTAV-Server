-- Kfz-Steuer: Jedes Fahrzeug wird alle X Tage mit einem Anteil seines Werts besteuert.
-- Neue Fahrzeuge zahlen erst nach dem ersten vollen Zeitraum. Abgebucht wird vom Bankkonto
-- (auch offline; das Konto darf ins Minus gehen). Einnahmen -> Staatskasse.

local T = Config.VehicleTax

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

local function formatMoney(v) return ('$%s'):format(lib.math.groupdigits(v, '.')) end

local function vehicleValue(model)
    if GetResourceState('ds_vehicleshop') == 'started' then
        local price = exports.ds_vehicleshop:GetPrice(model)
        if price then return price end
    end
    local v = exports.qbx_core:GetVehiclesByName()[model]
    return v and v.price or 0
end

local function taxFor(model)
    return math.max(T.minimum, math.floor(vehicleValue(model) * T.rate))
end

exports('GetVehicleTax', taxFor)

local function depositState(amount, text)
    if amount <= 0 then return end
    if not exports['Renewed-Banking']:GetJobAccount(Config.Account.name) then
        exports['Renewed-Banking']:CreateJobAccount({ name = Config.Account.name, label = Config.Account.label }, 0)
    end
    exports['Renewed-Banking']:addAccountMoney(Config.Account.name, amount)
    pcall(function()
        exports['Renewed-Banking']:handleTransaction(Config.Account.name, 'Kfz-Steuer', amount, text, 'Finanzamt', Config.Account.label, 'deposit')
    end)
end

local running = false

local function collect()
    if running or not T.enabled then return end
    running = true

    -- Neue Fahrzeuge erfassen (erste Zahlung nach einem vollen Zeitraum)
    MySQL.query.await([[
        INSERT INTO ds_kfzsteuer (vehicle_id, last_paid)
        SELECT pv.id, NOW() FROM player_vehicles pv
        LEFT JOIN ds_kfzsteuer t ON t.vehicle_id = pv.id
        WHERE t.vehicle_id IS NULL AND pv.citizenid IS NOT NULL
    ]])

    local due = MySQL.query.await([[
        SELECT pv.id, pv.citizenid, pv.vehicle, pv.plate,
               (p.last_logged_out IS NOT NULL AND p.last_logged_out < NOW() - INTERVAL ? DAY) AS inaktiv
        FROM player_vehicles pv
        JOIN ds_kfzsteuer t ON t.vehicle_id = pv.id
        JOIN players p ON p.citizenid = pv.citizenid
        LEFT JOIN ds_fahrzeugpapiere f ON f.vehicle_id = pv.id
        WHERE t.last_paid <= NOW() - INTERVAL ? DAY AND COALESCE(f.zugelassen, 1) = 1
    ]], { T.inactiveDays, T.intervalDays }) or {}

    local perOwner, ids = {}, {}
    for _, row in ipairs(due) do
        ids[#ids + 1] = row.id
        local online = exports.qbx_core:GetPlayerByCitizenId(row.citizenid) ~= nil
        if online or tonumber(row.inaktiv) ~= 1 then
            local owner = perOwner[row.citizenid] or { total = 0, plates = {} }
            owner.total = owner.total + taxFor(row.vehicle)
            owner.plates[#owner.plates + 1] = qbx.string.trim(row.plate)
            perOwner[row.citizenid] = owner
        end
    end

    local sum, payers = 0, 0
    for citizenid, owner in pairs(perOwner) do
        local reason = ('Kfz-Steuer (%s)'):format(table.concat(owner.plates, ', '))
        if exports.qbx_core:RemoveMoney(citizenid, 'bank', owner.total, reason) then
            sum = sum + owner.total
            payers = payers + 1
            mail(citizenid, 'Finanzamt Los Santos', 'Bescheid über Kraftfahrzeugsteuer',
                ('Sehr geehrte Steuerpflichtige, sehr geehrter Steuerpflichtiger,\n\nfür folgende Fahrzeuge wurde die Kraftfahrzeugsteuer festgesetzt und abgebucht:\n%s\n\nBetrag: %s\n\nMit freundlichen Grüßen\nFinanzamt Los Santos'):format(table.concat(owner.plates, ', '), formatMoney(owner.total)))
            local online = exports.qbx_core:GetPlayerByCitizenId(citizenid)
            if online then
                lib.notify(online.PlayerData.source, {
                    title = 'Finanzamt',
                    description = ('Kfz-Steuer abgebucht: %s für %d Fahrzeug(e).'):format(formatMoney(owner.total), #owner.plates),
                    type = 'inform', duration = 12000,
                })
            end
        end
    end

    -- Zeitraum für alle fälligen Fahrzeuge weiterschalten (auch Inaktive: keine Nachzahlung)
    if #ids > 0 then
        MySQL.update.await(('UPDATE ds_kfzsteuer SET last_paid = NOW() WHERE vehicle_id IN (%s)'):format(table.concat(ids, ',')))
    end

    if sum > 0 then
        depositState(sum, ('%d Halter'):format(payers))
        log('rechnung', ('Kfz-Steuer eingezogen: %s von %d Haltern'):format(formatMoney(sum), payers))
    end
    running = false
end

exports('CollectNow', collect)

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_kfzsteuer` (
            `vehicle_id` int(11) NOT NULL,
            `last_paid` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`vehicle_id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    SetTimeout(60000, function()
        while true do
            local ok, err = pcall(collect)
            if not ok then running = false print(('^1[ds_steuern] Fehler: %s^7'):format(err)) end
            Wait(T.checkMinutes * 60000)
        end
    end)
end)

-- Für ds_admin
exports('IsEnabled', function() return T.enabled end)
exports('SetEnabled', function(value) T.enabled = value == true end)
exports('GetSettings', function()
    return { enabled = T.enabled, rate = T.rate, intervalDays = T.intervalDays, minimum = T.minimum, inactiveDays = T.inactiveDays }
end)
