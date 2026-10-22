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

local function open()
    if isOpen or not isCopOnDuty() or IsPauseMenuActive() then return end
    local data = lib.callback.await('ds_mdt:server:getDashboard', false)
    if not data then return end
    isOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', data = data })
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

RegisterNetEvent('ds_mdt:client:open', open) -- vom Laptop im Revier (ds_police)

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
