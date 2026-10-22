-- Tanken: Preis wird nur hier berechnet (Menge × Literpreis), der Client meldet nur die gezapfte Menge,
-- begrenzt durch Tankinhalt, Guthaben und die vergangene Zeit.

local zapfen = {} -- source -> laufender Tankvorgang

local function getPlayer(src) return exports.qbx_core:GetPlayer(src) end
local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end

local function log(message, src)
    if GetResourceState('ds_logs') == 'started' then exports.ds_logs:Log('fahrzeug', message, { source = src }) end
end

local function vehicleFromNet(netId)
    if type(netId) ~= 'number' then return end
    local veh = NetworkGetEntityFromNetworkId(netId)
    if veh ~= 0 and DoesEntityExist(veh) and GetEntityType(veh) == 2 then return veh end
end

lib.callback.register('ds_tankstelle:server:start', function(src, netId, sortKey, klasse, zahlung, art)
    local player = getPlayer(src)
    local veh = vehicleFromNet(netId)
    local sorte = Config.Sorten[sortKey]
    if not player or not veh or not sorte or (zahlung ~= 'bar' and zahlung ~= 'karte') then return false end
    if #(GetEntityCoords(veh) - GetEntityCoords(GetPlayerPed(src))) > 6.0 then return false, 'Das Fahrzeug steht zu weit weg.' end
    if art ~= 'benzin' and art ~= 'diesel' and art ~= 'strom' then return false end
    if (sorte.art == 'strom') ~= (art == 'strom') then
        return false, art == 'strom' and 'Das ist ein Elektroauto – nutze die Ladesäule (Schnellladen).' or 'Das Fahrzeug hat keinen Ladeanschluss.'
    end

    local tank = art == 'strom' and Config.Akku or math.max(10, math.min(400, Config.Tank[tonumber(klasse) or 1] or 55))
    if tank <= 0 then return false, 'Dieses Fahrzeug kann man nicht tanken.' end
    local fuel = tonumber(Entity(veh).state.fuel) or 50.0
    local guthaben = player.Functions.GetMoney(zahlung == 'bar' and 'cash' or 'bank')
    local max = math.min((100 - fuel) / 100 * tank, guthaben / sorte.preis)
    if (100 - fuel) / 100 * tank < 0.5 then return false, 'Der Tank ist voll.' end
    if max < 0.5 then return false, zahlung == 'bar' and 'Du hast nicht genug Bargeld dabei.' or 'Dein Konto ist nicht gedeckt.' end

    zapfen[src] = { veh = veh, sorte = sortKey, art = art, zahlung = zahlung, tank = tank, max = max, start = os.time() }
    return true, { max = max, preis = sorte.preis, einheit = sorte.einheit, label = sorte.label, tank = tank, fuel = fuel }
end)

lib.callback.register('ds_tankstelle:server:ende', function(src, menge)
    local z = zapfen[src]
    zapfen[src] = nil
    if not z or not DoesEntityExist(z.veh) then return false end
    local sorte = Config.Sorten[z.sorte]
    local rate = Config.Rate[sorte.einheit] or 0.6
    menge = math.max(0, math.min(tonumber(menge) or 0, z.max, (os.time() - z.start + 2) * rate))
    if menge < 0.05 then return true, 0, 0 end

    local preis = math.ceil(menge * sorte.preis)
    local player = getPlayer(src)
    if not player or not player.Functions.RemoveMoney(z.zahlung == 'bar' and 'cash' or 'bank', preis, ('Tankstelle: %.2f %s %s'):format(menge, sorte.einheit, sorte.label)) then
        return false, 'Bezahlung fehlgeschlagen.'
    end

    local state = Entity(z.veh).state
    local fuel = tonumber(state.fuel) or 50.0
    state:set('fuel', math.min(100.0, fuel + menge / z.tank * 100), true)

    -- Benzin in Diesel (oder umgekehrt) – der Motor nimmt Schaden, bis der Tank abgepumpt ist
    if sorte.art ~= 'strom' and sorte.art ~= z.art then
        state:set('ds_fehlbetankung', true, true)
        log(('Fehlbetankung: %s in ein %s-Fahrzeug (%s)'):format(sorte.label, z.art, GetVehicleNumberPlateText(z.veh)), src)
    end
    log(('Getankt: %.1f %s %s für %s (%s)'):format(menge, sorte.einheit, sorte.label, money(preis), z.zahlung), src)
    return true, preis, menge
end)

AddEventHandler('playerDropped', function() zapfen[source] = nil end)

---Für den Mechaniker: Tank nach Fehlbetankung abpumpen
exports('TankAbpumpen', function(veh)
    if not veh or not DoesEntityExist(veh) then return end
    local state = Entity(veh).state
    state:set('ds_fehlbetankung', nil, true)
    state:set('fuel', 0.0, true)
end)
