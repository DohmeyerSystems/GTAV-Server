--[[
    Prompt Sandy Halloween - Client Script
    Loads Halloween IPLs based on which maps the user owns
]]

local Debug = false

-- Currently loaded IPLs
local loadedIPLs = {}

-- Houses fire smoke + glow (part of sandy_halloween_houses)
local fireSmokeCoords = {
    vector3(1449.42419, 3624.03735, 35.6),
    vector3(1443.05762, 3620.265,   35.6),
    vector3(1437.498,   3623.61914, 35.6),
    vector3(1436.34888, 3629.26343, 35.6),
    vector3(1435.21423, 3632.26416, 35.6),
    vector3(1435.039,   3638.65161, 35.6),
    vector3(1443.24854, 3637.40356, 35.6),
    vector3(1448.41211, 3634.61279, 35.6),
    vector3(1449.76587, 3629.01636, 35.6),
    vector3(1450.54,    3626.98438, 35.6),
    vector3(1448.39148, 3622.42065, 40.09708)
}

local lightSources = {
    vector3(1446.5, 3625.5, 36.5),
    vector3(1438.0, 3632.0, 36.5),
    vector3(1435.5, 3636.0, 36.5),
}

local activeParticles = {}
local isRunning = false
local smokeActive = false

-- the glow is only drawn near the burning house (was every frame, everywhere)
local FIRE_CENTER = vector3(1443.0, 3629.0, 36.5)
HalloweenFire = {}
function HalloweenFire.ShouldDrawLight(dist)
    return dist <= 150.0
end

-- the fire model only shows during Config.HousesFire hours (ytyp time flags); smoke and glow follow it
function HalloweenFire.ActiveAt(hour)
    return HalloweenAudio.InHourWindow(hour, Config.HousesFire.From, Config.HousesFire.To)
end

-- Boarded-up doorways (sandy_halloween_houses): the planks are time models like the fire, so they
-- vanish outside the fire hours but their collision stays and blocks both doorways all day.
-- Outside the fire they are hidden completely (model + collision); during the fire they are back.
local PLANK_MODEL = 'darkvanar_halloween_house_fire_planks'
local PLANK_RADIUS = 1.5
HalloweenFire.Planks = {
    vector3(1447.44324, 3623.25586, 37.1372681), -- front door
    vector3(1447.45593, 3623.2605, 36.51118),
    vector3(1447.44324, 3623.25586, 35.895668),
    vector3(1447.41406, 3623.245, 35.2686844),
    vector3(1437.23108, 3639.39, 37.17682),      -- back door
    vector3(1437.26135, 3639.401, 36.5531),
    vector3(1437.19214, 3639.37573, 35.92932),
    vector3(1437.234, 3639.39087, 35.3088226),
}

-- the house's two entrance doors (va_house13_interior_01a.ymap, prompt_sandy_houses_part1):
-- locked while it burns. id = this resource's own door-system name.
HalloweenFire.Doors = {
    { id = 'promptsh_fire_door_front', model = 'va_door_entc_h13_01a', pos = vector3(1446.8339, 3623.171, 36.31519) },
    { id = 'promptsh_fire_door_back',  model = 'va_door_back_h13_01a', pos = vector3(1436.6932, 3639.0571, 36.31519) },
}

local doorsRegistered = false

local function registerDoors()
    if doorsRegistered then return end
    for _, d in ipairs(HalloweenFire.Doors) do
        AddDoorToSystem(GetHashKey(d.id), GetHashKey(d.model), d.pos.x, d.pos.y, d.pos.z, false, false, false)
    end
    doorsRegistered = true
end

