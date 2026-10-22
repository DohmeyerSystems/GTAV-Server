-- Bezahlung für Taxi/Bus. Preis wird auf dem Server berechnet.

local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end

local function taxiDriversOnDuty()
    local count = 0
    for _, id in ipairs(GetPlayers()) do
        local player = exports.qbx_core:GetPlayer(tonumber(id))
        if player and player.PlayerData.job.name == 'taxi' and player.PlayerData.job.onduty then count = count + 1 end
    end
    return count
end

local function priceFor(kind, src, target)
    if kind == 'bus' then return Config.Bus.price end
    local from = GetEntityCoords(GetPlayerPed(src))
    local km = #(from.xy - vec2(target.x, target.y)) / 1000.0
    return math.floor(Config.Taxi.base + km * Config.Taxi.perKm)
end

local function resolveTarget(kind, destination)
    if type(destination) == 'number' then
        local d = Config.Destinations[destination]
        return d and d.coords, d and d.label
    end
    if kind == 'taxi' and Config.Taxi.waypoint and type(destination) == 'table' and tonumber(destination.x) and tonumber(destination.y) then
        return vec3(tonumber(destination.x), tonumber(destination.y), tonumber(destination.z) or 0.0), 'Wegpunkt'
    end
end

lib.callback.register('ds_nahverkehr:server:available', function(src, kind)
    if GetResourceState('ds_einreise') == 'started' and exports.ds_einreise:IsPending(src) then
        return false, 'Erst die Einreise abschließen.'
    end
    if kind == 'taxi' and Config.Taxi.disableWhenDriversOnDuty and taxiDriversOnDuty() > 0 then
        return false, 'Es sind Taxifahrer im Dienst – ruf sie bitte über das Handy.'
    end
    return true
end)

lib.callback.register('ds_nahverkehr:server:quote', function(src, kind, destination)
    local target = resolveTarget(kind, destination)
    if not target then return nil end
    return priceFor(kind, src, target)
end)

lib.callback.register('ds_nahverkehr:server:pay', function(src, kind, destination)
    if kind ~= 'taxi' and kind ~= 'bus' then return false end
    local target, label = resolveTarget(kind, destination)
    if not target then return false, 'Unbekanntes Ziel.' end
    local price = priceFor(kind, src, target)
    local reason = ('%s nach %s'):format(kind == 'taxi' and 'Taxi' or 'Bus', label)
    for _, account in ipairs({ 'cash', 'bank' }) do
        if exports.qbx_core:GetMoney(src, account) >= price and exports.qbx_core:RemoveMoney(src, account, price, reason) then
            return true, price
        end
    end
    return false, ('Nicht genug Geld (%s).'):format(money(price))
end)
