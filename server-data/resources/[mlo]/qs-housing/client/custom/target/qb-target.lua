if not Config.UseTarget then
    return
end

-- Detección fiable del target
local target_name = 'qb-target'
if GetResourceState('ox_target') == 'started' then
    target_name = 'ox_target'
elseif GetResourceState('qtarget') == 'started' then
    target_name = 'qtarget'
end

local registeredModels = {}

local function SafeAddTargetModel(models, options)
    local key = type(models) == 'table' and table.concat(models, '_') or tostring(models)

    if registeredModels[key] and not (options and options.force) then
        return
    end

    registeredModels[key] = true

    if target_name == 'ox_target' then
        local oxOptions = {}
        for _, opt in pairs(options.options or {}) do
            oxOptions[#oxOptions + 1] = {
                name = (opt.label or 'housing_option') .. '_' .. #oxOptions,
                icon = opt.icon,
                label = opt.label,
                distance = options.distance or 2.5,
                canInteract = opt.canInteract,
                onSelect = function(data)
                    if opt.action then
                        opt.action(data.entity)
                    end
                end
            }
        end
        exports.ox_target:addModel(models, oxOptions)
    else
        exports[target_name]:AddTargetModel(models, options)
    end
end

---@class Target
---@field houses table
Target = {
    zones = {},
}

local function checkKey()
    if CurrentHouse ~= nil and CurrentHouseData.haskey then
        return true
    end
    return false
end

local lastMLODoors = {}

function Target:initMLODoors(key)
    local houseData = self.houses[key]
    if not houseData then return end
    if not houseData.mlo then return end

    local hashes = {}
    for doorId, data in pairs(houseData.mlo) do
        local has = table.find(hashes, function(v)
            return v == data.hash
        end)
        if not has then
            table.insert(hashes, data.hash)
        end
    end

    lastMLODoors = hashes
    local confirmed = {}

    local function isThisHouseDoor(entity)
        if not CurrentHouse then return false end
        if confirmed[entity] then return true end

        local coords = GetEntityCoords(entity)
        local finded = table.find(houseData.mlo, function(door)
            local doorCoords = vec3(door.coords.x, door.coords.y, door.coords.z)
            return #(coords - doorCoords) < (Config.DoorDistance or 2.5)
        end)

        if not finded then return false end
        confirmed[entity] = finded
        return true
    end

    -- Forzar cierre físico de la puerta
    local function ForceCloseDoor(entity)
        if not DoesEntityExist(entity) then return end

        local model = GetEntityModel(entity)
        -- Intentar con Door System
        DoorSystemSetDoorState(model, 1, false, false)

        -- Método más fiable en la mayoría de MLO
        FreezeEntityPosition(entity, true)
    end

    SafeAddTargetModel(hashes, {
        force = true,
        options = {
            -- Open Door
            {
                icon = 'fa-solid fa-door-open',
                label = 'Open Door',
                action = function(entity)
                    local coords = GetEntityCoords(entity)
                    local finded, doorId = table.find(houseData.mlo, function(door)
                        local doorCoords = vec3(door.coords.x, door.coords.y, door.coords.z)
                        return #(coords - doorCoords) < (Config.DoorDistance or 2.5)
                    end)
                    if not finded then return end

                    local doorData = houseData.mlo[doorId]
                    if not checkKey() then
                        return Notification(i18n.t('not_have_keys') or 'You do not have the keys', 'error')
                    end

                    if doorData.locked then
                        DoorAnim()
                        TriggerServerEvent('qb-houses:SyncDoor', CurrentHouse, { finded }, false) -- unlock
                        FreezeEntityPosition(entity, false)
                    end
                end,
                canInteract = function(entity)
                    if not checkKey() then return false end
                    if not isThisHouseDoor(entity) then return false end

                    local coords = GetEntityCoords(entity)
                    local finded, doorId = table.find(houseData.mlo, function(door)
                        local doorCoords = vec3(door.coords.x, door.coords.y, door.coords.z)
                        return #(coords - doorCoords) < (Config.DoorDistance or 2.5)
                    end)
                    if not finded then return false end

                    return houseData.mlo[doorId].locked == true
                end
            },
            -- Close Door
            {
                icon = 'fa-solid fa-door-closed',
                label = 'Close Door',
                action = function(entity)
                    local coords = GetEntityCoords(entity)
                    local finded, doorId = table.find(houseData.mlo, function(door)
                        local doorCoords = vec3(door.coords.x, door.coords.y, door.coords.z)
                        return #(coords - doorCoords) < (Config.DoorDistance or 2.5)
                    end)
                    if not finded then return end

                    local doorData = houseData.mlo[doorId]
                    if not checkKey() then
                        return Notification(i18n.t('not_have_keys') or 'You do not have the keys', 'error')
                    end

                    if not doorData.locked then
                        DoorAnim()
                        TriggerServerEvent('qb-houses:SyncDoor', CurrentHouse, { finded }, true) -- lock
                        ForceCloseDoor(entity)
                    end
                end,
                canInteract = function(entity)
                    if not checkKey() then return false end
                    if not isThisHouseDoor(entity) then return false end

                    local coords = GetEntityCoords(entity)
                    local finded, doorId = table.find(houseData.mlo, function(door)
                        local doorCoords = vec3(door.coords.x, door.coords.y, door.coords.z)
                        return #(coords - doorCoords) < (Config.DoorDistance or 2.5)
                    end)
                    if not finded then return false end

                    return houseData.mlo[doorId].locked == false
                end
            },
            -- Ring Doorbell
            {
                icon = 'fa-solid fa-bell',
                label = 'Ring Doorbell',
                action = function()
                    TriggerEvent('qb-houses:client:RequestRing')
                end,
                canInteract = function(entity)
                    if not CurrentHouse then return false end
                    if CurrentHouseData.haskey or Config.Houses[CurrentHouse].IsRammed then return false end
                    if not CurrentHouseData.isOwned or CurrentHouseData.rentable or CurrentHouseData.purchasable then return false end
                    return isThisHouseDoor(entity)
                end
            },
        },
        distance = 2.5
    })
