local zoneId
local allowAccess = false
local sharedConfig = require 'config.shared'
local openCustoms = require('client.menus.main')

local function checkAccess()
    while not cache.vehicle do
        Wait(50)
    end
    local zone = sharedConfig.zones[zoneId]
    local vehicleClass = GetVehicleClass(cache.vehicle)
    local hasJob = true

    if (zone.deniedClasses and zone.deniedClasses[vehicleClass]) or (zone.allowedClasses and not zone.allowedClasses[vehicleClass]) or (zone.modelBlacklist and zone.modelBlacklist[GetEntityModel(cache.vehicle)]) then
        allowAccess = false
        return
    end

    if zone.job and QBX?.PlayerData then
        hasJob = false
        local playerJob = QBX.PlayerData.job.name
        for i = 1, #zone.job do
            if playerJob == zone.job[i] and QBX.PlayerData.job.onduty then -- [ds_mechaniker] nur im Dienst
                hasJob = true
                break
            end
        end
    end

    allowAccess = hasJob
end

---@param vertices vector3[]
---@return vector3
local function calculatePolyzoneCenter(vertices)
    local xSum = 0
    local ySum = 0
    local zSum = 0

    for i = 1, #vertices do
        xSum = xSum + vertices[i].x
        ySum = ySum + vertices[i].y
        zSum = zSum + vertices[i].z
    end

    local center = vec3(xSum / #vertices, ySum / #vertices, zSum / #vertices)

    return center
end

-- [ds_mechaniker] Zonen-Index in der Config merken (lib.zones-IDs zählen weiter, wenn Werkstatt-Zonen neu gebaut werden)
local STATISCH = #sharedConfig.zones
local dynamisch = {}

local function zoneAnlegen(index, v)
    return lib.zones.poly({
            points = v.points,
            konfigIndex = index,
            onEnter = function(s)
                zoneId = s.konfigIndex
                if not cache.vehicle then return end
                checkAccess()

                if not allowAccess then
                    return
                end

                lib.showTextUI(locale('textUI.tune'), {
                    icon = 'fa-solid fa-car',
                    position = 'left-center',
                })
            end,
            onExit = function()
                zoneId = nil
                lib.hideTextUI()
            end,
            inside = function()
                if cache.vehicle and allowAccess then
                    if not lib.isTextUIOpen() then
                        lib.showTextUI(locale('textUI.tune'), {
                            icon = 'fa-solid fa-car',
                            position = 'left-center',
                        })
                    end
                    if IsControlJustPressed(0, 38) then
                        SetEntityVelocity(cache.vehicle, 0.0, 0.0, 0.0)
                        lib.hideTextUI()
                        openCustoms()
                    end
                end
            end,
        })
end

---[ds_mechaniker] Tuning-Plätze der Werkstätten (GlobalState.ds_tuningzonen) als Zonen hinter den festen anhängen.
---Server (server/main.lua) baut dieselbe Liste in derselben Reihenfolge – der Index stimmt überein.
local function werkstattZonen()
    for _, z in ipairs(dynamisch) do z:remove() end
    dynamisch = {}
    for i = #sharedConfig.zones, STATISCH + 1, -1 do sharedConfig.zones[i] = nil end
    if zoneId and zoneId > STATISCH then zoneId = nil lib.hideTextUI() end
    for _, t in ipairs(GlobalState.ds_tuningzonen or {}) do
        local z, h = t.z + 0.0, 5.0
        local v = { job = { 'mechanic' }, hideBlip = true, werkstatt = t.id,
            points = { vec3(t.x - h, t.y - h, z), vec3(t.x + h, t.y - h, z), vec3(t.x + h, t.y + h, z), vec3(t.x - h, t.y + h, z) } }
        sharedConfig.zones[#sharedConfig.zones + 1] = v
        dynamisch[#dynamisch + 1] = zoneAnlegen(#sharedConfig.zones, v)
    end
end

AddStateBagChangeHandler('ds_tuningzonen', 'global', function() SetTimeout(0, werkstattZonen) end)

CreateThread(function()
    for index = 1, STATISCH do
        local v = sharedConfig.zones[index]
        zoneAnlegen(index, v)

        if not v.hideBlip and v.blip then
            local center = calculatePolyzoneCenter(v.points)
            local blip = AddBlipForCoord(center.x, center.y, center.z)
            SetBlipSprite(blip, v.blip.sprite or 72)
            SetBlipColour(blip, v.blip.color or 4)
            SetBlipScale(blip, v.blip.scale or 0.8)
            SetBlipAsShortRange(blip, true)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentSubstringPlayerName(v.blip.label or 'Customs')
            EndTextCommandSetBlipName(blip)
        end
    end
    werkstattZonen()
end)

lib.callback.register('qbx_customs:client:zone', function()
    return zoneId
end)

lib.onCache('vehicle', function(vehicle)
    if not zoneId then return end
    if cache.vehicle and not vehicle then
        lib.hideTextUI()
        allowAccess = false
        return
    end
    checkAccess()
end)
