-- [ds_rucksack] Drittes Fenster im Inventar (getragener Rucksack bzw. Rucksack aus Kofferraum/Lager)
-- und Rechtsklick auf einen Rucksack außerhalb des eigenen Inventars.

RegisterNetEvent('ox_inventory:setupZweit', function(data)
    if source == '' then return end
    SendNUIMessage({ action = 'setupZweit', data = data or false })
end)

RegisterNUICallback('dsRucksack', function(data, cb)
    cb(1)
    if GetResourceState('ds_rucksack') ~= 'started' or type(data) ~= 'table' then return end
    CreateThread(function()
        lib.callback.await('ds_rucksack:server:oeffnen', false, data.slot, data.inventoryId)
    end)
end)