end

local function IsCookerModel(modelName)
    if not Config.Furniture then return false end
    for categoryKey, categoryData in pairs(Config.Furniture) do
        if categoryKey ~= 'navigation' and categoryData.items then
            for _, item in pairs(categoryData.items) do
                if item.object == modelName and item.cooker then
                    return true
                end
                if item.colors then
                    for _, color in pairs(item.colors) do
                        if color.object == modelName and item.cooker then
                            return true
                        end
                    end
                end
            end
        end
    end
    return false
end

local function getDecorationFromEntity(entity)
    local decorations = decorate.objects
    if not decorations then return nil end
    return table.find(decorations, function(decoration)
        return joaat(decoration.modelName) == GetEntityModel(entity) and decoration.handle == entity
    end)
end

local function getModelNameFromEntity(entity)
    local decorationData = getDecorationFromEntity(entity)
    if decorationData then
        return decorationData.modelName
    end
    return nil
end

function Target:initObjectInteractions()
    local hashes = {}
    for a, x in pairs(Config.DynamicFurnitures) do
        table.insert(hashes, joaat(a))
    end

    SafeAddTargetModel(hashes, {
        options = {
            {
                icon = 'fa-solid fa-magnifying-glass',
                label = i18n.t('target.furniture_interaction'),
                action = function(entity)
                    local decorations = decorate.objects
                    if not decorations then return end
                    local decorationData = table.find(decorations, function(decoration)
                        return joaat(decoration.modelName) == GetEntityModel(entity) and decoration.handle == entity
                    end)
                    local objectData = table.find(Config.DynamicFurnitures, function(furniData, key)
                        return joaat(key) == GetEntityModel(entity)
                    end)
                    if not objectData then return print('No objectData') end
                    if not decorationData then return print('No decorationData') end
                    if objectData.event then
                        local uniq = decorationData.uniq
                        TriggerEvent(objectData.event, uniq)
                        return
                    end
                    if objectData.type == 'stash' then
                        local stashKey = GetFurnitureStorageId(decorationData.id)
                        if stashKey and CanAccessStash(decorationData.id) then
                            openStash(objectData.stash, stashKey)
                        end
                    elseif objectData.type == 'wardrobe' then
                        openWardrobe()
                    end
                end,
                canInteract = function(entity)
                    return CurrentHouse ~= nil
                end,
            },
            {
                icon = 'fa-solid fa-magnifying-glass',
                label = i18n.t('target.vault_set_code'),
                action = function(entity)
                    local decorations = decorate.objects
                    if not decorations then
                        Notification(i18n.t('target.vault_cannot_decorations'), 'error')
                        return
                    end
                    local decorationData = table.find(decorations, function(decoration)
                        return joaat(decoration.modelName) == GetEntityModel(entity) and decoration.handle == entity
                    end)
                    local objectData = table.find(Config.DynamicFurnitures, function(furniData, key)
                        return joaat(key) == GetEntityModel(entity)
                    end)
                    if not objectData then
                        Notification(i18n.t('target.vault_cannot_object_data'), 'error')
                        return
                    end
                    if not decorationData then
                        Notification(i18n.t('target.vault_cannot_decoration_data'), 'error')
                        return
                    end
                    if objectData.type == 'stash' then
                        OpenVaultCodeMenu(decorationData.id)
                        return
                    end
                    Notification(i18n.t('target.vault_cannot_set_code'), 'error')
                end,
                canInteract = function(entity)
                    if not CurrentHouseData.isOfficialOwner then return false end
                    local houseData = Config.Houses[CurrentHouse]
                    return table.includes(houseData.upgrades, 'vault')
                end,
            }
        },
        distance = Config.TargetLength,
    })
    Target.initObjectInteractions = nil
end

