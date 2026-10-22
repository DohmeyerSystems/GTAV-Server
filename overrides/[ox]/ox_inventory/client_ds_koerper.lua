-- [ds_koerper] Körper-Panel im Inventar: Daten von ds_koerper an die Inventar-Oberfläche weiterreichen,
-- Aktionen (ausziehen, anziehen, behandeln) zurückgeben.

local function senden()
    if GetResourceState('ds_koerper') ~= 'started' then
        return SendNUIMessage({ action = 'dsKoerper', data = false })
    end
    local ok, data = pcall(function() return exports.ds_koerper:InventarDaten() end)
    SendNUIMessage({ action = 'dsKoerper', data = ok and data or false })
end

AddStateBagChangeHandler('invOpen', ('player:%s'):format(GetPlayerServerId(PlayerId())), function(_, _, value)
    if value then CreateThread(senden) end
end)

AddEventHandler('ds_koerper:client:inventarRefresh', function()
    if LocalPlayer.state.invOpen then CreateThread(senden) end
end)

RegisterNUICallback('dsKoerper', function(data, cb)
    cb(1)
    TriggerEvent('ds_koerper:client:inventarAktion', data)
end)
