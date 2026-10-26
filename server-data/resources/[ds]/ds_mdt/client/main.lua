local isOpen = false

-- Diese Server-Callbacks darf die Oberfläche aufrufen (alles weitere wird serverseitig geprüft)
local ALLOWED = {
    getDashboard = true, setStatus = true, setCallsign = true, assignDispatch = true,
    searchPersons = true, getPerson = true, addNote = true, deleteNote = true,
    searchVehicle = true,
    getWarrants = true, createWarrant = true, closeWarrant = true,
    getReports = true, getReport = true, createReport = true,
    applyCharges = true,
}

local function isCopOnDuty()
    local job = exports.qbx_core:GetPlayerData()?.job
    return job ~= nil and job.type == 'leo' and job.onduty == true
end

local function close()
    if not isOpen then return end
    isOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    ClearPedTasks(cache.ped)
end

local function istPolizist()
    local job = exports.qbx_core:GetPlayerData()?.job
    return job ~= nil and job.type == 'leo'
end

---Sitzt der Spieler in einem Einsatzfahrzeug (Fahrzeugcomputer)?
local function imEinsatzfahrzeug()
    local veh = cache.vehicle
    return veh and Config.Fahrzeugklassen[GetVehicleClass(veh)] == true
end

---@param opts? { revier?: boolean, plate?: string } revier = vom Laptop im Revier, plate = Fahrzeugabfrage direkt öffnen
local function open(opts)
    opts = type(opts) == 'table' and opts or {}
    if isOpen or IsPauseMenuActive() then return end
    if Config.NurFahrzeugOderRevier and not opts.revier and not imEinsatzfahrzeug() then
        return lib.notify({ title = 'MDT', description = 'Den Polizei-Computer gibt es im Streifenwagen und am Laptop im Revier.', type = 'error' })
    end
    if not isCopOnDuty() then
        -- Außer Dienst: über das MDT zum Dienst melden
        if not istPolizist() then return end
        if lib.alertDialog({ header = 'Außer Dienst', content = 'Möchtest du dich zum Dienst melden?', centered = true, cancel = true,
            labels = { confirm = 'Zum Dienst melden', cancel = 'Abbrechen' } }) ~= 'confirm' then return end
        if not lib.callback.await('ds_mdt:server:dienst', false, true) then return end
        local bis = GetGameTimer() + 3000
        while not isCopOnDuty() and GetGameTimer() < bis do Wait(100) end
        if not isCopOnDuty() then return end
    end
    local data = lib.callback.await('ds_mdt:server:getDashboard', false)
    if not data then return end
    isOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', data = data, plate = type(opts.plate) == 'string' and opts.plate:sub(1, 8) or nil })
    if not cache.vehicle then
        lib.requestAnimDict('amb@world_human_seat_wall_tablet@female@base')
        TaskPlayAnim(cache.ped, 'amb@world_human_seat_wall_tablet@female@base', 'base', 3.0, 3.0, -1, 49, 0, false, false, false)
    end
end

lib.addKeybind({
    name = 'ds_mdt',
    description = 'Polizei-Computer (MDT) öffnen',
    defaultKey = Config.Key,
    onPressed = function() if isOpen then close() else open() end end,
})

-- vom Laptop im Revier (ds_police) bzw. aus dem Streifenwagen (ds_streife: Kennzeichen direkt abfragen)
AddEventHandler('ds_mdt:client:open', function(opts) open(opts or { revier = true }) end)
exports('Oeffnen', function(opts) open(opts) end)

RegisterNUICallback('close', function(_, cb)
    close()
    cb(true)
end)

RegisterNUICallback('request', function(data, cb)
    if not isOpen or type(data) ~= 'table' or not ALLOWED[data.name] then return cb(nil) end
    local args = type(data.args) == 'table' and data.args or {}
    local result, extra = lib.callback.await('ds_mdt:server:' .. data.name, false, table.unpack(args, 1, 4))
    cb({ result = result, extra = extra })
end)

RegisterNUICallback('dienstEnde', function(_, cb)
    cb(true)
    close()
    lib.callback.await('ds_mdt:server:dienst', false, false)
end)

RegisterNUICallback('waypoint', function(data, cb)
    if data and data.x and data.y then
        SetNewWaypoint(data.x + 0.0, data.y + 0.0)
        lib.notify({ title = 'MDT', description = 'Wegpunkt gesetzt.', type = 'success' })
    end
    cb(true)
end)

-- Bei Dienstende/Logout schließen
RegisterNetEvent('qbx_core:client:playerLoggedOut', close)
RegisterNetEvent('QBCore:Client:SetDuty', function(onDuty) if not onDuty then close() end end)

AddEventHandler('onResourceStop', function(resource)
    if resource == cache.resource and isOpen then SetNuiFocus(false, false) end
end)