function Target:initFurnitureInteractions()
    local allHashes = {}
    if Config.Furniture then
        for categoryKey, categoryData in pairs(Config.Furniture) do
            if categoryKey ~= 'navigation' and categoryData.items then
                for _, item in pairs(categoryData.items) do
                    if item.object then
                        table.insert(allHashes, joaat(item.object))
                    end
                    if item.colors then
                        for _, color in pairs(item.colors) do
                            if color.object then
                                table.insert(allHashes, joaat(color.object))
                            end
                        end
                    end
                end
            end
        end
    end

    if #allHashes == 0 then return end

    SafeAddTargetModel(allHashes, {
        options = {
            {
                icon = 'fa-solid fa-fire-burner',
                label = i18n.t('target.cooking_interaction'),
                action = function(entity)
                    common:openCooking(Config.CookingRecipes)
                end,
                canInteract = function(entity)
                    if not CurrentHouse then return false end
                    local modelName = getModelNameFromEntity(entity)
                    if not modelName then return false end
                    return IsCookerModel(modelName)
                end,
            },
            {
                icon = 'fa-solid fa-faucet',
                label = i18n.t('target.sink_interaction'),
                action = function(entity)
                    local modelName = getModelNameFromEntity(entity)
                    if not modelName then return end
                    local sinkData = GetSinkData(modelName)
                    if sinkData then
                        common:useSink(entity, sinkData)
                    end
                end,
                canInteract = function(entity)
                    if not CurrentHouse then return false end
                    local modelName = getModelNameFromEntity(entity)
                    if not modelName then return false end
                    return GetSinkData(modelName) ~= nil
                end,
            },
            {
                icon = 'fa-solid fa-bath',
                label = i18n.t('target.bathtub_interaction'),
                action = function(entity)
                    local modelName = getModelNameFromEntity(entity)
                    if not modelName then return end
                    local bathData = GetBathData(modelName)
                    if bathData then
                        common:useBathtub(entity, bathData)
                    end
                end,
                canInteract = function(entity)
                    if not CurrentHouse then return false end
                    if common.bathtub and common.bathtub.isInBathtub then return false end
                    local modelName = getModelNameFromEntity(entity)
                    if not modelName then return false end
                    return GetBathData(modelName) ~= nil
                end,
            },
            {
                icon = 'fa-solid fa-door-open',
                label = i18n.t('target.bathtub_exit'),
                action = function(entity)
                    local modelName = getModelNameFromEntity(entity)
                    if not modelName then return end
                    local bathData = GetBathData(modelName)
                    if bathData then
                        common:useBathtub(entity, bathData)
                    end
                end,
                canInteract = function(entity)
                    if not CurrentHouse then return false end
                    if not common.bathtub or not common.bathtub.isInBathtub then return false end
                    local modelName = getModelNameFromEntity(entity)
                    if not modelName then return false end
                    return GetBathData(modelName) ~= nil
                end,
            },
            {
                icon = 'fa-solid fa-toilet',
                label = i18n.t('target.toilet_interaction'),
                action = function(entity)
                    local modelName = getModelNameFromEntity(entity)
                    if not modelName then return end
                    local toiletData = GetToiletData(modelName)
                    if toiletData then
                        common:useToilet(entity, toiletData)
                    end
                end,
                canInteract = function(entity)
                    if not CurrentHouse then return false end
                    local modelName = getModelNameFromEntity(entity)
                    if not modelName then return false end
                    return GetToiletData(modelName) ~= nil
                end,
            },
            {
                icon = 'fa-solid fa-hand-holding',
                label = i18n.t('target.steal_furniture'),
                action = function(entity)
                    local decorationData = getDecorationFromEntity(entity)
                    if decorationData then
                        common:pickupFurniture(entity, {
                            id = decorationData.id,
                            uniq = decorationData.uniq,
                            modelName = decorationData.modelName,
                            coords = decorationData.coords
                        })
                    end
                end,
                canInteract = function(entity)
                    if not CurrentHouse then return false end
                    local houseData = Config.Houses[CurrentHouse]
                    if not houseData or not houseData.IsRammed then return false end
                    if common.robbery and common.robbery.carryingFurniture then return false end
                    local decorationData = getDecorationFromEntity(entity)
                    return decorationData ~= nil
                end,
            },
            {
                icon = 'fa-solid fa-bed',
                label = i18n.t('target.bed_interaction'),
                action = function(entity)
                    local decorationData = getDecorationFromEntity(entity)
                    if not decorationData then return end
                    local bedData = GetBedData(decorationData.modelName)
                    if bedData then
                        common:useBed(entity, decorationData.id, bedData)
                    end
                end,
                canInteract = function(entity)
                    if not CurrentHouse then return false end
                    if not (Config.Bed and Config.Bed.enabled) then return false end
                    if common.bed and common.bed.lying then return false end
                    local modelName = getModelNameFromEntity(entity)
                    return modelName and IsBedModel(modelName) or false
                end,
            },
            {
                icon = 'fa-solid fa-binoculars',
                label = i18n.t('target.telescope_interaction'),
                action = function(entity)
                    UseTelescope(entity)
                end,
                canInteract = function(entity)
                    if not CurrentHouse then return false end
                    if not (Config.Telescope and Config.Telescope.enabled) then return false end
                    local modelName = getModelNameFromEntity(entity)
                    return modelName == (Config.Telescope and Config.Telescope.model)
                end,
            },
            {
                icon = 'fa-solid fa-snowflake',
                label = i18n.t('target.climate_ac_on'),
                action = function(entity)
                    local decorationData = getDecorationFromEntity(entity)
                    if decorationData then ToggleClimateDevice(decorationData) end
                end,
                canInteract = function(entity)
                    if not CurrentHouse or not EnteredHouse then return false end
                    local decorationData = getDecorationFromEntity(entity)
                    if not decorationData then return false end
                    local dynamic = Config.DynamicFurnitures[decorationData.modelName]
                    if not dynamic or dynamic.type ~= 'climate' then return false end
                    if dynamic.climate and dynamic.climate.mode == 'heat' then return false end
                    if not IsHousingInteriorObject(decorationData) then return false end
                    return not IsClimateOn(decorationData)
                end,
            },
            {
                icon = 'fa-solid fa-snowflake',
                label = i18n.t('target.climate_ac_off'),
                action = function(entity)
                    local decorationData = getDecorationFromEntity(entity)
                    if decorationData then ToggleClimateDevice(decorationData) end
                end,
                canInteract = function(entity)
                    if not CurrentHouse or not EnteredHouse then return false end
                    local decorationData = getDecorationFromEntity(entity)
                    if not decorationData then return false end
                    local dynamic = Config.DynamicFurnitures[decorationData.modelName]
                    if not dynamic or dynamic.type ~= 'climate' then return false end
                    if dynamic.climate and dynamic.climate.mode == 'heat' then return false end
                    if not IsHousingInteriorObject(decorationData) then return false end
                    return IsClimateOn(decorationData)
                end,
            },
            {
                icon = 'fa-solid fa-fire',
                label = i18n.t('target.climate_fireplace_on'),
                action = function(entity)
                    local decorationData = getDecorationFromEntity(entity)
                    if decorationData then ToggleClimateDevice(decorationData) end
                end,
                canInteract = function(entity)
                    if not CurrentHouse or not EnteredHouse then return false end
                    local decorationData = getDecorationFromEntity(entity)
                    if not decorationData then return false end
                    local dynamic = Config.DynamicFurnitures[decorationData.modelName]
                    if not dynamic or dynamic.type ~= 'climate' then return false end
                    if not (dynamic.climate and dynamic.climate.mode == 'heat') then return false end
                    if not IsHousingInteriorObject(decorationData) then return false end
                    return not IsClimateOn(decorationData)
                end,
            },
            {
                icon = 'fa-solid fa-fire',
                label = i18n.t('target.climate_fireplace_off'),
                action = function(entity)
                    local decorationData = getDecorationFromEntity(entity)
                    if decorationData then ToggleClimateDevice(decorationData) end
                end,
                canInteract = function(entity)
                    if not CurrentHouse or not EnteredHouse then return false end
                    local decorationData = getDecorationFromEntity(entity)
                    if not decorationData then return false end
                    local dynamic = Config.DynamicFurnitures[decorationData.modelName]
                    if not dynamic or dynamic.type ~= 'climate' then return false end
                    if not (dynamic.climate and dynamic.climate.mode == 'heat') then return false end
                    if not IsHousingInteriorObject(decorationData) then return false end
                    return IsClimateOn(decorationData)
                end,
            },
            {
                icon = 'fa-solid fa-trash',
                label = i18n.t('target.delete_illegal'),
                action = function(entity)
                    local decorationData = getDecorationFromEntity(entity)
                    if not decorationData or not CurrentHouse then return end
                    DoorAnim()
                    for x, c in pairs(decorate.objects or {}) do
                        if c.uniq == decorationData.uniq then
                            TriggerServerEvent('housing:deleteObject', CurrentHouse, x)
                            break
                        end
                    end
                end,
                canInteract = function(entity)
                    if not CurrentHouse then return false end
                    if not table.contains(Config.PoliceJobs, GetJobName()) then return false end
                    local modelName = getModelNameFromEntity(entity)
                    return modelName and Config.IllegalFurnitures[modelName] ~= nil or false
                end,
            },
        },
        distance = 2.0
    })
    Target.initFurnitureInteractions = nil
