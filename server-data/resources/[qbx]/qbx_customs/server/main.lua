lib.versionCheck('Qbox-project/qbx_customs')
local sharedConfig = require 'config.shared'

---@return number
local function getModPrice(mod, level)
    if mod == 'cosmetic' or mod == 'colors' or mod == 18 then
        return sharedConfig.prices[mod] --[[@as number]]
    else
        return sharedConfig.prices[mod][level]
    end
end

---@param source number
---@param amount number
---@return boolean
local function removeMoney(source, amount)
    local player = exports.qbx_core:GetPlayer(source)
    local cashBalance = player.Functions.GetMoney('cash')
    local bankBalance = player.Functions.GetMoney('bank')

    if cashBalance >= amount then
        player.Functions.RemoveMoney('cash', amount, locale('general.payReason'))
        return true
    elseif bankBalance >= amount then
        player.Functions.RemoveMoney('bank', amount, locale('general.payReason'))
        exports.qbx_core:Notify(source, locale('notifications.success.paid', amount), 'success')
        return true
    end

    return false
end

---[ds_mechaniker] Tuning-Plätze der Werkstätten (GlobalState.ds_tuningzonen) wie im Client hinter die festen Zonen hängen –
---gleiche Reihenfolge, damit der Zonen-Index des Clients stimmt
local STATISCH = #sharedConfig.zones
local function werkstattZonen()
    for i = #sharedConfig.zones, STATISCH + 1, -1 do sharedConfig.zones[i] = nil end
    for _, t in ipairs(GlobalState.ds_tuningzonen or {}) do
        sharedConfig.zones[#sharedConfig.zones + 1] = { job = { 'mechanic' }, hideBlip = true, werkstatt = t.id, points = {} }
    end
end
AddStateBagChangeHandler('ds_tuningzonen', 'global', function() SetTimeout(0, werkstattZonen) end)
CreateThread(werkstattZonen)

---[ds_mechaniker] Job-Beschränkung der Zone auch serverseitig prüfen (nur im Dienst)
local function allowedInZone(source, zone)
    local cfg = sharedConfig.zones[zone]
    if not cfg then return false end
    if not cfg.job then return true end
    local job = exports.qbx_core:GetPlayer(source)?.PlayerData?.job
    if not job or not job.onduty then return false end
    for _, name in ipairs(cfg.job) do
        if job.name == name then
            -- [ds_firmen 6b] in einer Werkstatt, die einem anderen Arbeitgeber gehört, nicht tunen
            if name == 'mechanic' and GetResourceState('ds_mechaniker') == 'started' then return exports.ds_mechaniker:DarfHierArbeiten(source) end
            return true
        end
    end
    return false
end

-- Won't charge money for mods if the player's job is in the list
lib.callback.register('qbx_customs:server:pay', function(source, mod, level)
    local zone = lib.callback.await('qbx_customs:client:zone', source)
    if not allowedInZone(source, zone) then return false end

    for i, v in ipairs(sharedConfig.zones) do
        if i == zone and v.freeMods then
            local playerJob = exports.qbx_core:GetPlayer(source)?.PlayerData?.job?.name
            for _, job in ipairs(v.freeMods) do
                if playerJob == job then
                    return true
                end
            end
        end
    end

    -- [ds_mechaniker] Mechaniker kaufen Tuningteile über das Firmenkonto und stellen dem Kunden eine Rechnung
    local job = exports.qbx_core:GetPlayer(source)?.PlayerData?.job?.name
    local price = getModPrice(mod, level)
    if job == 'mechanic' and GetResourceState('ds_mechaniker') == 'started' then
        -- [ds_firmen 6b] Konto des Arbeitgebers: Stadt (Job-Konto) oder Firma (Journal)
        if price <= 0 then return true end
        if exports.ds_mechaniker:TeileBezahlen(source, price, ('Tuningteil %s Stufe %s'):format(tostring(mod), tostring(level or '-'))) then return true end
        exports.qbx_core:Notify(source, 'Das Firmenkonto reicht für dieses Teil nicht.', 'error')
        return false
    end
    return removeMoney(source, price)
end)

-- Won't charge money for repairs if the player's job is in the list
lib.callback.register('qbx_customs:server:repair', function(source, bodyHealth)
    if true then return false end -- [ds_mechaniker] Reparatur nur über Diagnose/Ersatzteile
    local zone = lib.callback.await('qbx_customs:client:zone', source)

    for i, v in ipairs(sharedConfig.zones) do
        if i == zone and v.freeRepair then
            local playerJob = exports.qbx_core:GetPlayer(source)?.PlayerData?.job?.name
            for _, job in ipairs(v.freeRepair) do
                if playerJob == job then
                    return true
                end
            end
        end
    end

    local price = math.ceil(1000 - bodyHealth)
    return removeMoney(source, price)
end)

local function IsVehicleOwned(plate)
    local result = MySQL.scalar.await('SELECT 1 from player_vehicles WHERE plate = ?', {plate})
    if result then
        return true
    else
        return false
    end
end

--Copied from qb-mechanicjob
RegisterNetEvent('qbx_customs:server:saveVehicleProps', function()
    local src = source --[[@as number]]
    local vehicleProps = lib.callback.await('qbx_customs:client:vehicleProps', src)
    if IsVehicleOwned(vehicleProps.plate) then
        MySQL.update.await('UPDATE player_vehicles SET mods = ? WHERE plate = ?', {json.encode(vehicleProps), vehicleProps.plate})
    end
end)
