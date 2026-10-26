local config = require 'config.config'

local inventory = config.inventory
if inventory == 'auto' then
    if GetResourceState('ox_inventory') == 'started' then
        inventory = 'ox_inventory'
    elseif GetResourceState('qbx_core') == 'started' or GetResourceState('qb-core') == 'started' then
        inventory = 'qb'
    elseif GetResourceState('es_extended') == 'started' then
        inventory = 'esx'
    end
end

if inventory == 'ox_inventory' then
    function hasInventoryItem(item)
        return exports.ox_inventory:GetItemCount(item) > 0
    end

elseif inventory == 'qb' or inventory == 'qb-inventory' then
    local _QBCore
    local function getItems()
        if GetResourceState('qbx_core') == 'started' then
            return exports.qbx_core:GetPlayerData().items
        end
        _QBCore = _QBCore or exports['qb-core']:GetCoreObject()
        return _QBCore and _QBCore.Functions.GetPlayerData().items
    end

    function hasInventoryItem(item)
        local items = getItems()
        if not items then return false end
        for _, it in pairs(items) do
            if it and it.name == item and (it.amount or 0) > 0 then return true end
        end
        return false
    end

elseif inventory == 'esx' then
    local _ESX
    function hasInventoryItem(item)
        _ESX = _ESX or exports['es_extended']:getSharedObject()
        if not _ESX then return false end
        local found = _ESX.GetInventoryItem(item)
        return found ~= nil and (found.count or 0) > 0
    end

else
    -- No inventory system: the server stores tickets itself and mirrors the
    -- count into a statebag (see the standalone store in config/server.lua).
    function hasInventoryItem(item)
        if item == 'train_ticket' then
            return (LocalPlayer.state.trainTickets or 0) > 0
        end
        return true
    end
end

function notify(msg, type)
    lib.notify({
        description = msg,
        type = type,
    })
end

-- ---------------------------------------------------------------------------
-- Keybinds
-- ---------------------------------------------------------------------------
lib.addKeybind({
    name        = 'train_standup',
    description = 'Stand up from train sit',
    defaultKey  = 'X',
    onPressed   = function() stopSitting() end,
})

-- ---------------------------------------------------------------------------
-- registerInteraction(models, options)
--
-- Registers a model-based interaction using the system defined in
-- config.interaction. All scripts should call this instead of using a
-- target export directly, so switching systems only requires changing
-- one config value.
--
-- @param models   string|string[]  Model name(s) to attach the interaction to
-- @param options  table[]          List of interaction entries:
--   { label, icon?, canInteract?(entity,dist,coords), onSelect(data) }
-- ---------------------------------------------------------------------------

local mode
if config.interaction == 'auto' then
    if GetResourceState('ox_target') == 'started' then
        mode = 'ox_target'
    elseif GetResourceState('qb-target') == 'started' then
        mode = 'qb-target'
    else
        mode = 'textui'
        lib.print.info('No target resource found - using built-in [E] proximity interactions (config.interaction = "textui").')
    end
elseif config.interaction == 'textui' then
    mode = 'textui'
elseif config.interaction == 'ox_target' then
    if GetResourceState('ox_target') ~= 'started' then
        lib.print.warn('ox_target not found, sit interactions will not work! Please install ox_target or set config.interaction to "none" to hide this warning.')
    else
        mode = 'ox_target'
    end
elseif config.interaction == 'qb-target' then
    if GetResourceState('qb-target') ~= 'started' then
        lib.print.warn('qb-target not found, sit interactions will not work! Please install qb-target or set config.interaction to "none" to hide this warning.')
    else
        mode = 'qb-target'
    end
end

-- ---------------------------------------------------------------------------
-- Built-in [E] proximity fallback (mode 'textui') -- needs no target resource,
-- only ox_lib. Scans nearby objects for registered models; when the player is
-- close to the entity's body, shows a TextUI and fires the option on E.
-- ---------------------------------------------------------------------------
local TEXTUI_SCAN_DIST = 15.0 -- train carriage origins can be far from their seats
local TEXTUI_RANGE     = 2.0  -- max distance from the entity's bounding box

local textuiModels = {} ---@type table<number, table[]>  modelHash -> options
local textuiThreadStarted = false