end

local function checkHouseHasOwner()
    if not CurrentHouseData.isOwned or CurrentHouseData.rentable or CurrentHouseData.purchasable then return false end
    return true
end

function Target:initOutside(key)
    local houseData = self.houses[key]
    local enterCoords = vec3(houseData.coords.enter.x, houseData.coords.enter.y, houseData.coords.enter.z)
    local options = {}

    if houseData.apartmentNumber then
        table.insert(options, {
            icon = 'fa-solid fa-magnifying-glass',
            label = i18n.t('target.show_apartments'),
            action = function()
                OpenApartmentMenu()
            end,
            canInteract = function()
                if checkHouseHasOwner() then return false end
                return true
            end,
        })
    else
        options = {
            {
                icon = 'fa-solid fa-magnifying-glass',
                label = i18n.t('target.show_house'),
                action = function()
                    InspectHouse(houseData)
                end,
                canInteract = function()
                    if checkHouseHasOwner() then return false end
                    return true
                end,
            },
            {
                icon = 'fas fa-file-contract',
                label = i18n.t('target.view_house'),
                action = function()
                    if CurrentHouseData.rentable then
                        TriggerServerEvent('qb-houses:server:viewHouse', CurrentHouse, true)
                    else
                        TriggerServerEvent('qb-houses:server:viewHouse', CurrentHouse)
                    end
                end,
                canInteract = function()
                    if checkHouseHasOwner() then return false end
                    if CurrentHouse and Config.Houses[CurrentHouse] and Config.Houses[CurrentHouse].saleLocked then return false end
                    return true
                end,
            },
            {
                icon = 'fa-solid fa-door-open',
                label = i18n.t('target.enter_house'),
                action = function()
                    TriggerEvent('qb-houses:client:EnterHouse', houseData.ipl)
                end,
                canInteract = function()
                    if not CurrentHouse then return false end
                    if Config.Houses[CurrentHouse].mlo then return false end
                    if not checkHouseHasOwner() then return false end
                    if not CurrentHouseData.haskey and not Config.Houses[CurrentHouse].IsRammed then return false end
                    return true
                end,
            },
            {
                icon = 'fa-solid fa-bell',
                label = i18n.t('target.request_ring'),
                action = function()
                    TriggerEvent('qb-houses:client:RequestRing')
                end,
                canInteract = function()
                    if not CurrentHouse then return false end
                    if Config.Houses[CurrentHouse].mlo then return false end
                    if not checkHouseHasOwner() then return false end
                    if CurrentHouseData.haskey or Config.Houses[CurrentHouse].IsRammed then return false end
                    return true
                end,
            },
        }
    end

    if #options == 0 then return end

    if target_name == 'ox_target' then
        local oxOpts = {}
        for _, opt in pairs(options) do
            oxOpts[#oxOpts + 1] = {
                name = opt.label,
                icon = opt.icon,
                label = opt.label,
                canInteract = opt.canInteract,
                onSelect = opt.action
            }
        end
        exports.ox_target:addBoxZone({
            name = 'house_outside' .. key,
            coords = enterCoords,
            size = vec3(Config.TargetLength or 5.0, Config.TargetWidth or 5.0, 20.0),
            rotation = 90.0,
            debug = Config.ZoneDebug,
            options = oxOpts
        })
    else
        exports[target_name]:AddBoxZone('house_outside' .. key, enterCoords, Config.TargetLength, Config.TargetWidth, {
            name = 'house_outside' .. key,
            heading = 90.0,
            debugPoly = Config.ZoneDebug,
            minZ = enterCoords.z - 15.0,
            maxZ = enterCoords.z + 5.0,
        }, {
            options = options,
            distance = 2.5
        })
    end

    table.insert(self.zones, 'house_outside' .. key)
end

function Target:destroyExit()
    if target_name == 'ox_target' then
        pcall(function() exports.ox_target:removeZone('house_exit') end)
    else
        exports[target_name]:RemoveZone('house_exit')
    end
end

