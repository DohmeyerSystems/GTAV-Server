-- Client-side entity set management
-- Listens to GlobalState changes, applies entity sets, creates toggle interaction points

local hasOxLib = GetResourceState('ox_lib') == 'started'
local entitySetStates = {} -- local cache of current states
local interiorId = 0
local activeZones = {}

-- ============================================
-- Notifications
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
-- Apply entity sets to interior
-- ============================================

-- Resolve the entity set name to activate. When rcore is detected server-side
-- (GlobalState.chcasino_rcore), swap mapped names for their rcore variants.
-- Returns: activeName, inactiveName (the variant that must be deactivated).
local function ResolveSetName(configName)
    local cfg = Config.rcore
    local map = cfg and cfg.entitySetMap
    local rcoreName = map and map[configName]
    if not rcoreName or not cfg.enabled then
        return configName, nil
    end
    if GlobalState.chcasino_rcore then
        return rcoreName, configName
    end
    return configName, rcoreName
end

local function ApplyEntitySets()
    if interiorId == 0 then return end

    for _, set in ipairs(Config.entitySets.sets) do
        local enabled = entitySetStates[set.name]
        local activeName, inactiveName = ResolveSetName(set.name)

        -- Always deactivate the non-chosen variant to avoid double-spawned props
        if inactiveName then
            DeactivateInteriorEntitySet(interiorId, inactiveName)
        end

        if enabled then
            ActivateInteriorEntitySet(interiorId, activeName)
        else
            DeactivateInteriorEntitySet(interiorId, activeName)
        end
    end

    RefreshInterior(interiorId)

    if Config.debug then
        for name, enabled in pairs(entitySetStates) do
            local activeName = ResolveSetName(name)
            print(('[chinese_casino] Entity set "%s" applied as "%s": %s'):format(name, activeName, tostring(enabled)))
        end
    end
end

-- ============================================
-- Toggle request (client → server)
-- ============================================

local isToggling = false

local function RequestToggle(setName)
    if isToggling then return end
    isToggling = true

    if hasOxLib then
        local success, reason, _newState = lib.callback.await('chinese_casino:toggleEntitySet', false, setName)
        if success then
            -- State will be applied via GlobalState change handler
            Notify(('Toggled %s'):format(setName), 'success')
        else
            Notify(reason or 'Access denied', 'error')
        end
    else
        TriggerServerEvent('chinese_casino:requestToggleEntitySet', setName)
    end

    isToggling = false
end

-- Non-ox_lib result handler
if not hasOxLib then
    RegisterNetEvent('chinese_casino:toggleEntitySetResult', function(success, reason, _newState)
        if success then
            Notify('Room toggled', 'success')
        else
            Notify(reason or 'Access denied', 'error')
        end
        isToggling = false
    end)
end

-- ============================================
-- GlobalState change handler — all clients react
-- ============================================

AddStateBagChangeHandler('chcasino_entitysets', 'global', function(_bagName, _key, value)
    if not value then return end
    entitySetStates = value
    ApplyEntitySets()
end)

-- Re-apply when rcore_casino starts or stops after this resource initialized
AddStateBagChangeHandler('chcasino_rcore', 'global', function(_bagName, _key, _value)
    ApplyEntitySets()
end)

-- ============================================
-- Interaction zones (toggle points inside each room)
-- ============================================

local function GetToggleLabel(set)
    local enabled = entitySetStates[set.name]
    if enabled then
        return ('Deactivate %s'):format(set.label)
    else
        return ('Activate %s'):format(set.label)
    end
end