-- burning: planks back (with collision), doors shut and locked. Not burning: planks gone, doors free.
local fireState = nil
local function setFireState(burning)
    if fireState == burning then return end
    fireState = burning
    local model = GetHashKey(PLANK_MODEL)
    for _, p in ipairs(HalloweenFire.Planks) do
        if burning then
            RemoveModelHide(p.x, p.y, p.z, PLANK_RADIUS, model, false)
        else
            CreateModelHide(p.x, p.y, p.z, PLANK_RADIUS, model, true)
        end
    end
    registerDoors()
    for _, d in ipairs(HalloweenFire.Doors) do
        local h = GetHashKey(d.id)
        if burning then DoorSystemSetOpenRatio(h, 0.0, false, true) end
        DoorSystemSetDoorState(h, burning and 1 or 0, false, true) -- 1 = locked, 0 = unlocked
    end
end

local function clearFireState()
    if fireState == false then
        local model = GetHashKey(PLANK_MODEL)
        for _, p in ipairs(HalloweenFire.Planks) do RemoveModelHide(p.x, p.y, p.z, PLANK_RADIUS, model, false) end
    end
    if doorsRegistered then
        for _, d in ipairs(HalloweenFire.Doors) do
            local h = GetHashKey(d.id)
            DoorSystemSetDoorState(h, 0, false, true)
            RemoveDoorFromSystem(h)
        end
        doorsRegistered = false
    end
    fireState = nil
end

local function startSmoke()
    if smokeActive then return end
    smokeActive = true

    RequestNamedPtfxAsset("core")
    while not HasNamedPtfxAssetLoaded("core") do
        Wait(10)
    end

    for _, coords in ipairs(fireSmokeCoords) do
        UseParticleFxAssetNextCall("core")
        local handle = StartParticleFxLoopedAtCoord(
            "ent_amb_smoke_foundry",
            coords.x, coords.y, coords.z,
            0.0, 0.0, -15.0,
            0.6, -- keeps the smoke below the roof
            false, false, false, false
        )

        -- Pure white smoke, slightly transparent
        SetParticleFxLoopedColour(handle, 2.5, 2.5, 2.5, false)
        SetParticleFxLoopedAlpha(handle, 0.8)

        table.insert(activeParticles, handle)
    end
end

local function stopSmoke()
    if not smokeActive then return end
    smokeActive = false

    -- not gated on DoesParticleFxLoopedExist: it can report false for an effect that is still
    -- visibly running, which left smoke behind at 03:00 (seller fix, 2026-10-08)
    for _, handle in ipairs(activeParticles) do
        StopParticleFxLooped(handle, true) -- true = kill instantly
    end
    activeParticles = {}
    RemoveNamedPtfxAsset("core")
end