function Target:initExit()
    local houseData = Config.Houses[EnteredHouse]
    if not houseData then
        Error('Target:initExit ::: No house data', EnteredHouse)
        return
    end
    self:destroyExit()

    local exitCoords
    if houseData.mlo then
        exitCoords = vec3(houseData.coords.enter.x, houseData.coords.enter.y, houseData.coords.enter.z)
    elseif houseData.ipl then
        exitCoords = vec3(houseData.ipl.exit.x, houseData.ipl.exit.y, houseData.ipl.exit.z)
    else
        if not houseData.coords.exit then return end
        exitCoords = vec3(houseData.coords.exit.x, houseData.coords.exit.y, houseData.coords.exit.z)
    end

    local exitOptions = {
        {
            icon = 'fa-solid fa-door-open',
            label = i18n.t('target.exit_house'),
            action = function()
                quickMenu:open()
            end,
            canInteract = function() return true end,
        },
        {
            icon = 'fa-solid fa-hand-holding',
            label = i18n.t('target.steal_at_exit'),
            action = function()
                common:stealAtExit(CurrentHouse)
            end,
            canInteract = function()
                return common.robbery and common.robbery.carryingFurniture
            end,
        },
        {
            icon = 'fa-solid fa-bell',
            label = i18n.t('target.ring_doorbell'),
            action = function()
                TriggerServerEvent('qb-houses:server:OpenDoor', CurrentDoorBell, CurrentHouse)
                CurrentDoorBell = 0
            end,
            canInteract = function()
                return CurrentDoorBell ~= 0
            end,
        },
        {
            icon = 'fa-solid fa-video',
            label = i18n.t('target.access_camera'),
            action = function()
                FrontDoorCam(vec3(houseData.coords.enter.x, houseData.coords.enter.y, houseData.coords.enter.z + 1.0))
            end,
            canInteract = function()
                if houseData.ipl then return false end
                return not inOwned
            end,
        },
    }

    if target_name == 'ox_target' then
        local oxOpts = {}
        for _, opt in pairs(exitOptions) do
            oxOpts[#oxOpts + 1] = {
                name = opt.label,
                icon = opt.icon,
                label = opt.label,
                canInteract = opt.canInteract,
                onSelect = opt.action
            }
        end
        exports.ox_target:addBoxZone({
            name = 'house_exit',
            coords = exitCoords,
            size = vec3(Config.TargetLength or 5.0, Config.TargetWidth or 5.0, 20.0),
            rotation = 90.0,
            debug = Config.ZoneDebug,
            options = oxOpts
        })
    else
        exports[target_name]:AddBoxZone('house_exit', exitCoords, Config.TargetLength, Config.TargetWidth, {
            name = 'house_exit',
            heading = 90.0,
            debugPoly = Config.ZoneDebug,
            minZ = exitCoords.z - 15.0,
            maxZ = exitCoords.z + 5.0,
        }, {
            options = exitOptions,
            distance = 2.5
        })
    end

    table.insert(self.zones, 'house_exit')
end

function Target:initWardrobe()
    local wardrobe = CurrentHouseData.wardrobe
    if not wardrobe then return Debug('Target:initWardrobe ::: No wardrobe coords') end

    if target_name == 'ox_target' then
        exports.ox_target:addBoxZone({
            name = 'house_wardrobe',
            coords = wardrobe,
            size = vec3(Config.TargetLength or 5.0, Config.TargetWidth or 5.0, 20.0),
            rotation = 90.0,
            debug = Config.ZoneDebug,
            options = {
                {
                    name = 'access_wardrobe',
                    icon = 'fa-solid fa-magnifying-glass',
                    label = i18n.t('target.access_wardrobe'),
                    onSelect = function()
                        openWardrobe()
                    end
                }
            }
        })
    else
        exports[target_name]:AddBoxZone('house_wardrobe', wardrobe, Config.TargetLength, Config.TargetWidth, {
            name = 'house_wardrobe',
            heading = 90.0,
            debugPoly = Config.ZoneDebug,
            minZ = wardrobe.z - 15.0,
            maxZ = wardrobe.z + 5.0,
        }, {
            options = {
                {
                    icon = 'fa-solid fa-magnifying-glass',
                    label = i18n.t('target.access_wardrobe'),
                    action = function()
                        openWardrobe()
                    end,
                    canInteract = function() return true end,
                },
            },
            distance = 2.5
        })
    end
end

function Target:initStash()
    local stash = CurrentHouseData.stash
    if not stash then return Debug('Target:initStash ::: No stash coords') end

    if target_name == 'ox_target' then
        exports.ox_target:addBoxZone({
            name = 'house_stash',
            coords = stash,
            size = vec3(Config.TargetLength or 5.0, Config.TargetWidth or 5.0, 20.0),
            rotation = 90.0,
            debug = Config.ZoneDebug,
            options = {
                {
                    name = 'access_stash',
                    icon = 'fa-solid fa-magnifying-glass',
                    label = i18n.t('target.access_stash'),
                    onSelect = function()
                        if CanAccessStash() then
                            openStash()
                        end
                    end
                },
                {
                    name = 'vault_set_code',
                    icon = 'fa-solid fa-key',
                    label = i18n.t('target.vault_set_code'),
                    canInteract = function()
                        if not CurrentHouseData.isOfficialOwner then return false end
                        local houseData = Config.Houses[CurrentHouse]
                        return table.includes(houseData.upgrades, 'vault')
                    end,
                    onSelect = function()
                        OpenVaultCodeMenu()
                    end
                }
            }
        })
    else
        exports[target_name]:AddBoxZone('house_stash', stash, Config.TargetLength, Config.TargetWidth, {
            name = 'house_stash',
            heading = 90.0,
            debugPoly = Config.ZoneDebug,
            minZ = stash.z - 15.0,
            maxZ = stash.z + 5.0,
        }, {
            options = {
                {
                    icon = 'fa-solid fa-magnifying-glass',
                    label = i18n.t('target.access_stash'),
                    action = function()
                        if CanAccessStash() then
                            openStash()
                        end
                    end,
                    canInteract = function() return true end,
                },
                {
                    icon = 'fa-solid fa-key',
                    label = i18n.t('target.vault_set_code'),
                    action = function()
                        OpenVaultCodeMenu()
                    end,
                    canInteract = function()
                        if not CurrentHouseData.isOfficialOwner then return false end
                        local houseData = Config.Houses[CurrentHouse]
                        return table.includes(houseData.upgrades, 'vault')
                    end,
                }
            },
            distance = 2.5
        })
    end
