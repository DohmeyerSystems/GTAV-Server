local activeMenu = nil
local travelling = false
local frozenPed = nil
local travelOrigin = nil
local promptId = nil

local function Distance(coords, target)
    return math.sqrt((coords.x - target.x)^2 + (coords.y - target.y)^2 + (coords.z - target.z)^2)
end

local function Notify(message)
    BeginTextCommandThefeedPost('STRING')
    AddTextComponentSubstringPlayerName(message)
    EndTextCommandThefeedPostTicker(false, false)
end

local function CanUseElevator(ped)
    return not IsEntityDead(ped) and not IsPedInAnyVehicle(ped, false)
end

local function NearestStop(coords)
    local nearest, nearestDistance = nil, Config.DrawDistance
    for groupIndex, group in ipairs(Config.Elevators) do
        for stopIndex, stop in ipairs(group.stops) do
            local distance = Distance(coords, stop.coords)
            if distance < nearestDistance then
                nearestDistance = distance
                nearest = { group = groupIndex, stop = stopIndex, distance = distance }
            end
        end
    end
    return nearest
end

local function HidePrompt()
    if promptId then
        promptId = nil
        SendNUIMessage({ type = 'prompt', show = false })
    end
end

local function CloseMenu()
    if activeMenu then
        activeMenu = nil
        SetNuiFocus(false, false)
    end
    SendNUIMessage({ type = 'close' })
end

