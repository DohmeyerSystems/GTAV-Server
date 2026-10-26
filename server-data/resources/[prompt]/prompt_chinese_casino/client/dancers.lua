-- ============================================
-- CLIENT: Dancer spawning, synced scenes, target zones
-- Listens to GlobalState.chcasino_dancers for state changes
-- Distance-based spawning: only renders peds when player is near casino
-- ============================================

if not Config.dancers or not Config.dancers.enabled then return end

local hasOxLib = GetResourceState('ox_lib') == 'started'

-- Active dancer peds and scenes
local activePeds = {}    -- activePeds[id] = ped handle
local activeScenes = {}  -- activeScenes[id] = scene handle
local dancerStates = {}  -- mirror of GlobalState
local activeZones = {}   -- cleanup tracking
local playerNearCasino = false -- distance check flag

-- ============================================
-- Notification helper
-- ============================================

local function Notify(title, desc, nType)
    if hasOxLib and lib and lib.notify then
        lib.notify({ title = title, description = desc, type = nType or 'inform', duration = 4000 })
    else
        TriggerEvent('chat:addMessage', { args = { title, desc } })
    end
end

-- ============================================
-- Format duration for labels
-- ============================================

local function FormatDuration(seconds)
    if not seconds or seconds <= 0 then return nil end
    if seconds >= 3600 then
        local h = seconds // 3600
        return ('%dh'):format(h)
    elseif seconds >= 60 then
        local m = seconds // 60
        return ('%d min'):format(m)
    end
    return ('%ds'):format(seconds)
end

-- ============================================
-- Build target label with price + duration
-- ============================================