end

function Target:initLogout()
    local logout = CurrentHouseData.logout
    if not logout then return Debug('Target:initLogout ::: No logout coords') end

    if target_name == 'ox_target' then
        exports.ox_target:addBoxZone({
            name = 'house_logout',
            coords = logout,
            size = vec3(Config.TargetLength or 5.0, Config.TargetWidth or 5.0, 20.0),
            rotation = 90.0,
            debug = Config.ZoneDebug,
            options = {
                {
                    name = 'logout_interaction',
                    icon = 'fa-solid fa-magnifying-glass',
                    label = i18n.t('target.logout_interaction'),
                    onSelect = function()
                        DoScreenFadeOut(250)
                        while not IsScreenFadedOut() do Wait(10) end
                        DespawnInterior(HouseObj, function()
                            WeatherSyncEvent(false)
                            local house = CurrentHouse
                            SetEntityCoords(cache.ped, Config.Houses[house].coords.enter.x, Config.Houses[house].coords.enter.y, Config.Houses[house].coords.enter.z + 0.5)
                            SetEntityHeading(cache.ped, Config.Houses[house].coords.enter.h)
                            inOwned = false
                            TriggerServerEvent('qb-houses:server:LogoutLocation')
                        end)
                    end
                }
            }
        })
    else
        exports[target_name]:AddBoxZone('house_logout', logout, Config.TargetLength, Config.TargetWidth, {
            name = 'house_logout',
            heading = 90.0,
            debugPoly = Config.ZoneDebug,
            minZ = logout.z - 15.0,
            maxZ = logout.z + 5.0,
        }, {
            options = {
                {
                    icon = 'fa-solid fa-magnifying-glass',
                    label = i18n.t('target.logout_interaction'),
                    action = function()
                        DoScreenFadeOut(250)
                        while not IsScreenFadedOut() do Wait(10) end
                        DespawnInterior(HouseObj, function()
                            WeatherSyncEvent(false)
                            local house = CurrentHouse
                            SetEntityCoords(cache.ped, Config.Houses[house].coords.enter.x, Config.Houses[house].coords.enter.y, Config.Houses[house].coords.enter.z + 0.5)
                            SetEntityHeading(cache.ped, Config.Houses[house].coords.enter.h)
                            inOwned = false
                            TriggerServerEvent('qb-houses:server:LogoutLocation')
                        end)
                    end,
                    canInteract = function() return true end,
                },
            },
            distance = 2.5
        })
    end
end

function Target:destroyTablet()
    if target_name == 'ox_target' then
        pcall(function() exports.ox_target:removeZone('house_tablet') end)
    else
        exports[target_name]:RemoveZone('house_tablet')
    end
end

function Target:initTablet()
    self:destroyTablet()
end

function Target:init()
    for k, v in pairs(self.zones) do
        if target_name == 'ox_target' then
            pcall(function() exports.ox_target:removeZone(v) end)
        else
            exports[target_name]:RemoveZone(v)
        end
    end
    self.zones = {}

    if target_name == 'ox_target' then
        pcall(function() exports.ox_target:removeModel(lastMLODoors) end)
    else
        exports[target_name]:RemoveTargetModel(lastMLODoors)
    end

    for k, v in pairs(self.houses) do
        self:initOutside(k)
        self:initMLODoors(k)
    end
end

CreateThread(function()
    if not Config.Cleaning then return end
    if not HousingTarget or not HousingTarget.available() then return end

    while true do
        Wait(1000)

        if not EnteredHouse then goto continue end
        if not CurrentHouseData or not CurrentHouseData.haskey then goto continue end

        for id, junkObj in pairs(junk:getAll()) do
            if junkObj.coords and not junkObj.zone then
                local zoneId = ('housing_junk_%s_%s'):format(EnteredHouse, id)
                junkObj.zone = HousingTarget.addSphereZone(zoneId, junkObj.coords, 1.3, {
                    {
                        name = zoneId,
                        icon = 'fas fa-broom',
                        label = i18n.t('junk.target_clean'),
                        distance = 1.5,
                        onSelect = function()
                            junk:pickup(id, EnteredHouse)
                            if junkObj.zone then
                                HousingTarget.removeZone(junkObj.zone)
                                junkObj.zone = nil
                            end
                        end,
                    },
                })
            end
        end

        ::continue::
    end
end)

function Target:initShower(coords, shellCoords, shellHeading, showerData)
    if not coords then return Debug('Target:initShower ::: No shower coords') end

    if target_name == 'ox_target' then
        exports.ox_target:addBoxZone({
            name = 'house_shower',
            coords = coords,
            size = vec3(Config.TargetLength or 5.0, Config.TargetWidth or 5.0, 20.0),
            rotation = 90.0,
            debug = Config.ZoneDebug,
            options = {
                {
                    name = 'shower_interaction',
                    icon = 'fa-solid fa-shower',
                    label = i18n.t('target.shower_interaction'),
                    canInteract = function() return not common.shower.isInShower end,
                    onSelect = function()
                        common:useShower(shellCoords, shellHeading, showerData)
                    end
                },
                {
                    name = 'shower_exit',
                    icon = 'fa-solid fa-door-open',
                    label = i18n.t('target.shower_exit'),
                    canInteract = function() return common.shower.isInShower end,
                    onSelect = function()
                        common:useShower(shellCoords, shellHeading, showerData)
                    end
                }
            }
        })
    else
        exports[target_name]:AddBoxZone('house_shower', coords, Config.TargetLength, Config.TargetWidth, {
            name = 'house_shower',
            heading = 90.0,
            debugPoly = Config.ZoneDebug,
            minZ = coords.z - 15.0,
            maxZ = coords.z + 5.0,
        }, {
            options = {
                {
                    icon = 'fa-solid fa-shower',
                    label = i18n.t('target.shower_interaction'),
                    action = function()
                        common:useShower(shellCoords, shellHeading, showerData)
                    end,
                    canInteract = function() return not common.shower.isInShower end,
                },
                {
                    icon = 'fa-solid fa-door-open',
                    label = i18n.t('target.shower_exit'),
                    action = function()
                        common:useShower(shellCoords, shellHeading, showerData)
                    end,
                    canInteract = function() return common.shower.isInShower end,
                },
            },
            distance = 2.5
        })
    end
    table.insert(self.zones, 'house_shower')
