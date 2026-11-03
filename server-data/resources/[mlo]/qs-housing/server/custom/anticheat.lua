--[[
    Anticheat bypasses (FiveGuard) - server side of client/custom/anticheat.lua.

    Clients ask for temporary FiveGuard permissions while a housing camera is open or right
    before a long teleport. Those requests come from the client, so they are only granted to
    players with creator permission or standing near a house; anyone else could otherwise
    give themselves freecam/noclip/teleport bypasses by triggering the event.

    To support another anticheat, change grant() below.
]]

local FREECAM_PERMISSIONS = { 'BypassFreecam', 'BypassNoclip', 'BypassInvisible' }
local TELEPORT_GRANT_MS = 10000 -- must match the client
local MAX_HOUSE_DISTANCE = 200.0 -- shells/IPLs are placed close to their house

local freecamPlayers = {} ---@type table<number, boolean>
local teleportTokens = {} ---@type table<number, number>

---@param src number
---@param permission string
---@param allow boolean
local function grant(src, permission, allow)
    local ok, result, errorText = pcall(function()
        return exports[Config.FiveGuard]:SetTempPermission(src, 'Client', permission, allow, false)
    end)
    if not ok or result == false then
        Error('FiveGuard SetTempPermission failed', permission, allow, ok and errorText or result)
    end
end

---@param value any
---@return vector3?
local function toVec3(value)
    if type(value) ~= 'table' and type(value) ~= 'vector3' and type(value) ~= 'vector4' then return nil end
    local ok, x, y, z = pcall(function() return value.x, value.y, value.z end)
    if ok and type(x) == 'number' and type(y) == 'number' and type(z) == 'number' then
        return vec3(x, y, z)
    end
    return nil
end

---@param house string?
---@return vector3[]
local function houseAnchors(house)
    local houseData = house and Config.Houses[house]
    if not houseData then return {} end

    local anchors = {}
    for _, value in pairs(houseData.coords or {}) do
        anchors[#anchors + 1] = toVec3(value)
    end
    local polyZone = houseData.coords and houseData.coords.PolyZone
    if polyZone and polyZone.points and polyZone.points[1] then
        anchors[#anchors + 1] = toVec3(polyZone.points[1])
    end
    if houseData.ipl then
        anchors[#anchors + 1] = toVec3(houseData.ipl.exit)
    end
    return anchors
end

---@param src number
---@param house string?
---@return boolean
local function canBypass(src, house)
    if HasPermission(src) then return true end

    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return false end
    local playerCoords = GetEntityCoords(ped)

    for _, anchor in ipairs(houseAnchors(house)) do
        if #(playerCoords - anchor) <= MAX_HOUSE_DISTANCE then
            return true
        end
    end
    return false
end

---@param src number
---@param enabled boolean
---@param house string?
local function setFreecam(src, enabled, house)
    if enabled then
        if freecamPlayers[src] then return end
        if not canBypass(src, house) then
            Debug('Anticheat', 'Freecam bypass refused', src, house)
            return
        end
        freecamPlayers[src] = true
    else
        if not freecamPlayers[src] then return end
        freecamPlayers[src] = nil
    end

    for _, permission in ipairs(FREECAM_PERMISSIONS) do
        grant(src, permission, enabled)
    end
    Debug('Anticheat', 'Freecam bypass', src, enabled, house)
end

---@param src number
---@param house string?
---@return boolean
local function grantTeleport(src, house)
    if not canBypass(src, house) then
        Debug('Anticheat', 'Teleport bypass refused', src, house)
        return false
    end

    local token = (teleportTokens[src] or 0) + 1
    teleportTokens[src] = token
    grant(src, 'BypassTeleport', true)

    SetTimeout(TELEPORT_GRANT_MS, function()
        if teleportTokens[src] ~= token then return end
        teleportTokens[src] = nil
        if GetPlayerPing(src) > 0 then
            grant(src, 'BypassTeleport', false)
        end
    end)
    return true
end

if not Config.FiveGuard then return end

RegisterNetEvent('housing:anticheat:freecam', function(enabled, house)
    setFreecam(source, enabled == true, type(house) == 'string' and house or nil)
end)

lib.callback.register('housing:anticheat:teleport', function(source, house)
    return grantTeleport(source, type(house) == 'string' and house or nil)
end)

-- Older event names, kept for custom scripts that still trigger them. Same checks apply.
RegisterNetEvent('housing:fiveguard:freecam', function(toggle)
    setFreecam(source, toggle == true, nil)
end)

RegisterNetEvent('qs-housing:enableAntiTeleport', function()
    grantTeleport(source, nil)
end)

RegisterNetEvent('qs-housing:disableAntiTeleport', function()
    local src = source
    teleportTokens[src] = nil
    grant(src, 'BypassTeleport', false)
end)

AddEventHandler('playerDropped', function()
    freecamPlayers[source] = nil
    teleportTokens[source] = nil
end)