local function BuildSpawnLabel(baseLabel, price, duration)
    local parts = { baseLabel }
    if price and price > 0 then
        parts[#parts + 1] = ('$%d'):format(price)
    end
    local durStr = FormatDuration(duration)
    if durStr then
        parts[#parts + 1] = durStr
    end
    if #parts == 1 then return baseLabel end
    return ('%s — %s'):format(parts[1], table.concat(parts, ' / ', 2))
end

-- ============================================
-- Request toggle from server
-- ============================================

local isToggling = false

local function RequestDancerToggle(dancerId)
    if isToggling then return end
    isToggling = true

    if hasOxLib and lib and lib.callback then
        local ok, success, reason = pcall(lib.callback.await, 'chinese_casino:toggleDancer', false, dancerId)
        if not ok then
            Notify('Dancer', 'Request failed', 'error')
        elseif not success then
            Notify('Dancer', reason or 'Request denied', 'error')
        end
    else
        TriggerServerEvent('chinese_casino:requestToggleDancer', dancerId)
    end

    isToggling = false
end

-- Non-ox_lib result handler
if not hasOxLib then
    RegisterNetEvent('chinese_casino:dancerResult', function(success, reason)
        if not success then
            Notify('Dancer', reason or 'Request denied', 'error')
        end
    end)
end

-- ============================================
-- Spawn/despawn a dancer ped with synced scene
-- ============================================

local function SpawnDancer(id, coords, model, anim)
    -- Cleanup existing
    if activeScenes[id] then
        SetSynchronizedScenePhase(activeScenes[id], 1.0)
        activeScenes[id] = nil
    end
    if activePeds[id] and DoesEntityExist(activePeds[id]) then
        ClearPedTasks(activePeds[id])
        DeleteEntity(activePeds[id])
        activePeds[id] = nil
    end

    -- Load model
    local hash = joaat(model)
    RequestModel(hash)
    local timeout = 50
    while not HasModelLoaded(hash) and timeout > 0 do Wait(100) timeout = timeout - 1 end
    if not HasModelLoaded(hash) then return end

    -- Create ped
    local ped = CreatePed(0, hash, coords.x, coords.y, coords.z, coords.w, false, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityInvincible(ped, true)
    SetPedCanRagdoll(ped, false)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedCanBeTargetted(ped, false)
    SetEntityCollision(ped, true, true)

    -- Load anim dict
    RequestAnimDict(anim.dict)
    timeout = 50
    while not HasAnimDictLoaded(anim.dict) and timeout > 0 do Wait(100) timeout = timeout - 1 end
    if not HasAnimDictLoaded(anim.dict) then
        DeleteEntity(ped)
        return
    end

    -- Start synced scene (root motion)
    local scene = CreateSynchronizedScene(coords.x, coords.y, coords.z, 0.0, 0.0, coords.w, 2)
    SetSynchronizedSceneLooped(scene, true)
    TaskSynchronizedScene(ped, scene, anim.dict, anim.name, 1.0, -4.0, 261, 0, 0.0, 0)

    activePeds[id] = ped
    activeScenes[id] = scene
end

local function DespawnDancer(id)
    if activeScenes[id] then
        SetSynchronizedScenePhase(activeScenes[id], 1.0)
        activeScenes[id] = nil
    end
    if activePeds[id] and DoesEntityExist(activePeds[id]) then
        ClearPedTasks(activePeds[id])
        DeleteEntity(activePeds[id])
        activePeds[id] = nil
    end
end

local function DespawnAll()
    for id in pairs(activePeds) do
        DespawnDancer(id)
    end
end

-- ============================================
-- Apply dancer states — spawn/despawn based on GlobalState + proximity
-- ============================================

local function ApplyDancerStates()
    if not playerNearCasino then
        DespawnAll()
        return
    end

    local cfg = Config.dancers

    -- Pole dancers
    if cfg.poleDancers then
        for _, room in ipairs(cfg.poleDancers.rooms) do
            local state = dancerStates[room.id]
            if state and state.active and state.anim then
                if not activePeds[room.id] or not DoesEntityExist(activePeds[room.id]) then
                    SpawnDancer(room.id, room.coords, cfg.poleDancers.model, state.anim)
                end
            else
                DespawnDancer(room.id)
            end
        end
    end

    -- Private dancers
    if cfg.privateDancers then
        for _, tbl in ipairs(cfg.privateDancers.tables) do
            local state = dancerStates[tbl.id]
            if state and state.active and state.anim then
                if not activePeds[tbl.id] or not DoesEntityExist(activePeds[tbl.id]) then
                    SpawnDancer(tbl.id, tbl.coords, cfg.privateDancers.model, state.anim)
                end
            else
                DespawnDancer(tbl.id)
            end
        end
    end
end

-- ============================================
-- GlobalState change handler — syncs all clients
-- ============================================

AddStateBagChangeHandler('chcasino_dancers', 'global', function(_bagName, _key, value)
    if not value then return end
    dancerStates = value
    ApplyDancerStates()
end)

-- ============================================
-- Interior-based spawn/despawn loop
-- ============================================

local casinoInteriorId = nil

CreateThread(function()
    -- Resolve casino interior from entitySets coords (same source as entitysets.lua)
    local ic = Config.entitySets.interiorCoords
    while true do
        casinoInteriorId = GetInteriorAtCoords(ic.x, ic.y, ic.z)
        if casinoInteriorId and casinoInteriorId ~= 0 then break end
        Wait(1000)
    end

    if Config.debug then
        print(('[chinese_casino:dancers] Interior ID resolved: %d'):format(casinoInteriorId))
    end

    while true do
        local wasNear = playerNearCasino
        local playerInterior = GetInteriorFromEntity(PlayerPedId())
        playerNearCasino = playerInterior == casinoInteriorId

        if playerNearCasino ~= wasNear then
            if Config.debug then
                print(('[chinese_casino:dancers] Player interior changed: %d, near=%s'):format(playerInterior, tostring(playerNearCasino)))
            end
            ApplyDancerStates()
        end

        Wait(5000)
    end
end)

-- ============================================
-- Create interaction zones
-- ============================================

local function CreateDancerZones()
    local cfg = Config.dancers

    -- Pole dancer zones — at entity set toggle coords
    if cfg.poleDancers then
        local poleCfg = cfg.poleDancers
        local poleLabel = BuildSpawnLabel(poleCfg.targetLabel, poleCfg.price, poleCfg.duration)

        for _, room in ipairs(poleCfg.rooms) do
            -- Find matching entity set toggleCoords
            local toggleCoords = nil
            for _, set in ipairs(Config.entitySets.sets) do
                if set.name == room.id then
                    toggleCoords = set.toggleCoords
                    break
                end
            end
            if not toggleCoords then goto continue_pole end

            local roomId = room.id
            local zoneName = ('chinese_casino_dancer_%s'):format(roomId)

            if TargetSystem == 'ox_target' then
                exports.ox_target:addSphereZone({
                    name = zoneName,
                    coords = toggleCoords,
                    radius = Config.entitySets.zoneRadius,
                    debug = Config.debug,
                    options = {
                        {
                            name = zoneName .. '_spawn',
                            label = poleLabel,
                            icon = poleCfg.targetIcon,
                            canInteract = function()
                                local s = dancerStates[roomId]
                                return not s or not s.active
                            end,
                            onSelect = function()
                                RequestDancerToggle(roomId)
                            end,
                        },
                        {
                            name = zoneName .. '_despawn',
                            label = ('Remove Dancer — %s'):format(room.label),
                            icon = 'fa-solid fa-xmark',
                            canInteract = function()
                                local s = dancerStates[roomId]
                                return s and s.active
                            end,
                            onSelect = function()
                                RequestDancerToggle(roomId)
                            end,
                        },
                    },
                })
                activeZones[#activeZones + 1] = { type = 'ox_target', name = zoneName }

            elseif TargetSystem == 'qb-target' then
                exports['qb-target']:AddCircleZone(zoneName, toggleCoords, Config.entitySets.zoneRadius, {
                    name = zoneName,
                    debugPoly = Config.debug,
                    useZ = true,
                }, {
                    options = {
                        {
                            type = 'client',
                            label = poleLabel,
                            icon = poleCfg.targetIcon,
                            action = function()
                                RequestDancerToggle(roomId)
                            end,
                        },
                    },
                    distance = 2.0,
                })
                activeZones[#activeZones + 1] = { type = 'qb-target', name = zoneName }

            elseif hasOxLib then
                local zone = lib.zones.sphere({
                    coords = toggleCoords,
                    radius = Config.entitySets.zoneRadius,
                    debug = Config.debug,
                    onEnter = function()
                        lib.showTextUI(('[E] %s'):format(poleLabel), { icon = poleCfg.targetIcon })
                    end,
                    onExit = function()
                        lib.hideTextUI()
                    end,
                    inside = function()
                        if IsControlJustPressed(0, 38) then
                            lib.hideTextUI()
                            RequestDancerToggle(roomId)
                            Wait(500)
                            lib.showTextUI(('[E] %s'):format(poleLabel), { icon = poleCfg.targetIcon })
                        end
                    end,
                })
                activeZones[#activeZones + 1] = { type = 'ox_lib', zone = zone }
            end

            ::continue_pole::
        end
    end

    -- Private dancer zones — at table target coords
    if cfg.privateDancers then
        local privCfg = cfg.privateDancers
        local privLabel = BuildSpawnLabel(privCfg.targetLabel, privCfg.price, privCfg.duration)

        for _, tbl in ipairs(privCfg.tables) do
            local tableId = tbl.id
            local zoneName = ('chinese_casino_dancer_%s'):format(tableId)

            if TargetSystem == 'ox_target' then
                exports.ox_target:addSphereZone({
                    name = zoneName,
                    coords = tbl.targetCoords,
                    radius = privCfg.zoneRadius,
                    debug = Config.debug,
                    options = {
                        {
                            name = zoneName .. '_spawn',
                            label = privLabel,
                            icon = privCfg.targetIcon,
                            canInteract = function()
                                local s = dancerStates[tableId]
                                return not s or not s.active
                            end,
                            onSelect = function()
                                RequestDancerToggle(tableId)
                            end,
                        },
                        {
                            name = zoneName .. '_despawn',
                            label = ('Remove Dancer — %s'):format(tbl.label),
                            icon = 'fa-solid fa-xmark',
                            canInteract = function()
                                local s = dancerStates[tableId]
                                return s and s.active
                            end,
                            onSelect = function()
                                RequestDancerToggle(tableId)
                            end,
                        },
                    },
                })
                activeZones[#activeZones + 1] = { type = 'ox_target', name = zoneName }

            elseif TargetSystem == 'qb-target' then
                exports['qb-target']:AddCircleZone(zoneName, tbl.targetCoords, privCfg.zoneRadius, {
                    name = zoneName,
                    debugPoly = Config.debug,
                    useZ = true,
                }, {
                    options = {
                        {
                            type = 'client',
                            label = privLabel,
                            icon = privCfg.targetIcon,
                            action = function()
                                RequestDancerToggle(tableId)
                            end,
                        },
                    },
                    distance = 2.0,
                })
                activeZones[#activeZones + 1] = { type = 'qb-target', name = zoneName }

            elseif hasOxLib then
                local zone = lib.zones.sphere({
                    coords = tbl.targetCoords,
                    radius = privCfg.zoneRadius,
                    debug = Config.debug,
                    onEnter = function()
                        lib.showTextUI(('[E] %s'):format(privLabel), { icon = privCfg.targetIcon })
                    end,
                    onExit = function()
                        lib.hideTextUI()
                    end,
                    inside = function()
                        if IsControlJustPressed(0, 38) then
                            lib.hideTextUI()
                            RequestDancerToggle(tableId)
                            Wait(500)
                            lib.showTextUI(('[E] %s'):format(privLabel), { icon = privCfg.targetIcon })
                        end
                    end,
                })
                activeZones[#activeZones + 1] = { type = 'ox_lib', zone = zone }
            end
        end
    end
end

-- ============================================
-- Init
-- ============================================

CreateThread(function()
    Wait(1000) -- wait for framework + target detection + GlobalState

    -- Load initial state from GlobalState
    local gs = GlobalState.chcasino_dancers
    if gs then
        dancerStates = gs
    end

    -- Initial interior check
    playerNearCasino = casinoInteriorId and GetInteriorFromEntity(PlayerPedId()) == casinoInteriorId or false

    if playerNearCasino then
        ApplyDancerStates()
    end

    CreateDancerZones()
end)

-- ============================================
-- Cleanup
-- ============================================

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end

    -- Remove zones
    for _, zone in ipairs(activeZones) do
        if zone.type == 'ox_target' then
            exports.ox_target:removeZone(zone.name)
        elseif zone.type == 'qb-target' then
            exports['qb-target']:RemoveZone(zone.name)
        elseif zone.type == 'ox_lib' then
            zone.zone:remove()
        end
    end

    DespawnAll()
end)
