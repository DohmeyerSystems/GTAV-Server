--[[
    Prompt Sandy Halloween - Server Script
    Checks which Sandy Shores maps the user owns and sends IPL list to clients

    Supports both NEW mapdata (prompt:mapdata_sendList) and LEGACY mapdata ({mapId}:mapDataExists)
]]

-- Map ID -> Halloween IPL name
-- (sandy_halloween_streets is not listed: it has no owner map and is always loaded)
local HalloweenIPLConfig = {
    ["prompt_sandy_apts"] = "sandy_halloween_apts",
    ["prompt_sandy_church"] = "sandy_halloween_church",
    ["prompt_sandy_cityhall"] = "sandy_halloween_cityhall",
    ["prompt_sandy_compound"] = "sandy_halloween_compound",
    ["prompt_sandy_corner"] = "sandy_halloween_corner",
    ["prompt_sandy_classic_car_dealership"] = "sandy_halloween_dealership",
    ["prompt_sandy_downtown"] = "sandy_halloween_downtown",
    ["prompt_sandy_fire2"] = "sandy_halloween_firedept",
    ["prompt_sandy_hospital2"] = "sandy_halloween_hospital",
    ["prompt_hornys"] = "sandy_halloween_hornys",
    ["sandy_shores_houses_pt1"] = "sandy_halloween_houses",
    ["prompt_sandy_beaches"] = "sandy_halloween_marina",
    ["prompt_sandy_market"] = "sandy_halloween_market",
    ["prompt_sandy_motel"] = "sandy_halloween_motel",
    ["prompt_sandy_roads"] = "sandy_halloween_roads",
    ["prompt_sandy_sheriff"] = "sandy_halloween_sheriff",
    ["prompt_sandy_university"] = "sandy_halloween_university",
}

local Debug = false
local ownedMaps = {}
local checkComplete = false

local resourceName = GetCurrentResourceName()
local returnEventName = "prompt_halloween:mapdata_return_" .. resourceName

-- Try NEW mapdata method (prompt:mapdata_sendList)
local function tryNewMapdata(callback)
    local received = false

    AddEventHandler(returnEventName, function(maps)
        if not received then
            received = true
            callback(true, maps or {})
        end
    end)

    -- Try a few times
    for i = 1, 10 do
        if received then break end
        TriggerEvent("prompt:mapdata_sendList", returnEventName)
        Wait(500)
    end

    if not received then
        callback(false, {})
    end
end