local function OpenMenu()
    if activeMenu or travelling or IsPauseMenuActive() or IsNuiFocused() then return end
    local ped = PlayerPedId()
    local nearest = NearestStop(GetEntityCoords(ped))
    if not nearest or nearest.distance > Config.InteractDistance then return end
    if not CanUseElevator(ped) then return end

    activeMenu = nearest
    local group = Config.Elevators[nearest.group]
    local stops = {}
    for index, stop in ipairs(group.stops) do
        stops[#stops + 1] = { id = index, label = stop.label, badge = stop.badge, current = index == nearest.stop }
    end
    HidePrompt()
    SetNuiFocus(true, true)
    SendNUIMessage({
        type = 'open', brand = Config.Brand, title = group.label, icon = group.icon,
        current = group.stops[nearest.stop].label, stops = stops
    })
end

RegisterCommand('nteam_elevator', OpenMenu, false)
RegisterKeyMapping('nteam_elevator', 'NTeam: Open nearby elevator', 'keyboard', Config.InteractKey)

RegisterNUICallback('ready', function(_, cb)
    -- Resynchronize when NUI finishes loading or reloads.
    CloseMenu()
    promptId = nil
    SendNUIMessage({ type = 'prompt', show = false })
    cb({ ok = true })
end)

RegisterNUICallback('close', function(_, cb)
    CloseMenu()
    cb({ ok = true })
end)

local function Travel(destination)
    local ped = PlayerPedId()
    travelOrigin = { coords = GetEntityCoords(ped), heading = GetEntityHeading(ped) }
    frozenPed = ped
    FreezeEntityPosition(ped, true)
    DoScreenFadeOut(Config.FadeDuration)
    local fadeDeadline = GetGameTimer() + Config.FadeDuration + 1000
    while not IsScreenFadedOut() and GetGameTimer() < fadeDeadline do Wait(0) end

    RequestCollisionAtCoord(destination.x, destination.y, destination.z)
    SetEntityCoordsNoOffset(ped, destination.x, destination.y, destination.z, false, false, true)
    SetEntityHeading(ped, destination.heading or travelOrigin.heading)
    SetEntityVelocity(ped, 0.0, 0.0, 0.0)

    -- Give streaming at least one frame to update after moving before checking collision.
    Wait(0)
    local deadline = GetGameTimer() + Config.CollisionTimeout
    while not HasCollisionLoadedAroundEntity(ped) and GetGameTimer() < deadline do
        RequestCollisionAtCoord(destination.x, destination.y, destination.z)
        Wait(0)
    end

    if not HasCollisionLoadedAroundEntity(ped) then
        local origin = travelOrigin.coords
        RequestCollisionAtCoord(origin.x, origin.y, origin.z)
        SetEntityCoordsNoOffset(ped, origin.x, origin.y, origin.z, false, false, true)
        SetEntityHeading(ped, travelOrigin.heading)
        Notify('The destination could not load. You have been returned to the departure point.')
    end

    FreezeEntityPosition(ped, false)
    frozenPed = nil
    travelOrigin = nil
    DoScreenFadeIn(Config.FadeDuration)
    Wait(Config.FadeDuration)
    travelling = false
end

RegisterNUICallback('travel', function(data, cb)
    if travelling or not activeMenu then
        cb({ ok = false, error = 'Open an elevator menu first.' })
        return
    end
    local ped = PlayerPedId()
    local group = Config.Elevators[activeMenu.group]
    local origin = group.stops[activeMenu.stop]
    if not CanUseElevator(ped) or Distance(GetEntityCoords(ped), origin.coords) > Config.InteractDistance then
        CloseMenu()
        cb({ ok = false, error = 'Move closer to the elevator on foot.' })
        return
    end

    -- Only accept a configured stop in the open elevator; never accept coordinates from NUI.
    local stopId = type(data) == 'table' and data.stop or nil
    if type(stopId) ~= 'number' or stopId ~= stopId or stopId % 1 ~= 0
        or not group.stops[stopId] or stopId == activeMenu.stop then
        cb({ ok = false, error = 'Choose another floor.' })
        return
    end

    local destination = group.stops[stopId].coords
    travelling = true
    HidePrompt()
    CloseMenu()
    cb({ ok = true })
    CreateThread(function() Travel(destination) end)
end)

CreateThread(function()
    while true do
        local delay = 500
        if travelling then
            HidePrompt()
            DisableAllControlActions(0)
            delay = 0
        else
            local ped = PlayerPedId()
            local coords = GetEntityCoords(ped)
            local nearest = NearestStop(coords)
            if activeMenu then
                local origin = Config.Elevators[activeMenu.group].stops[activeMenu.stop].coords
                if not CanUseElevator(ped) or Distance(coords, origin) > Config.InteractDistance or IsPauseMenuActive() then
                    CloseMenu()
                end
            end
            if nearest then
                delay = 0
                local stop = Config.Elevators[nearest.group].stops[nearest.stop]
                local marker = Config.Marker
                if marker.enabled and not activeMenu then
                    DrawMarker(marker.type, stop.coords.x, stop.coords.y, stop.coords.z + 0.15,
                        0.0, 0.0, 0.0, 0.0, 180.0, 0.0, marker.scale, marker.scale, marker.scale,
                        marker.red, marker.green, marker.blue, marker.alpha,
                        false, true, 2, false, nil, nil, false)
                end
                if nearest.distance <= Config.InteractDistance and CanUseElevator(ped)
                    and not activeMenu and not IsPauseMenuActive() and not IsNuiFocused() then
                    local nextPromptId = nearest.group .. ':' .. nearest.stop
                    if promptId ~= nextPromptId then
                        promptId = nextPromptId
                        SendNUIMessage({ type = 'prompt', show = true, key = Config.InteractKey,
                            label = Config.Elevators[nearest.group].label .. ' Elevator' })
                    end
                else
                    HidePrompt()
                end
            else
                HidePrompt()
            end
        end
        Wait(delay)
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    CloseMenu()
    HidePrompt()
    if frozenPed and DoesEntityExist(frozenPed) then
        if travelOrigin then
            local origin = travelOrigin.coords
            SetEntityCoordsNoOffset(frozenPed, origin.x, origin.y, origin.z, false, false, true)
            SetEntityHeading(frozenPed, travelOrigin.heading)
        end
        FreezeEntityPosition(frozenPed, false)
    end
    if travelling then DoScreenFadeIn(0) end
end)