local function startHousesFire()
    if isRunning then return end
    isRunning = true

    -- smoke, boarded doorways and door locks on/off with the clock
    CreateThread(function()
        while isRunning do
            local burning = HalloweenFire.ActiveAt(GetClockHours())
            setFireState(burning)
            if burning then
                startSmoke()
            else
                stopSmoke()
            end
            Wait(2000)
        end
    end)

    -- Red/orange light projected onto the smoke
    CreateThread(function()
        while isRunning do
            if smokeActive and HalloweenFire.ShouldDrawLight(#(GetEntityCoords(PlayerPedId()) - FIRE_CENTER)) then
                Wait(0)
                for _, pos in ipairs(lightSources) do
                    DrawLightWithRange(pos.x, pos.y, pos.z, 255, 65, 10, 7.0, 6.0)
                end
            else
                Wait(1000)
            end
        end
    end)
end

-- Construction variants (Config.ConstructionVariants). One-directional: an IPL is removed only once a
-- construction-only model is proven to exist. Absence proves nothing (it may just not be streamed yet),
-- so it never removes anything. Decided server-wide: the first player who proves a variant reports it,
-- the server turns that IPL off for everyone until restart, and nobody probes it again.
HalloweenVariants = { blocked = {} }

-- Each sector's lod lights live in their own pair of files and switch with the sector, so a map the
-- server does not own shows no distant Halloween glow. The streets have no lit props, so no always-on pair.
HalloweenLights = {}
function HalloweenLights.PairFor(iplName)
    return { 'prompt_' .. iplName .. '_lodlights', 'prompt_' .. iplName .. '_distantlights' }
end

-- pure: the set of variant IPLs whose construction pack is proven installed
function HalloweenVariants.Proven(variants, inCdimage)
    local out = {}
    for _, v in ipairs(variants or {}) do
        for _, model in ipairs(v.markers or {}) do
            if inCdimage(model) then out[v.ipl] = true; break end
        end
    end
    return out
end

local function hasModel(model) return IsModelInCdimage(GetHashKey(model)) end

-- fromServer: the server already knows (it told us), so don't report it back
local function blockIPL(iplName, fromServer)
    if HalloweenVariants.blocked[iplName] then return end
    HalloweenVariants.blocked[iplName] = true
    if IsIplActive(iplName) then RemoveIpl(iplName) end
    for _, lights in ipairs(HalloweenLights.PairFor(iplName)) do
        if IsIplActive(lights) then RemoveIpl(lights) end
    end
    for i = #loadedIPLs, 1, -1 do
        if loadedIPLs[i] == iplName then table.remove(loadedIPLs, i) end
    end
    if not fromServer then
        TriggerServerEvent("prompt_halloween:variantProven", iplName)
    end
    print(("^3[Prompt Halloween] %s skipped: the construction version of that map is installed^7"):format(iplName))
end
HalloweenVariants.Block = blockIPL

RegisterNetEvent("prompt_halloween:blockIPLs", function(list)
    for _, ipl in ipairs(list or {}) do blockIPL(ipl, true) end
end)

-- Watch every 2 s until each variant is either removed or the session ends - a construction pack's
-- models can register late, and this catches them whenever they do. A handful of hash lookups per tick.
CreateThread(function()
    local variants = Config.ConstructionVariants or {}
    if #variants == 0 then return end
    while true do
        local open = {} -- only variants nobody (here or on the server) has settled yet
        for _, v in ipairs(variants) do
            if not HalloweenVariants.blocked[v.ipl] then open[#open + 1] = v end
        end
        if #open == 0 then return end
        for ipl in pairs(HalloweenVariants.Proven(open, hasModel)) do blockIPL(ipl) end
        Wait(2000)
    end
end)

-- Request and load an IPL
local function loadIPL(iplName)
    if HalloweenVariants.blocked[iplName] then return end
    RequestIpl(iplName)
    for _, lights in ipairs(HalloweenLights.PairFor(iplName)) do RequestIpl(lights) end
    table.insert(loadedIPLs, iplName)
    if Debug then
        print("^2[Prompt Halloween] Loaded IPL: " .. iplName .. "^7")
    end
end

-- Load all IPLs from server
RegisterNetEvent("prompt_halloween:loadIPLs", function(iplList)
    if Debug then
        print("^2[Prompt Halloween] Received " .. #iplList .. " IPLs to load^7")
    end

    for _, ipl in ipairs(iplList) do
        loadIPL(ipl)
        if ipl == "sandy_halloween_houses" then
            startHousesFire()
        end
    end
end)

-- Request IPLs when spawned
CreateThread(function()
    while not NetworkIsPlayerActive(PlayerId()) do
        Wait(100)
    end

    Wait(1000)
    TriggerServerEvent("prompt_halloween:requestIPLs")
end)

-- Also request when resource starts (for players already connected)
AddEventHandler("onClientResourceStart", function(resourceName)
    if resourceName == GetCurrentResourceName() then
        Wait(2000)
        TriggerServerEvent("prompt_halloween:requestIPLs")
    end
end)

AddEventHandler("onResourceStop", function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    isRunning = false
    stopSmoke()
    clearFireState() -- planks visible again, doors unlocked and handed back
end)

-- Debug command
RegisterCommand("halloween_ipls", function()
    print("^3=== Loaded Halloween IPLs ===^7")
    for _, ipl in ipairs(loadedIPLs) do
        print("  - " .. ipl .. " (active: " .. tostring(IsIplActive(ipl)) .. ")")
    end
end, false)

print("^2[Prompt Sandy Halloween] Client script loaded^7")
