-- Crew-Tablet (Client): Item benutzen → Tablet in der Hand, Oberfläche html/tablet.*; Daten und Rechte prüft der Server.

local offen = false
local prop
local ANIM = 'amb@code_human_in_bus_passenger_idles@female@tablet@base'

local function animStart()
    if cache.vehicle then return end
    if pcall(lib.requestAnimDict, ANIM, 2000) then TaskPlayAnim(cache.ped, ANIM, 'base', 3.0, 3.0, -1, 49, 0, false, false, false) end
    local hash = `prop_cs_tablet`
    if pcall(lib.requestModel, hash, 2000) then
        prop = CreateObject(hash, 0.0, 0.0, 0.0, true, true, false)
        AttachEntityToEntity(prop, cache.ped, GetPedBoneIndex(cache.ped, 60309), 0.03, 0.002, -0.0, 10.0, 160.0, 0.0, true, false, false, false, 2, true)
        SetModelAsNoLongerNeeded(hash)
    end
end

local function animStop()
    if prop and DoesEntityExist(prop) then DeleteEntity(prop) end
    prop = nil
    StopAnimTask(cache.ped, ANIM, 'base', 2.0)
end

local function schliessen()
    if not offen then return end
    offen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ aktion = 'schliessen' })
    animStop()
end

local function laden()
    return lib.callback.await('ds_gangs:server:tablet', false)
end

local function oeffnen()
    if offen then return schliessen() end
    if LocalPlayer.state.dead or LocalPlayer.state.ds_cuffed or IsPauseMenuActive() then return end
    local ok, d = laden()
    if not ok then return Gang.notify(d or 'Das Tablet zeigt nur einen Sperrbildschirm.', 'error') end
    offen = true
    SetNuiFocus(true, true)
    SendNUIMessage({ aktion = 'oeffnen', daten = d })
    animStart()
    CreateThread(function()
        while offen do
            if LocalPlayer.state.dead or LocalPlayer.state.ds_cuffed then schliessen() break end
            Wait(500)
        end
    end)
end

exports('tablet', function() oeffnen() end)

RegisterNUICallback('schliessen', function(_, cb) schliessen() cb(1) end)
RegisterNUICallback('neu', function(_, cb) cb({ laden() }) end)

-- Server-Aktionen (Whitelist)
local AKTION = {
    einladen = 'tabletEinladen', einladungZurueck = 'tabletEinladungZurueck', rang = 'tabletRang', rauswerfen = 'tabletRauswerfen',
    austreten = 'tabletAustreten', ansage = 'tabletAnsage', ansageLoeschen = 'tabletAnsageLoeschen',
}
RegisterNUICallback('call', function(d, cb)
    local name = AKTION[d.name]
    if not name then return cb({ false }) end
    local args = type(d.args) == 'table' and d.args or {}
    cb({ lib.callback.await('ds_gangs:server:' .. name, false, table.unpack(args, 1, #args)) })
end)

-- nächste Person direkt neben mir (für „Person neben mir einladen“)
RegisterNUICallback('nachbar', function(_, cb)
    local p = lib.getClosestPlayer(GetEntityCoords(cache.ped), Config.Tablet.einladenAbstand, false)
    if not p then return cb({ false }) end
    cb({ true, GetPlayerServerId(p), #(GetEntityCoords(cache.ped) - GetEntityCoords(GetPlayerPed(p))) })
end)

RegisterNUICallback('wegpunkt', function(d, cb)
    local x, y = tonumber(d.x), tonumber(d.y)
    if x and y then
        SetNewWaypoint(x + 0.0, y + 0.0)
        Gang.notify(('Wegpunkt gesetzt: %s'):format(tostring(d.name or '')), 'success')
    end
    cb(1)
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then schliessen() end
end)
