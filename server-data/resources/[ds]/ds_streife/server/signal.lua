-- Streife (Server): Sondersignal/Licht als Entity-State ds_signal (alle Clients spielen Töne und Licht danach ab),
-- Suchscheinwerfer-Richtung als ds_spot. Nur der Fahrer eines Einsatzfahrzeugs darf schalten.

local S = Config.Signal
local zaehler = {}

local function drossel(src, max)
    local t = os.time()
    local z = zaehler[src]
    if not z or z.t ~= t then z = { t = t, n = 0 } zaehler[src] = z end
    z.n = z.n + 1
    return z.n <= max
end

local function fahrzeugVon(src, netId, auchBeifahrer)
    netId = tonumber(netId)
    if not netId or not NetworkDoesEntityExistWithNetworkId(netId) then return nil end
    local veh = NetworkGetEntityFromNetworkId(netId)
    if veh == 0 or GetVehicleType(veh) ~= 'automobile' and GetVehicleType(veh) ~= 'bike' then return nil end
    local ped = GetPlayerPed(src)
    if GetPedInVehicleSeat(veh, -1) ~= ped and not (auchBeifahrer and GetPedInVehicleSeat(veh, 0) == ped) then return nil end
    return veh
end

RegisterNetEvent('ds_streife:server:signal', function(netId, d)
    local src = source
    if type(d) ~= 'table' or not drossel(src, 12) then return end
    local veh = fahrzeugVon(src, netId)
    if not veh then return end
    local ton = math.floor(tonumber(d.t) or 0)
    if ton < 0 or ton > #S.toene then ton = 0 end
    local l = d.l == true
    Entity(veh).state:set('ds_signal', {
        l = l, t = l and ton or 0, h = d.h == true,
        td = d.td == true, al = d.al == true, sp = d.sp == true,
    }, true)
end)

RegisterNetEvent('ds_streife:server:spot', function(netId, h, p)
    local src = source
    if not drossel(src, 12) then return end
    local veh = fahrzeugVon(src, netId, true)
    if not veh then return end
    h, p = tonumber(h) or 0.0, tonumber(p) or 0.0
    Entity(veh).state:set('ds_spot', { h = math.floor(((h + 180) % 360 - 180) * 10) / 10, p = math.max(-35.0, math.min(20.0, p)) }, true)
end)

AddEventHandler('playerDropped', function() zaehler[source] = nil end)
