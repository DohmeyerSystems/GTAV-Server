-- Target system abstraction
-- Supports: ox_target, qb-target, ox_lib zones (E-key), or raw markers

TargetSystem = 'none'
local hasOxLib = GetResourceState('ox_lib') == 'started'

do
    local mode = Config.interactionMode or 'auto'

    if mode == 'ox_lib' then
        -- user explicitly wants lib.zones + E-key only
        TargetSystem = 'none'
    elseif mode == 'ox_target' then
        TargetSystem = 'ox_target'
    elseif mode == 'qb-target' then
        TargetSystem = 'qb-target'
    else -- auto
        if GetResourceState('ox_target') == 'started' then
            TargetSystem = 'ox_target'
        elseif GetResourceState('qb-target') == 'started' then
            TargetSystem = 'qb-target'
        end
    end
end

if Config.debug then
    print(('[chinese_casino] Target system: %s'):format(TargetSystem))
end

-- ============================================
-- Zone management
-- ============================================

local activeZones = {}

---@param index number Point index in Config.elevator.points
---@param point table { coords, heading, label }
---@param onSelect fun()
function AddElevatorZone(index, point, onSelect)
    local name = ('chinese_casino_elevator_%d'):format(index)
    local cfg = Config.elevator

    if TargetSystem == 'ox_target' then
        exports.ox_target:addBoxZone({
            name = name,
            coords = point.coords,
            size = cfg.zoneSize,
            rotation = point.heading,
            debug = Config.debug,
            options = {
                {
                    name = name,
                    label = ('%s - %s'):format(cfg.targetLabel, point.label),
                    icon = cfg.targetIcon,
                    onSelect = onSelect,
                },
            },
        })
        activeZones[#activeZones + 1] = { type = 'ox_target', name = name }

    elseif TargetSystem == 'qb-target' then
        exports['qb-target']:AddBoxZone(name, point.coords, cfg.zoneSize.x, cfg.zoneSize.y, {
            name = name,
            heading = point.heading,
            debugPoly = Config.debug,
            minZ = point.coords.z - cfg.zoneSize.z / 2,
            maxZ = point.coords.z + cfg.zoneSize.z / 2,
        }, {
            options = {
                {
                    type = 'client',
                    label = ('%s - %s'):format(cfg.targetLabel, point.label),
                    icon = cfg.targetIcon,
                    action = onSelect,
                },
            },
            distance = 2.0,
        })
        activeZones[#activeZones + 1] = { type = 'qb-target', name = name }

    elseif hasOxLib then
        -- ox_lib point zone with E-key interaction
        local zone = lib.zones.box({
            coords = point.coords,
            size = cfg.zoneSize,
            rotation = point.heading,
            debug = Config.debug,
            onEnter = function()
                lib.showTextUI(('[E] %s - %s'):format(cfg.targetLabel, point.label), { icon = cfg.targetIcon })
            end,
            onExit = function()
                lib.hideTextUI()
            end,
            inside = function()
                if IsControlJustPressed(0, 38) then -- E key
                    lib.hideTextUI()
                    onSelect()
                end
            end,
        })
        activeZones[#activeZones + 1] = { type = 'ox_lib', zone = zone }

    else
        -- Raw marker + E-key fallback (no dependencies)
        local zone = { active = true }
        activeZones[#activeZones + 1] = { type = 'raw', zone = zone, point = point, onSelect = onSelect }

        CreateThread(function()
            while zone.active do
                local playerCoords = GetEntityCoords(PlayerPedId())
                local dist = #(playerCoords - point.coords)

                if dist < 3.0 then
                    DrawMarker(20, point.coords.x, point.coords.y, point.coords.z - 0.9,
                        0, 0, 0, 0, 0, 0,
                        0.8, 0.8, 0.8,
                        50, 150, 255, 150,
                        false, false, 2, true, nil, nil, false)

                    if dist < 1.5 then
                        SetTextComponentFormat('STRING')
                        AddTextComponentString(('~INPUT_CONTEXT~ %s - %s'):format(cfg.targetLabel, point.label))
                        DisplayHelpTextFromStringLabel(0, false, true, -1)

                        if IsControlJustPressed(0, 38) then
                            onSelect()
                        end
                    end
                end

                Wait(dist < 3.0 and 0 or 500)
            end
        end)
    end
end

function RemoveElevatorZones()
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