local function CreateToggleZones()
    local cfg = Config.entitySets

    for _, set in ipairs(cfg.sets) do
        if not set.toggleCoords then goto continue_set end

        local zoneName = ('chinese_casino_es_%s'):format(set.name)
        local setName = set.name -- capture for closure

        if TargetSystem == 'ox_target' then
            exports.ox_target:addSphereZone({
                name = zoneName,
                coords = set.toggleCoords,
                radius = cfg.zoneRadius,
                debug = Config.debug,
                options = {
                    {
                        name = zoneName .. '_activate',
                        label = ('Activate %s'):format(set.label),
                        icon = 'fa-solid fa-toggle-off',
                        canInteract = function()
                            return not entitySetStates[setName]
                        end,
                        onSelect = function()
                            RequestToggle(setName)
                        end,
                    },
                    {
                        name = zoneName .. '_deactivate',
                        label = ('Deactivate %s'):format(set.label),
                        icon = 'fa-solid fa-toggle-on',
                        canInteract = function()
                            return entitySetStates[setName] == true
                        end,
                        onSelect = function()
                            RequestToggle(setName)
                        end,
                    },
                },
            })
            activeZones[#activeZones + 1] = { type = 'ox_target', name = zoneName }

        elseif TargetSystem == 'qb-target' then
            exports['qb-target']:AddCircleZone(zoneName, set.toggleCoords, cfg.zoneRadius, {
                name = zoneName,
                debugPoly = Config.debug,
                useZ = true,
            }, {
                options = {
                    {
                        type = 'client',
                        label = ('Toggle %s'):format(set.label),
                        icon = cfg.targetIcon,
                        action = function()
                            RequestToggle(setName)
                        end,
                    },
                },
                distance = 2.0,
            })
            activeZones[#activeZones + 1] = { type = 'qb-target', name = zoneName }

        elseif hasOxLib then
            local zone = lib.zones.sphere({
                coords = set.toggleCoords,
                radius = cfg.zoneRadius,
                debug = Config.debug,
                onEnter = function()
                    lib.showTextUI(('[E] %s'):format(GetToggleLabel(set)), { icon = cfg.targetIcon })
                end,
                onExit = function()
                    lib.hideTextUI()
                end,
                inside = function()
                    if IsControlJustPressed(0, 38) then
                        lib.hideTextUI()
                        RequestToggle(setName)
                        Wait(500) -- debounce
                        -- Re-show updated label
                        lib.showTextUI(('[E] %s'):format(GetToggleLabel(set)), { icon = cfg.targetIcon })
                    end
                end,
            })
            activeZones[#activeZones + 1] = { type = 'ox_lib', zone = zone }

        else
            -- Raw marker fallback
            local zone = { active = true }
            activeZones[#activeZones + 1] = { type = 'raw', zone = zone }

            CreateThread(function()
                while zone.active do
                    local playerCoords = GetEntityCoords(PlayerPedId())
                    local dist = #(playerCoords - set.toggleCoords)

                    if dist < 3.0 then
                        DrawMarker(20, set.toggleCoords.x, set.toggleCoords.y, set.toggleCoords.z - 0.9,
                            0, 0, 0, 0, 0, 0,
                            0.8, 0.8, 0.8,
                            50, 200, 50, 150,
                            false, false, 2, true, nil, nil, false)

                        if dist < cfg.zoneRadius then
                            SetTextComponentFormat('STRING')
                            AddTextComponentString(('~INPUT_CONTEXT~ %s'):format(GetToggleLabel(set)))
                            DisplayHelpTextFromStringLabel(0, false, true, -1)

                            if IsControlJustPressed(0, 38) then
                                RequestToggle(setName)
                            end
                        end
                    end

                    Wait(dist < 3.0 and 0 or 500)
                end
            end)
        end

        ::continue_set::
    end

    if Config.debug then
        print(('[chinese_casino] Created %d entity set toggle zones'):format(#Config.entitySets.sets))
    end
end

local function RemoveToggleZones()
    for _, zone in ipairs(activeZones) do
        if zone.type == 'ox_target' then
            exports.ox_target:removeZone(zone.name)
        elseif zone.type == 'qb-target' then
            exports['qb-target']:RemoveZone(zone.name)
        elseif zone.type == 'ox_lib' then
            zone.zone:remove()
        elseif zone.type == 'raw' then
            zone.zone.active = false
        end
    end
    activeZones = {}
end

-- ============================================
-- Init
-- ============================================

CreateThread(function()
    Wait(800) -- wait for framework + target detection + GlobalState sync

    -- Get interior ID
    local cfg = Config.entitySets
    interiorId = GetInteriorAtCoords(cfg.interiorCoords.x, cfg.interiorCoords.y, cfg.interiorCoords.z)

    if interiorId == 0 then
        print('[chinese_casino] WARNING: Could not find interior for entity sets')
        return
    end

    if Config.debug then
        print(('[chinese_casino] Interior ID for entity sets: %d'):format(interiorId))
    end

    -- Load initial state from GlobalState (may already be set by server)
    local gs = GlobalState.chcasino_entitysets
    if gs then
        entitySetStates = gs
    else
        -- Fallback: use config defaults until server syncs
        for _, set in ipairs(cfg.sets) do
            entitySetStates[set.name] = set.enabled
        end
    end

    -- Apply entity sets
    ApplyEntitySets()

    -- Create toggle interaction zones
    CreateToggleZones()
end)

-- ============================================
-- Cleanup on resource stop
-- ============================================

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        RemoveToggleZones()
    end
end)
