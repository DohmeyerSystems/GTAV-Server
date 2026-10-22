local rental = nil      -- { plate, label, deposit, ends, remaining } vom Server
local rentalSync = 0    -- GetGameTimer() beim letzten Stand (für die Restzeit)
local peds = {}

local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end

local function remaining()
    if not rental then return 0 end
    return math.max(0, rental.remaining - math.floor((GetGameTimer() - rentalSync) / 1000))
end

local function remainingText()
    local s = remaining()
    if s <= 0 then return 'abgelaufen' end
    return ('%d:%02d Min.'):format(math.floor(s / 60), s % 60)
end

RegisterNetEvent('ds_mietwagen:client:update', function(data)
    rental = data
    rentalSync = GetGameTimer()
end)

local function refresh()
    local info = lib.callback.await('ds_mietwagen:server:info', false)
    if info then
        rental = info.rental
        rentalSync = GetGameTimer()
    end
    return info
end

AddEventHandler('QBCore:Client:OnPlayerLoaded', function() refresh() end)

---------------------------------------------------------------------------
-- Menüs
---------------------------------------------------------------------------

local function chooseDuration(title, priceFor, onSelect)
    local options = {}
    for i, d in ipairs(Config.Durations) do
        options[#options + 1] = {
            title = ('%d Minuten'):format(d.minutes),
            description = priceFor(d),
            icon = 'clock',
            onSelect = function() onSelect(i, d) end,
        }
    end
    lib.registerContext({ id = 'ds_mietwagen_dauer', title = title, menu = 'ds_mietwagen', options = options })
    lib.showContext('ds_mietwagen_dauer')
end

local function rent(index, offer)
    chooseDuration(offer.label, function(d)
        return ('Miete %s + Kaution %s'):format(money(offer.price * d.factor), money(offer.deposit))
    end, function(durationIndex, d)
        local fee = math.floor(offer.price * d.factor)
        local confirm = lib.alertDialog({
            header = ('%s mieten'):format(offer.label),
            content = ('**Mietdauer:** %d Minuten\n\n**Miete:** %s\n\n**Kaution:** %s (zurück bei Rückgabe – abzüglich Reparaturkosten und Verspätung)\n\n**Gesamt jetzt:** %s'):format(
                d.minutes, money(fee), money(offer.deposit), money(fee + offer.deposit)),
            centered = true,
            cancel = true,
            labels = { confirm = 'Mieten', cancel = 'Abbrechen' },
        })
        if confirm ~= 'confirm' then return end
        local ok, result = lib.callback.await('ds_mietwagen:server:rent', false, index, durationIndex)
        if not ok then
            return lib.notify({ title = 'Mietwagen', description = result or 'Fehlgeschlagen.', type = 'error', duration = 10000 })
        end
        lib.notify({
            title = 'Mietwagen',
            description = ('Dein %s steht bereit (Kennzeichen %s). Der Schlüssel ist in deinem Inventar. Rückgabe an jeder Mietstation.'):format(offer.label, result.plate),
            type = 'success', duration = 12000,
        })
        -- Wagen kurz auf der Karte markieren
        CreateThread(function()
            local found, vehicle = pcall(lib.waitFor, function()
                if NetworkDoesEntityExistWithNetworkId(result.netId) then return NetToVeh(result.netId) end
            end, nil, 5000)
            if not found or not vehicle then return end
            local blip = AddBlipForEntity(vehicle)
            SetBlipSprite(blip, 225)
            SetBlipColour(blip, 5)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentSubstringPlayerName('Mietwagen ' .. result.plate)
            EndTextCommandSetBlipName(blip)
            Wait(90000)
            if DoesBlipExist(blip) then RemoveBlip(blip) end
        end)
    end)
end

