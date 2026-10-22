-- [ds_rucksack] Rucksack im Inventar: öffnet sich beim Inventar (TAB) automatisch rechts daneben;
-- Rechtsklick auf einen Rucksack im Kofferraum/Handschuhfach/Boden/Lager öffnet ihn direkt.

local function aktiv() return GetResourceState('ds_rucksack') == 'started' end

local original = client.openInventory

function client.openInventory(inv, data)
    if inv == nil and not LocalPlayer.state.invOpen and aktiv() then
        return CreateThread(function()
            local ok = lib.callback.await('ds_rucksack:server:mitInventar', false)
            if not ok then original() end
        end)
    end
    return original(inv, data)
end

RegisterNUICallback('dsRucksack', function(data, cb)
    cb(1)
    if not aktiv() or type(data) ~= 'table' then return end
    CreateThread(function()
        lib.callback.await('ds_rucksack:server:oeffnen', false, data.slot, data.inventoryId)
    end)
end)
