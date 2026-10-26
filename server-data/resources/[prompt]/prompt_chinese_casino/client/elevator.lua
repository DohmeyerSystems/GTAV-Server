-- Elevator teleport logic
-- Handles screen fade, animation, and teleportation between points

local hasOxLib = GetResourceState('ox_lib') == 'started'

-- ============================================
-- Notifications (ox_lib or native fallback)
-- ============================================

local function Notify(msg, type)
    if hasOxLib then
        lib.notify({ description = msg, type = type or 'error', duration = 4000 })
    else
        SetNotificationTextEntry('STRING')
        AddTextComponentString(msg)
        DrawNotification(false, true)
    end
end

-- ============================================
-- Destination logic
-- ============================================

local function GetDestination(currentCoords)
    local points = Config.elevator.points
    local closestIndex = 1
    local closestDist = math.huge

    for i, point in ipairs(points) do
        local dist = #(currentCoords - point.coords)
        if dist < closestDist then
            closestDist = dist
            closestIndex = i
        end
    end

    -- Go to next point (wraps around)
    local destIndex = (closestIndex % #points) + 1
    return points[destIndex]
end

-- ============================================
-- Teleport with screen fade
-- ============================================

local isTeleporting = false

local function DoTeleport(dest)
    if isTeleporting then return end
    isTeleporting = true

    local ped = PlayerPedId()
    local cfg = Config.elevator

    -- Freeze player so they can't move during transition
    FreezeEntityPosition(ped, true)

    if cfg.animation then
        -- Fade to black
        DoScreenFadeOut(cfg.screenFadeDuration)
        while not IsScreenFadedOut() do Wait(10) end
    end

    -- While screen is black: teleport + set heading (camera rotates invisibly)
    SetEntityCoords(ped, dest.coords.x, dest.coords.y, dest.coords.z, false, false, false, false)
    Wait(0) -- one frame for coords to apply
    SetEntityHeading(ped, dest.heading)
    Wait(0) -- one more frame for heading to apply

    if cfg.animation then
        -- Hold black screen briefly — lets the world stream in and heading settle
        Wait(cfg.holdBlackDuration or 600)
        -- Fade back in
        DoScreenFadeIn(cfg.screenFadeDuration)
    end

    FreezeEntityPosition(ped, false)
    isTeleporting = false
end

-- ============================================
-- Interaction handler (called by target wrapper)
-- ============================================

local function OnElevatorInteract()
    if isTeleporting then return end

    CheckElevatorAccess(function(allowed, reason)
        if not allowed then
            Notify(reason or 'Access denied', 'error')
            return
        end

        local dest = GetDestination(GetEntityCoords(PlayerPedId()))
        DoTeleport(dest)
    end)
end

-- ============================================
-- Init: register zones for each elevator point
-- ============================================

CreateThread(function()
    -- Wait for framework + target detection to finish
    Wait(600)

    for i, point in ipairs(Config.elevator.points) do
        AddElevatorZone(i, point, OnElevatorInteract)
    end

    if Config.debug then
        print(('[chinese_casino] Registered %d elevator zones'):format(#Config.elevator.points))
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        RemoveElevatorZones()
    end
end)
