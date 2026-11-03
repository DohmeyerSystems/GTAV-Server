--[[
    Anticheat bypasses (FiveGuard)

    Housing moves the camera away from the player (creator points, decorate mode, photo mode,
    door camera, IPL preview), hides the ped while doing so, and teleports the player in and
    out of shells/IPLs. Anticheats read those as freecam, noclip, invisibility and teleport.

    Set Config.FiveGuard to your FiveGuard resource name in config/main.lua and this file asks
    the server for temporary FiveGuard permissions around those moments:
      - freecam:  BypassFreecam, BypassNoclip and BypassInvisible while any housing camera
                  created through Utils.CreateCamera is alive.
      - teleport: BypassTeleport for a few seconds before the player is moved far away.
    The server only grants them to players near a house (or with creator permission).

    To use a different anticheat, replace the server side in server/custom/anticheat.lua.
]]

if not Config.FiveGuard then return end

-- Freecam: one grant while at least one housing camera is alive ---------------------------

local activeCameras = {}
local freecamGranted = false

local function currentHouse()
    return EnteredHouse or CurrentHouse
end

local function setFreecam(enabled)
    if freecamGranted == enabled then return end
    freecamGranted = enabled
    TriggerServerEvent('housing:anticheat:freecam', enabled, currentHouse())
end

local function hasActiveCamera()
    return next(activeCameras) ~= nil
end

local createCamera = Utils.CreateCamera
Utils.CreateCamera = function(...)
    -- Ask before the camera moves: FiveGuard checks while it is active.
    setFreecam(true)
    local camera = createCamera(...)
    activeCameras[camera] = true
    return camera
end

local destroyFlyCam = Utils.DestroyFlyCam
Utils.DestroyFlyCam = function(cam, ...)
    destroyFlyCam(cam, ...)
    activeCameras[cam] = nil
    if not hasActiveCamera() then
        setFreecam(false)
    end
end

-- A camera destroyed some other way would otherwise keep the grant until disconnect.
CreateThread(function()
    while true do
        Wait(5000)
        if freecamGranted then
            for cam in pairs(activeCameras) do
                if not DoesCamExist(cam) then
                    activeCameras[cam] = nil
                end
            end
            if not hasActiveCamera() then
                setFreecam(false)
            end
        end
    end
end)

-- Teleport: grant before long-distance moves of the player ped -----------------------------

local TELEPORT_DISTANCE = 50.0 -- shorter moves (sitting, animations) are not teleports
local TELEPORT_GRANT_MS = 10000 -- must match the server's revoke delay
local teleportGrantedUntil = 0

local function requestTeleport()
    if GetGameTimer() < teleportGrantedUntil - 2000 then return end
    local ok, granted = pcall(lib.callback.await, 'housing:anticheat:teleport', false, currentHouse())
    if ok and granted then
        teleportGrantedUntil = GetGameTimer() + TELEPORT_GRANT_MS
    end
end

-- Wraps SetEntityCoords for this resource only, so every housing teleport is covered without
-- touching each call site. Arguments are passed through untouched (some calls use a vector).
local setEntityCoords = SetEntityCoords
SetEntityCoords = function(entity, ...)
    if entity == PlayerPedId() then
        local x, y, z = ...
        if type(x) ~= 'number' and x then
            x, y, z = x.x, x.y, x.z
        end
        if x and #(GetEntityCoords(entity) - vec3(x, y, z)) > TELEPORT_DISTANCE then
            requestTeleport()
        end
    end
    return setEntityCoords(entity, ...)
end

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if freecamGranted then
        TriggerServerEvent('housing:anticheat:freecam', false)
    end
end)
