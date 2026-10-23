local buildWeatherList = require 'server.weatherbuilder'

local useScheduledWeather = lib.load('config.weather').useScheduledWeather


---@type renewed_weather[]
local weatherList = buildWeatherList()

local overrideWeather = false

-- weatherList executor --
-- [ds_handy] Vorhersage für die Wetter-App: { { weather, ab = Unix-Zeit (0 = jetzt), wind } } für die nächsten ca. 12 Stunden
local letzteVorhersage
local function vorhersage()
    local out, ab = {}, os.time()
    for i = 1, #weatherList do
        local w = weatherList[i]
        out[#out + 1] = { weather = w.weather, ab = i == 1 and 0 or ab - ab % 60, wind = w.windSpeed } -- 0 = jetzt
        ab += (w.time or 0) * 60
        if #out >= 12 or ab - os.time() > 12 * 3600 then break end
    end
    local text = json.encode(out)
    if text ~= letzteVorhersage then
        letzteVorhersage = text
        GlobalState.ds_wettervorhersage = out
    end
end

local function executeCurrentWeather()
    local weather = weatherList[1]

    if weather then
        GlobalState.weather = weather:GetWeatherData()
    end
    vorhersage()

    return weather
end

local function runWeatherList()
    local currentWeather = executeCurrentWeather()

    while not overrideWeather do

        if weatherList[1] then
            currentWeather.time -= 1

            if currentWeather.time <= 0 then
                table.remove(weatherList, 1)
                currentWeather = executeCurrentWeather()
            else
                vorhersage()
            end
        else
            currentWeather = executeCurrentWeather()
        end
        Wait(60000)
    end
end

CreateThread(runWeatherList)

-- Admin related events --
RegisterNetEvent('Renewed-Weather:server:removeWeatherEvent', function(index)
    if IsPlayerAceAllowed(source, 'command.weather') and weatherList[index] then
        table.remove(weatherList, index)
        vorhersage()
    end
end)

lib.callback.register('Renewed-Weathersync:server:setWeatherType', function(source, index, weatherType)
    if IsPlayerAceAllowed(source, 'command.weather') and weatherList[index] then
        local weatherEvent = weatherList[index]

        weatherEvent:SetWeather(weatherType)


        if index == 1 then
            GlobalState.weather = weatherEvent:GetWeatherData()
        end
        vorhersage()

        return weatherType
    end

    return false
end)

lib.callback.register('Renewed-Weathersync:server:setEventTime', function(source, index, eventTime)
    local weatherEvent = weatherList[index]

    if IsPlayerAceAllowed(source, 'command.weather') and weatherEvent then
        weatherEvent:SetEventTime(eventTime)
        vorhersage()

        return eventTime
    end

    return false
end)

lib.addCommand('weather', {
    help = 'View and set the current weather forecast',
    restricted = 'group.admin',
}, function(source)
    TriggerClientEvent('Renewed-Weather:client:viewWeatherInfo', source, weatherList)
end)

lib.addCommand('blackout', {
    help = 'Enable or disable the power blackout',
    restricted = 'group.admin',
}, function()
    GlobalState.blackOut = not GlobalState.blackOut
end)

-- Scheduled restart --
if useScheduledWeather then
    AddEventHandler('txAdmin:events:scheduledRestart', function(eventData)
        local secondsRemaining = eventData.secondsRemaining
        local weather = secondsRemaining == 900 and 'OVERCAST' or secondsRemaining == 600 and 'RAIN' or secondsRemaining == 300 and 'THUNDER'

        if weather then
            overrideWeather = true
            GlobalState.weather = {
                weather = weather,
                time = 9000000
            }
        end
    end)
end