-- Try LEGACY mapdata method ({mapId}:mapDataExists)
local function tryLegacyMapdata(callback)
    local foundMaps = {}

    print("^3[Prompt Sandy Halloween] Trying legacy mapdata method...^7")

    for mapId, iplName in pairs(HalloweenIPLConfig) do
        local exists = false

        TriggerEvent(mapId .. ":mapDataExists", function(result)
            exists = result
        end)

        Wait(100)

        if exists then
            table.insert(foundMaps, mapId)
        end
    end

    callback(#foundMaps > 0, foundMaps)
end

-- Main initialization
CreateThread(function()
    Wait(3000) -- Wait for resources to start

    -- Try new mapdata first
    tryNewMapdata(function(success, maps)
        if success and #maps > 0 then
            -- New mapdata worked
            print("^2[Prompt Sandy Halloween] Connected to mapdata (new method)^7")

            -- Filter to only maps with Halloween content
            for _, mapId in ipairs(maps) do
                if HalloweenIPLConfig[mapId] then
                    table.insert(ownedMaps, mapId)
                end
            end
        else
            -- Try legacy method
            tryLegacyMapdata(function(legacySuccess, legacyMaps)
                if legacySuccess then
                    print("^2[Prompt Sandy Halloween] Connected to mapdata (legacy method)^7")
                    ownedMaps = legacyMaps
                else
                    print("^1[Prompt Sandy Halloween] Warning: No mapdata found. No Halloween IPLs will load.^7")
                end
            end)
        end

        -- Print results
        if #ownedMaps > 0 then
            print("^3[Prompt Sandy Halloween] Maps with Halloween content:^7")
            for _, mapId in ipairs(ownedMaps) do
                print("  ^2[✓] " .. mapId .. " -> " .. HalloweenIPLConfig[mapId] .. "^7")
            end
            print("^2[Prompt Sandy Halloween] " .. #ownedMaps .. " Halloween IPLs will be loaded^7")
        end

        checkComplete = true
    end)
end)

-- Construction variants proven by any player this session (see Config.ConstructionVariants). The first
-- client that finds a construction-only model reports it; the server remembers it until the next restart
-- and turns that IPL off for everyone, so nobody has to find it again. Only configured variant IPLs can
-- be turned off this way.
HalloweenVariantRegistry = { proven = {} }

function HalloweenVariantRegistry.Report(ipl)
    if type(ipl) ~= 'string' or HalloweenVariantRegistry.proven[ipl] then return false end
    for _, v in ipairs(Config.ConstructionVariants or {}) do
        if v.ipl == ipl then
            HalloweenVariantRegistry.proven[ipl] = true
            return true
        end
    end
    return false
end

function HalloweenVariantRegistry.Filter(ipls)
    local out = {}
    for _, ipl in ipairs(ipls) do
        if not HalloweenVariantRegistry.proven[ipl] then out[#out + 1] = ipl end
    end
    return out
end

function HalloweenVariantRegistry.List()
    local out = {}
    for ipl in pairs(HalloweenVariantRegistry.proven) do out[#out + 1] = ipl end
    table.sort(out)
    return out
end

RegisterNetEvent("prompt_halloween:variantProven", function(ipl)
    if not HalloweenVariantRegistry.Report(ipl) then return end
    print(("^3[Prompt Sandy Halloween] %s turned off for everyone until restart: player %s found the construction version of that map^7")
        :format(ipl, tostring(source)))
    TriggerClientEvent("prompt_halloween:blockIPLs", -1, { ipl })
end)

-- Build IPL list based on owned maps
local function getOwnedHalloweenIPLs()
    local ipls = {}

    for _, mapId in ipairs(ownedMaps) do
        local iplName = HalloweenIPLConfig[mapId]
        if iplName then
            table.insert(ipls, iplName)
        end
    end

    return ipls
end

-- Send IPL list to client
RegisterNetEvent("prompt_halloween:requestIPLs", function()
    local source = source

    -- Wait for check to complete
    local timeout = 0
    while not checkComplete and timeout < 15000 do
        Wait(100)
        timeout = timeout + 100
    end

    local blocked = HalloweenVariantRegistry.List()
    if #blocked > 0 then
        TriggerClientEvent("prompt_halloween:blockIPLs", source, blocked) -- before the list, so the client skips them
    end
    local ownedIPLs = HalloweenVariantRegistry.Filter(getOwnedHalloweenIPLs())

    if Debug then
        print("^2[Prompt Halloween] Sending " .. #ownedIPLs .. " IPLs to player " .. source .. "^7")
    end

    TriggerClientEvent("prompt_halloween:loadIPLs", source, ownedIPLs)
end)

-- Debug command (console only)
RegisterCommand("halloween_status", function(source)
    if source ~= 0 then return end

    print("^3=== Prompt Sandy Halloween Status ===^7")
    print("Check complete: " .. tostring(checkComplete))
    print("Maps with Halloween content: " .. #ownedMaps)
    for i, mapId in ipairs(ownedMaps) do
        print("  [" .. i .. "] " .. mapId .. " -> " .. HalloweenIPLConfig[mapId])
    end
    local blocked = HalloweenVariantRegistry.List()
    print("Turned off (construction version found): " .. (#blocked > 0 and table.concat(blocked, ", ") or "none"))
end, true)

print("^2[Prompt Sandy Halloween] Server script loaded^7")