end

function Target:initSink(coords, shellCoords, shellHeading, sinkData)
    if not coords then return Debug('Target:initSink ::: No sink coords') end

    if target_name == 'ox_target' then
        exports.ox_target:addBoxZone({
            name = 'house_sink',
            coords = coords,
            size = vec3(Config.TargetLength or 5.0, Config.TargetWidth or 5.0, 20.0),
            rotation = 90.0,
            debug = Config.ZoneDebug,
            options = {
                {
                    name = 'sink_interaction',
                    icon = 'fa-solid fa-faucet',
                    label = i18n.t('target.sink_interaction'),
                    onSelect = function()
                        common:useSink(shellCoords, sinkData, shellHeading)
                    end
                }
            }
        })
    else
        exports[target_name]:AddBoxZone('house_sink', coords, Config.TargetLength, Config.TargetWidth, {
            name = 'house_sink',
            heading = 90.0,
            debugPoly = Config.ZoneDebug,
            minZ = coords.z - 15.0,
            maxZ = coords.z + 5.0,
        }, {
            options = {
                {
                    icon = 'fa-solid fa-faucet',
                    label = i18n.t('target.sink_interaction'),
                    action = function()
                        common:useSink(shellCoords, sinkData, shellHeading)
                    end,
                    canInteract = function() return true end,
                },
            },
            distance = 2.5
        })
    end
    table.insert(self.zones, 'house_sink')
end

function Target:initToilet(coords, shellCoords, shellHeading, toiletData)
    if not coords then return Debug('Target:initToilet ::: No toilet coords') end

    if target_name == 'ox_target' then
        exports.ox_target:addBoxZone({
            name = 'house_toilet',
            coords = coords,
            size = vec3(Config.TargetLength or 5.0, Config.TargetWidth or 5.0, 20.0),
            rotation = 90.0,
            debug = Config.ZoneDebug,
            options = {
                {
                    name = 'toilet_interaction',
                    icon = 'fa-solid fa-toilet',
                    label = i18n.t('target.toilet_interaction'),
                    onSelect = function()
                        common:useToilet(shellCoords, toiletData, shellHeading)
                    end
                }
            }
        })
    else
        exports[target_name]:AddBoxZone('house_toilet', coords, Config.TargetLength, Config.TargetWidth, {
            name = 'house_toilet',
            heading = 90.0,
            debugPoly = Config.ZoneDebug,
            minZ = coords.z - 15.0,
            maxZ = coords.z + 5.0,
        }, {
            options = {
                {
                    icon = 'fa-solid fa-toilet',
                    label = i18n.t('target.toilet_interaction'),
                    action = function()
                        common:useToilet(shellCoords, toiletData, shellHeading)
                    end,
                    canInteract = function() return true end,
                },
            },
            distance = 2.5
        })
    end
    table.insert(self.zones, 'house_toilet')
end

function Target:initCooking(coords, recipes)
    if not coords then return Debug('Target:initCooking ::: No cooking coords') end

    if target_name == 'ox_target' then
        exports.ox_target:addBoxZone({
            name = 'house_cooking',
            coords = coords,
            size = vec3(Config.TargetLength or 5.0, Config.TargetWidth or 5.0, 20.0),
            rotation = 90.0,
            debug = Config.ZoneDebug,
            options = {
                {
                    name = 'cooking_interaction',
                    icon = 'fa-solid fa-fire-burner',
                    label = i18n.t('target.cooking_interaction'),
                    onSelect = function()
                        common:openCooking(recipes)
                    end
                }
            }
        })
    else
        exports[target_name]:AddBoxZone('house_cooking', coords, Config.TargetLength, Config.TargetWidth, {
            name = 'house_cooking',
            heading = 90.0,
            debugPoly = Config.ZoneDebug,
            minZ = coords.z - 15.0,
            maxZ = coords.z + 5.0,
        }, {
            options = {
                {
                    icon = 'fa-solid fa-fire-burner',
                    label = i18n.t('target.cooking_interaction'),
                    action = function()
                        common:openCooking(recipes)
                    end,
                    canInteract = function() return true end,
                },
            },
            distance = 2.5
        })
    end
    table.insert(self.zones, 'house_cooking')
end