-- Distance from coords to the entity's model bounding box (0 when inside it),
-- so long models like carriages behave like the target-resource raycast would.
local function distanceToEntityBox(entity, coords)
    local bbMin, bbMax = GetModelDimensions(GetEntityModel(entity))
    local off = GetOffsetFromEntityGivenWorldCoords(entity, coords.x, coords.y, coords.z)
    local dx = math.max(bbMin.x - off.x, 0, off.x - bbMax.x)
    local dy = math.max(bbMin.y - off.y, 0, off.y - bbMax.y)
    local dz = math.max(bbMin.z - off.z, 0, off.z - bbMax.z)
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function textuiValidOptions(entity, dist, coords)
    local opts = textuiModels[GetEntityModel(entity)]
    if not opts then return nil end
    local valid
    for _, opt in ipairs(opts) do
        local ok, allowed = true, true
        if opt.canInteract then
            ok, allowed = pcall(opt.canInteract, entity, dist, coords)
        end
        if ok and allowed then
            valid = valid or {}
            valid[#valid + 1] = opt
        end
    end
    return valid
end

-- Registered models span both pools: ticket machines are objects, train
-- carriages (sit) are vehicles.
local function textuiNearbyEntities(pcoords)
    local entities = {}
    for _, v in ipairs(lib.getNearbyObjects(pcoords, TEXTUI_SCAN_DIST)) do
        entities[#entities + 1] = v.object
    end
    for _, v in ipairs(lib.getNearbyVehicles(pcoords, TEXTUI_SCAN_DIST, true)) do
        entities[#entities + 1] = v.vehicle
    end
    return entities
end

local function textuiCandidate()
    local pcoords = GetEntityCoords(cache.ped)
    local best, bestDist, bestOpts
    for _, entity in ipairs(textuiNearbyEntities(pcoords)) do
        if textuiModels[GetEntityModel(entity)] then
            local dist = distanceToEntityBox(entity, pcoords)
            if dist <= TEXTUI_RANGE and (not best or dist < bestDist) then
                local valid = textuiValidOptions(entity, dist, pcoords)
                if valid then
                    best, bestDist, bestOpts = entity, dist, valid
                end
            end
        end
    end
    return best, bestOpts
end

local function textuiStartThread()
    if textuiThreadStarted then return end
    textuiThreadStarted = true
    CreateThread(function()
        while true do
            local entity, options = textuiCandidate()
            if entity then
                local label = options[1].label
                if #options > 1 then
                    label = ('%s (+%d)'):format(label, #options - 1)
                end
                lib.showTextUI(('[E] %s'):format(label))

                local shown = true
                while shown do
                    Wait(0)
                    if not DoesEntityExist(entity) then break end
                    local pcoords = GetEntityCoords(cache.ped)
                    if distanceToEntityBox(entity, pcoords) > TEXTUI_RANGE + 0.5 then break end

                    if IsControlJustPressed(0, 38) then -- E
                        lib.hideTextUI()
                        shown = false
                        local data = { entity = entity, coords = pcoords }
                        if #options == 1 then
                            options[1].onSelect(data) -- may block (e.g. ticket machine view)
                        else
                            local menu = {}
                            for _, opt in ipairs(options) do
                                menu[#menu + 1] = {
                                    title = opt.label,
                                    icon = opt.icon,
                                    onSelect = function() opt.onSelect(data) end,
                                }
                            end
                            lib.registerContext({ id = 'prompt_train_interact', title = 'Train', options = menu })
                            lib.showContext('prompt_train_interact')
                        end
                    end
                end
                if shown then lib.hideTextUI() end
                Wait(300)
            else
                Wait(400)
            end
        end
    end)
end

---@param models  string|string[]
---@param options { label: string, icon?: string, canInteract?: fun(entity:integer, distance:number, coords:vector3):boolean, onSelect: fun(data: table) }[]
function registerInteraction(models, options)
    if mode == 'ox_target'  then
        exports.ox_target:addModel(models, options)
    elseif mode == 'textui' then
        if type(models) ~= 'table' then models = { models } end
        for _, model in ipairs(models) do
            local hash = type(model) == 'string' and joaat(model) or model
            local list = textuiModels[hash]
            if not list then
                list = {}
                textuiModels[hash] = list
            end
            for _, opt in ipairs(options) do
                list[#list + 1] = opt
            end
        end
        textuiStartThread()
    elseif mode == 'qb-target' then
        local translated = {}
        for _, opt in ipairs(options) do
            translated[#translated + 1] = {
                type        = 'client',
                label       = opt.label,
                icon        = opt.icon or 'fas fa-hand-pointer',
                canInteract = opt.canInteract,
                action      = function(entity)
                    opt.onSelect({ entity = entity, coords = GetEntityCoords(entity) })
                end,
            }
        end
        exports['qb-target']:AddTargetModel(models, {
            options  = translated,
            distance = 2.0,
        })
    end
end