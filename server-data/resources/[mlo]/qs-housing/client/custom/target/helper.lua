HousingTarget = HousingTarget or {}

local function useOx()
    return GetResourceState('ox_target') == 'started'
end

local function useQb()
    return GetResourceState('qb-target') == 'started'
end

---@return boolean
function HousingTarget.available()
    return Config.UseTarget == true and (useOx() or useQb())
end

---@param options table[]
---@return table[]
local function toOxOptions(options)
    local out = {}
    for i = 1, #options do
        local opt = options[i]
        out[i] = {
            name = opt.name,
            icon = opt.icon,
            label = opt.label,
            distance = opt.distance or 2.5,
            canInteract = opt.canInteract,
            onSelect = function(data)
                local fn = opt.onSelect or opt.action
                if fn then fn(data) end
            end,
        }
    end
    return out
end

---@param options table[]
---@return table[]
local function toQbOptions(options)
    local out = {}
    for i = 1, #options do
        local opt = options[i]
        out[i] = {
            icon = opt.icon,
            label = opt.label,
            canInteract = opt.canInteract,
            action = function(entity)
                local fn = opt.onSelect or opt.action
                if fn then fn({ entity = entity }) end
            end,
        }
    end
    return out
end

---@param entity number
---@param options table[]
function HousingTarget.addLocalEntity(entity, options)
    if not HousingTarget.available() then return end
    if not entity or entity == 0 or not DoesEntityExist(entity) then return end
    if not options or #options == 0 then return end

    if useOx() then
        exports.ox_target:addLocalEntity(entity, toOxOptions(options))
    else
        exports['qb-target']:AddTargetEntity(entity, {
            options = toQbOptions(options),
            distance = (options[1] and options[1].distance) or 2.5,
        })
    end
end

---@param entity number
function HousingTarget.removeLocalEntity(entity)
    if not entity or entity == 0 then return end
    if useOx() then
        pcall(function()
            exports.ox_target:removeLocalEntity(entity)
        end)
    elseif useQb() then
        pcall(function()
            exports['qb-target']:RemoveTargetEntity(entity)
        end)
    end
end

---@param models number|number[]|string|string[]
---@param options table[]
function HousingTarget.addModel(models, options)
    if not HousingTarget.available() then return end
    if not options or #options == 0 then return end

    if useOx() then
        exports.ox_target:addModel(models, toOxOptions(options))
    else
        exports['qb-target']:AddTargetModel(models, {
            options = toQbOptions(options),
            distance = (options[1] and options[1].distance) or 2.5,
        })
    end
end

---@param id string
---@param coords vector3
---@param radius number
---@param options table[]
---@return string|number|nil zoneId
function HousingTarget.addSphereZone(id, coords, radius, options)
    if not HousingTarget.available() then return nil end
    if not options or #options == 0 then return nil end

    if useOx() then
        return exports.ox_target:addSphereZone({
            name = id,
            coords = coords,
            radius = radius,
            debug = Config.ZoneDebug or false,
            options = toOxOptions(options),
        })
    end

    exports['qb-target']:AddCircleZone(id, coords, radius, {
        name = id,
        useZ = true,
        debugPoly = Config.ZoneDebug or false,
    }, {
        options = toQbOptions(options),
        distance = (options[1] and options[1].distance) or radius,
    })
    return id
end

---@param id string
---@param coords vector3
---@param length number
---@param width number
---@param options table[]
---@param zoneOpts? { heading?: number, minZ?: number, maxZ?: number }
---@return string|nil
function HousingTarget.addBoxZone(id, coords, length, width, options, zoneOpts)
    if not HousingTarget.available() then return nil end
    if not options or #options == 0 then return nil end
    zoneOpts = zoneOpts or {}

    local targetName = useOx() and 'qtarget' or 'qb-target'
    exports[targetName]:AddBoxZone(id, coords, length, width, {
        name = id,
        heading = zoneOpts.heading or 0.0,
        debugPoly = Config.ZoneDebug or false,
        minZ = zoneOpts.minZ or (coords.z - 1.5),
        maxZ = zoneOpts.maxZ or (coords.z + 2.0),
    }, {
        options = toQbOptions(options),
        distance = (options[1] and options[1].distance) or 2.5,
    })
    return id
end

---@param zone string|number|nil
function HousingTarget.removeZone(zone)
    if zone == nil then return end
    if useOx() then
        pcall(function()
            exports.ox_target:removeZone(zone)
        end)
        if type(zone) == 'string' then
            pcall(function()
                exports.qtarget:RemoveZone(zone)
            end)
        end
    elseif useQb() then
        pcall(function()
            exports['qb-target']:RemoveZone(zone)
        end)
    end
end