function Target:initShellInteractions()
    local houseData = Config.Houses[EnteredHouse]
    if not houseData then return end
    if houseData.mlo then return end
    if houseData.ipl then return end
    if not houseData.tier then return end

    local shellData = Config.Shells[houseData.tier]
    if not shellData then return end

    local shellCoords = houseData.coords.shellCoords
    local shellPos = vec3(shellCoords.x, shellCoords.y, shellCoords.z)
    local shellHeading = shellCoords.h or 0.0

    if shellData.shower then
        local showerOffset = shellData.shower.animationOffset or vec4(0.0, 0.0, 0.0, 0.0)
        local showerCoords = GetCoordsWithOffset(vec4(shellPos.x, shellPos.y, shellPos.z, shellHeading), vec3(showerOffset.x, showerOffset.y, showerOffset.z))
        Target:initShower(vec3(showerCoords.x, showerCoords.y, showerCoords.z), shellCoords, shellHeading, shellData.shower)
    end

    if shellData.sink then
        local sinkOffset = shellData.sink.animationOffset or vec4(0.0, 0.0, 0.0, 0.0)
        local sinkCoords = GetCoordsWithOffset(vec4(shellPos.x, shellPos.y, shellPos.z, shellHeading), vec3(sinkOffset.x, sinkOffset.y, sinkOffset.z))
        Target:initSink(vec3(sinkCoords.x, sinkCoords.y, sinkCoords.z), shellCoords, shellHeading, shellData.sink)
    end

    if shellData.toilet then
        local toiletOffset = shellData.toilet.animationOffset or vec4(0.0, 0.0, 0.0, 0.0)
        local toiletCoords = GetCoordsWithOffset(vec4(shellPos.x, shellPos.y, shellPos.z, shellHeading), vec3(toiletOffset.x, toiletOffset.y, toiletOffset.z))
        Target:initToilet(vec3(toiletCoords.x, toiletCoords.y, toiletCoords.z), shellCoords, shellHeading, shellData.toilet)
    end

    if shellData.cooking then
        local cookingOffset = shellData.cooking.animationOffset or vec4(0.0, 0.0, 0.0, 0.0)
        local cookingCoords = GetCoordsWithOffset(vec4(shellPos.x, shellPos.y, shellPos.z, shellHeading), vec3(cookingOffset.x, cookingOffset.y, cookingOffset.z))
        local recipes = shellData.cooking.recipes or Config.CookingRecipes
        Target:initCooking(vec3(cookingCoords.x, cookingCoords.y, cookingCoords.z), recipes)
    end

    Debug('Target:initShellInteractions')
end

function Target:initIplInteractions()
    local houseData = Config.Houses[EnteredHouse]
    if not houseData then return end
    if not houseData.ipl then return end
    if not houseData.ipl.houseName then return end

    local iplData = Config.IplData[houseData.ipl.houseName]
    if not iplData then return end

    local iplCoords = iplData.iplCoords

    if iplData.shower then
        local showerOffset = iplData.shower.animationOffset or vec4(0.0, 0.0, 0.0, 0.0)
        local showerCoords = GetCoordsWithOffset(vec4(iplCoords.x, iplCoords.y, iplCoords.z, 0.0), vec3(showerOffset.x, showerOffset.y, showerOffset.z))
        Target:initShower(vec3(showerCoords.x, showerCoords.y, showerCoords.z), iplCoords, 0.0, iplData.shower)
    end

    if iplData.sink then
        local sinkOffset = iplData.sink.animationOffset or vec4(0.0, 0.0, 0.0, 0.0)
        local sinkCoords = GetCoordsWithOffset(vec4(iplCoords.x, iplCoords.y, iplCoords.z, 0.0), vec3(sinkOffset.x, sinkOffset.y, sinkOffset.z))
        Target:initSink(vec3(sinkCoords.x, sinkCoords.y, sinkCoords.z), iplCoords, 0.0, iplData.sink)
    end

    if iplData.toilet then
        local toiletOffset = iplData.toilet.animationOffset or vec4(0.0, 0.0, 0.0, 0.0)
        local toiletCoords = GetCoordsWithOffset(vec4(iplCoords.x, iplCoords.y, iplCoords.z, 0.0), vec3(toiletOffset.x, toiletOffset.y, toiletOffset.z))
        Target:initToilet(vec3(toiletCoords.x, toiletCoords.y, toiletCoords.z), iplCoords, 0.0, iplData.toilet)
    end

    if iplData.cooking then
        local cookingOffset = iplData.cooking.animationOffset or vec4(0.0, 0.0, 0.0, 0.0)
        local cookingCoords = GetCoordsWithOffset(vec4(iplCoords.x, iplCoords.y, iplCoords.z, 0.0), vec3(cookingOffset.x, cookingOffset.y, cookingOffset.z))
        local recipes = iplData.cooking.recipes or Config.CookingRecipes
        Target:initCooking(vec3(cookingCoords.x, cookingCoords.y, cookingCoords.z), recipes)
    end

    Debug('Target:initIplInteractions')
end

function Target:destroyInteractionZones()
    if target_name == 'ox_target' then
        pcall(function() exports.ox_target:removeZone('house_shower') end)
        pcall(function() exports.ox_target:removeZone('house_sink') end)
        pcall(function() exports.ox_target:removeZone('house_toilet') end)
        pcall(function() exports.ox_target:removeZone('house_cooking') end)
    else
        exports[target_name]:RemoveZone('house_shower')
        exports[target_name]:RemoveZone('house_sink')
        exports[target_name]:RemoveZone('house_toilet')
        exports[target_name]:RemoveZone('house_cooking')
    end
end

function Target:initInsideInteractions()
    if target_name == 'ox_target' then
        pcall(function() exports.ox_target:removeZone('house_wardrobe') end)
        pcall(function() exports.ox_target:removeZone('house_stash') end)
        pcall(function() exports.ox_target:removeZone('house_logout') end)
    else
        exports[target_name]:RemoveZone('house_wardrobe')
        exports[target_name]:RemoveZone('house_stash')
        exports[target_name]:RemoveZone('house_logout')
    end

    Target:destroyTablet()
    Target:destroyInteractionZones()
    Target:initWardrobe()
    Target:initStash()
    Target:initLogout()
    Target:initTablet()
    Target:initShellInteractions()
    Target:initIplInteractions()
    Debug('Target:initInsideInteractions')
end

function Target:formatHouses()
    self.houses = table.filter(self.houses, function(house)
        return not house.apartmentNumber or house.apartmentNumber == 'apt-0'
    end)
end

RegisterNetEvent('housing:initHouses', function(houseConfig)
    Target.houses = houseConfig
    Target:formatHouses()
    Target:init()

    if not modelsRegistered then
        modelsRegistered = true

        if Target.initObjectInteractions then
            Target:initObjectInteractions()
        end

        if Target.initFurnitureInteractions then
            Target:initFurnitureInteractions()
        end
    end
end)