local function openMenu()
    local info = refresh()
    if not info then return end
    local options = {}
    if rental then
        options[#options + 1] = {
            title = ('Dein Mietwagen: %s (%s)'):format(rental.label, rental.plate),
            description = ('Restzeit: %s · Kaution: %s'):format(remainingText(), money(rental.deposit)),
            icon = 'car', readOnly = true,
        }
        options[#options + 1] = {
            title = 'Mietzeit verlängern', icon = 'clock-rotate-left',
            onSelect = function()
                local offer
                for _, v in ipairs(Config.Vehicles) do if v.label == rental.label then offer = v end end
                chooseDuration('Verlängern', function(d) return money((offer and offer.price or 100) * d.factor) end, function(i)
                    local ok, msg = lib.callback.await('ds_mietwagen:server:extend', false, i)
                    lib.notify({ title = 'Mietwagen', description = msg, type = ok and 'success' or 'error' })
                end)
            end,
        }
        options[#options + 1] = {
            title = 'Mietwagen zurückgeben', description = 'Der Wagen muss an dieser Station stehen.', icon = 'right-to-bracket',
            onSelect = function()
                local ok, msg = lib.callback.await('ds_mietwagen:server:return', false)
                if not ok then lib.notify({ title = 'Mietwagen', description = msg, type = 'error' }) end
            end,
        }
    else
        for i, offer in ipairs(Config.Vehicles) do
            local blocked = offer.klasse and not (info.klassen or {})[offer.klasse]
            options[#options + 1] = {
                title = offer.label,
                description = blocked and ('Nur mit Führerschein Klasse %s'):format(offer.klasse) or ('ab %s / 30 Min. · Kaution %s'):format(money(offer.price), money(offer.deposit)),
                icon = offer.klasse == 'AM' and 'motorcycle' or 'car',
                disabled = blocked,
                onSelect = function() rent(i, offer) end,
            }
        end
        if not next(info.klassen or {}) then
            options[#options + 1] = { title = 'Kein Führerschein?', description = 'Nimm Taxi oder Bus – die Fahrschule ist in Strawberry (Roller: Klasse AM).', icon = 'circle-info', readOnly = true }
        end
    end
    lib.registerContext({ id = 'ds_mietwagen', title = 'Mietwagen', options = options })
    lib.showContext('ds_mietwagen')
end

---------------------------------------------------------------------------
-- Stationen: Mitarbeiter, Blip, Rückgabepunkt
---------------------------------------------------------------------------

for index, station in ipairs(Config.Stations) do
    local blip = AddBlipForCoord(station.ped.coords.x, station.ped.coords.y, station.ped.coords.z)
    SetBlipSprite(blip, Config.Blip.sprite)
    SetBlipColour(blip, Config.Blip.color)
    SetBlipScale(blip, Config.Blip.scale)
    SetBlipAsShortRange(blip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(station.label)
    EndTextCommandSetBlipName(blip)

    lib.points.new({
        coords = station.ped.coords.xyz,
        distance = 60.0,
        onEnter = function()
            local model = lib.requestModel(station.ped.model)
            local c = station.ped.coords
            local ped = CreatePed(4, model, c.x, c.y, c.z - 1.0, c.w, false, true)
            SetModelAsNoLongerNeeded(model)
            FreezeEntityPosition(ped, true)
            SetEntityInvincible(ped, true)
            SetBlockingOfNonTemporaryEvents(ped, true)
            TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_CLIPBOARD', 0, true)
            exports.ox_target:addLocalEntity(ped, {
                { name = 'ds_mietwagen', icon = 'fa-solid fa-car', label = 'Mietwagen', distance = 2.5, onSelect = openMenu },
            })
            peds[index] = ped
        end,
        onExit = function()
            if peds[index] then
                exports.ox_target:removeLocalEntity(peds[index])
                DeleteEntity(peds[index])
                peds[index] = nil
            end
        end,
    })

    -- [E] am Mitarbeiter (zusätzlich zu ox_target)
    local pedHint = false
    lib.points.new({
        coords = station.ped.coords.xyz,
        distance = 2.5,
        nearby = function()
            if cache.vehicle then
                if pedHint then lib.hideTextUI() pedHint = false end
                return
            end
            if not pedHint then lib.showTextUI('[E] Mietwagen', { icon = 'car' }) pedHint = true end
            if IsControlJustReleased(0, 38) then CreateThread(openMenu) end
        end,
        onExit = function() if pedHint then lib.hideTextUI() pedHint = false end end,
    })

    -- Rückgabe direkt aus dem Fahrzeug
    local shown = false
    lib.points.new({
        coords = station.dropoff,
        distance = 12.0,
        nearby = function()
            local vehicle = cache.vehicle
            local inRental = vehicle and cache.seat == -1 and Entity(vehicle).state.ds_mietwagen and rental ~= nil
            if inRental and not shown then
                lib.showTextUI('[E] Mietwagen zurückgeben', { icon = 'car' })
                shown = true
            elseif not inRental and shown then
                lib.hideTextUI()
                shown = false
            end
            if inRental and IsControlJustReleased(0, 38) then
                TaskLeaveVehicle(cache.ped, vehicle, 0)
                Wait(1500)
                local ok, msg = lib.callback.await('ds_mietwagen:server:return', false)
                if not ok then lib.notify({ title = 'Mietwagen', description = msg, type = 'error' }) end
            end
        end,
        onExit = function()
            if shown then lib.hideTextUI() shown = false end
        end,
    })
end

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, ped in pairs(peds) do DeleteEntity(ped) end
end)

CreateThread(function()
    if LocalPlayer.state.isLoggedIn then refresh() end
end)
