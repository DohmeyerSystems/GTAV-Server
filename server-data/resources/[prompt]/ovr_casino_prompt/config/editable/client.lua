---@class vector3
---@field x number
---@field y number
---@field z number


local config = require 'config.config'
local interaction, inventory, currentTextUientity
local textUIentities = {}
local textUIpeds = {}
local registeredEntities = {}

local function getTextUIEntry(entity)
    return textUIentities[entity] or textUIpeds[entity]
end
client = {}

if config.interaction == 'ox_target' and GetResourceState('ox_target') == 'started' then
    interaction = 'ox_target'
elseif config.interaction == 'qb-target' and GetResourceState('qb-target') == 'started' then
    interaction = 'qb-target'
elseif config.interaction == 'textUI' then
    interaction = 'textUI'
elseif config.interaction == 'custom' then
    interaction = 'custom'
elseif config.interaction == 'auto' then
    if GetResourceState('ox_target') == 'started' then
        interaction = 'ox_target'
    elseif GetResourceState('qb-target') == 'started' then
        interaction = 'qb-target'
    else
        interaction = 'textUI'
    end
else
    lib.print.error('Invalid interaction type in config: ' .. config.interaction)
    return
end

if interaction == 'textUI' then
    lib.addKeybind({
        name = 'ovr_casino-interact',
        description = 'Interact with casino games',
        defaultKey = 'E',
        onPressed = function()
            local entry = currentTextUientity and getTextUIEntry(currentTextUientity)
            if not entry then return end
            lib.hideTextUI()
            entry.onSelect()
            lib.showTextUI(entry.label)
        end
    })
end

if GetResourceState('ox_inventory') == 'started' then
    inventory = 'ox_inventory'
elseif GetResourceState('qb-inventory') == 'started' and GetResourceState('qb-core') == 'started' then
    inventory = 'qb-inventory'
    QBCore = exports['qb-core']:GetCoreObject()
else
    lib.print.warn('No supported inventory resource found!')
end

local function toQbOptions(options)
    local out = {}
    for _, opt in ipairs(options) do
        table.insert(out, {
            icon = opt.icon,
            label = opt.label,
            canInteract = opt.canInteract,
            action = opt.onSelect,
        })
    end
    return out
end

local function buildTextUISelect(options)
    if #options == 1 then
        return function()
            if not options[1].canInteract or options[1].canInteract() then
                options[1].onSelect()
            end
        end
    end

    return function()
        local p = promise.new()
        local ctxOptions = {}
        for _, opt in ipairs(options) do
            table.insert(ctxOptions, {
                title = opt.label,
                icon = opt.icon,
                onSelect = function()
                    opt.onSelect()
                    p:resolve()
                end,
                disabled = opt.canInteract and not opt.canInteract(),
            })
        end
        lib.registerContext({ id = 'ev_casino_ctx', title = 'Casino', options = ctxOptions, onExit = function() p:resolve() end })
        lib.showContext('ev_casino_ctx')
        return Citizen.Await(p)
    end
end

local function textUILabel(options)
    if #options == 1 then return '[E] - ' .. options[1].label end
    return '[E] - ' .. locale('interact')
end

local textUIThreadRunning = false
local function ensureTextUIThread()
    if textUIThreadRunning then return end
    textUIThreadRunning = true

    CreateThread(function()
        local shown = false

        while next(textUIentities) or next(textUIpeds) do
            local playerCoords = GetEntityCoords(cache.ped)
            local nearest, nearestDist = nil, math.huge

            if next(textUIentities) then
                for _, data in ipairs(lib.getNearbyObjects(playerCoords, 2.5)) do
                    if textUIentities[data.object] then
                        local dist = #(playerCoords - data.coords)
                        if dist < nearestDist then
                            nearestDist = dist
                            nearest = data.object
                        end
                    end
                end
            end

            if next(textUIpeds) then
                for _, data in ipairs(lib.getNearbyPeds(playerCoords, 2.5)) do
                    if textUIpeds[data.ped] then
                        local dist = #(playerCoords - data.coords)
                        if dist < nearestDist then
                            nearestDist = dist
                            nearest = data.ped
                        end
                    end
                end
            end

            if nearest ~= currentTextUientity then
                if shown then lib.hideTextUI(); shown = false end

                local entry = nearest and getTextUIEntry(nearest)
                if entry then
                    lib.showTextUI(entry.label)
                    shown = true
                end

                currentTextUientity = nearest
            end

            Wait(400)
        end

        if shown then lib.hideTextUI() end
        textUIThreadRunning = false
    end)
end


-- CUSTOM INTERACTION BACKEND (config.interaction = 'custom') -------------------
-- Wire the casino to any target/interaction system by implementing these four
-- functions. options is an array of:
--   { name: string, icon: string, label: string, distance?: number,
--     onSelect: function, canInteract?: function }
-- The defaults print an error so a misconfigured 'custom' setup is visible
-- in F8/console instead of silently registering nothing.
local customInteraction = {
    addEntity = function(entity, options)
        lib.print.error('config.interaction = "custom" but customInteraction.addEntity is not implemented (config/editable/client.lua)')
    end,
    removeEntity = function(entity) end,
    addSphere = function(id, coords, radius, options)
        lib.print.error('config.interaction = "custom" but customInteraction.addSphere is not implemented (config/editable/client.lua)')
    end,
    removeSphere = function(id) end,
    -- Optional: called with false when a casino game starts and true when it
    -- ends (mirror of ox_target disableTargeting / qb-target AllowTargeting).
    setTargetingEnabled = nil,
}

---@param entity number
---@param options {name: string, icon: string, label: string, onSelect: function, canInteract?: function, distance?: number}  -- array of {name, icon, label, onSelect, canInteract?, distance?}
local function addEntityOptions(entity, options)
    if interaction == 'ox_target' then
        if registeredEntities[entity] then
            exports.ox_target:removeLocalEntity(entity)
        end
        registeredEntities[entity] = true
        exports.ox_target:addLocalEntity(entity, options)

    elseif interaction == 'qb-target' then
        exports['qb-target']:AddTargetEntity(entity, {
            options = toQbOptions(options),
            distance = (options[1] and options[1].distance) or 2.0,
        })

    elseif interaction == 'textUI' then
        local data = { label = textUILabel(options), onSelect = buildTextUISelect(options) }
        if IsEntityAPed(entity) then
            textUIpeds[entity] = data
        else
            textUIentities[entity] = data
        end
        ensureTextUIThread()
    elseif interaction == 'custom' then
        customInteraction.addEntity(entity, options)
    end
end

---@param entity number
local function removeEntityOptions(entity)
    if interaction == 'ox_target' then
        registeredEntities[entity] = nil
        exports.ox_target:removeLocalEntity(entity)
    elseif interaction == 'qb-target' then
        exports['qb-target']:RemoveTargetEntity(entity)
    elseif interaction == 'textUI' then
        textUIentities[entity] = nil
        textUIpeds[entity] = nil
    elseif interaction == 'custom' then
        customInteraction.removeEntity(entity)
    end
end

---@param id string      unique zone id
---@param coords vector3
---@param radius number
---@param options table
local function addSphereOptions(id, coords, radius, options)
    if interaction == 'ox_target' then
        exports.ox_target:addSphereZone({
            coords = coords,
            radius = radius,
            options = options,
        })
    elseif interaction == 'qb-target' then
        exports['qb-target']:AddCircleZone(id, coords, radius, {
            name = id
        }, {
            options = toQbOptions(options),
            distance = 2.0,
        })
    elseif interaction == 'textUI' then
        local label      = textUILabel(options)
        local onSelect   = buildTextUISelect(options)

        lib.points.new({
            coords = coords,
            distance = radius + 2.0,
            onEnter = function() lib.showTextUI(label) end,
            nearby = function(self)
                if IsControlJustPressed(0, 38) and self.isClosest then
                    lib.hideTextUI()
                    onSelect()
                    lib.showTextUI(label)
                end
            end,
            onExit = function() lib.hideTextUI() end
        })
    elseif interaction == 'custom' then
        customInteraction.addSphere(id, coords, radius, options)
    end
end

---@param id string
local function removeSphereOptions(id)
    if interaction == 'ox_target' then
        exports.ox_target:removeSphereZone(id)
    elseif interaction == 'qb-target' then
        exports['qb-target']:RemoveZone(id)
    elseif interaction == 'custom' then
        customInteraction.removeSphere(id)
    end
end

---@param message string
---@param type? 'error' | 'success' | 'info'
client.notify = function(message, type)
    lib.notify({
        title = 'Casino',
        description = message,
        type = type,
    })
end

client.interaction = {
    ---@param entity number | number[]
    ---@param gameType string
    ---@param onSelect function
    setup = function(entity, gameType, onSelect)
        local entities = type(entity) == 'table' and entity or { entity }
        for _, ent in ipairs(entities) do
            addEntityOptions(ent, {
                {
                    name = 'ovr_casino-' .. gameType .. '-interact',
                    icon = 'fa-solid fa-hand-pointer',
                    label = locale(gameType .. '.start'),
                    distance = 2,
                    onSelect = onSelect,
                    canInteract = function() return LocalPlayer.state.canUseCasino end,
                }
            })
        end
    end,

    ---@param entity number | number[]
    unload = function(entity)
        local entities = type(entity) == 'table' and entity or { entity }
        for _, ent in ipairs(entities) do
            removeEntityOptions(ent)
        end
    end,

    type = interaction
}

client.inventory = {
    count = function(item)
        return lib.callback.await('ovr_casino:getItemCount', false, item) or 0
    end
}

client.onGameEnter = function()
    LocalPlayer.state:set('invBusy', true, false)
    LocalPlayer.state:set('canUseWeapons', false, false)
    if interaction == 'ox_target' then
        exports.ox_target:disableTargeting(true)
    elseif interaction == 'qb-target' then
        exports['qb-target']:AllowTargeting(false)
    elseif interaction == 'custom' and customInteraction.setTargetingEnabled then
        customInteraction.setTargetingEnabled(false)
    end
end

client.onGameExit = function()
    LocalPlayer.state:set('invBusy', false, false)
    LocalPlayer.state:set('canUseWeapons', true, false)
    if interaction == 'ox_target' then
        exports.ox_target:disableTargeting(false)
    elseif interaction == 'qb-target' then
        exports['qb-target']:AllowTargeting(true)
    elseif interaction == 'custom' and customInteraction.setTargetingEnabled then
        customInteraction.setTargetingEnabled(true)
    end
end

--[[
    client.drunk.apply(toxication)

    Called every time the player drinks. `toxication` is the amount added to the
    drunk level (configured per-drink in config.lua → bar.drinks[n].toxication).

    Return TRUE  → skip the built-in GTA drunk effects (cam shake, postfx, walk clipset).
    Return FALSE → run the built-in effects normally (default behaviour).
]]
client.drunk = {
    apply = function(_toxication)
        return false -- use built-in GTA drunk effects
    end
}


---@param data {coords: vector3, id: string, onBuy: fun(amount: number), onSell: fun(amount: number)}
function setupCashierInteraction(data)
    addSphereOptions(data.id, data.coords, 0.5, {
        {
            name = data.id .. ':buy',
            icon = 'fas fa-info-circle',
            label = locale('cashier.buy'),
            canInteract = function() return LocalPlayer.state.canUseCasino or false end,
            onSelect = function()
                local max = client.inventory.count('money')
                local input = lib.inputDialog(locale('cashier.buy'), {
                    { type = 'number', label = locale('cashier.amount'), description = locale('cashier.current_money') .. ': ' .. formatMoney(max) .. ' | ' .. locale('cashier.chips_value') .. ': ' .. formatMoney(config.chipsValue), min = 1, max = max, icon = 'fas fa-coins', required = true },
                })
                if not input then return end
                data.onBuy(tonumber(input[1]))
            end,
        },
        {
            name = data.id .. ':sell',
            icon = 'fas fa-cash-register',
            label = locale('cashier.sell'),
            canInteract = function() return LocalPlayer.state.canUseCasino or false end,
            onSelect = function()
                local max = client.inventory.count(config.chipsItem)
                local input = lib.inputDialog(locale('cashier.sell'), {
                    { type = 'number', label = locale('cashier.amount'), min = 1, max = max, description = locale('cashier.current_chips') .. ': ' .. formatMoney(max) .. ' | ' .. locale('cashier.chips_value') .. ': ' .. formatMoney(config.chipsValue), icon = 'fas fa-coins', required = true },
                })
                if not input then return end
                data.onSell(tonumber(input[1]))
            end,
        },
    })
end

---@param enter vector3
---@param exit vector3
---@param onTeleportRequest fun(isEntering: boolean)
function setupTeleportInteractions(enter, exit, onTeleportRequest)
    addSphereOptions('ovr_casino:teleport:enter', enter, 0.5, {
        {
            name = 'ovr_casino:teleport:enter',
            icon = 'fas fa-door-open',
            label = locale('teleport.enter'),
            canInteract = function() return LocalPlayer.state.canUseCasino or false end,
            onSelect = function() onTeleportRequest(true) end,
        }
    })
    addSphereOptions('ovr_casino:teleport:exit', exit, 0.5, {
        {
            name = 'ovr_casino:teleport:exit',
            icon = 'fas fa-door-closed',
            label = locale('teleport.exit'),
            canInteract = function() return LocalPlayer.state.canUseCasino or false end,
            onSelect = function() onTeleportRequest(false) end,
        }
    })
end

---@param entity number
---@param onSelect fun(drink: number)
function setupBarInteractions(entity, onSelect)
    local options = {}
    for i, drink in pairs(config.bar.drinks) do
        table.insert(options, {
            name = 'ovr_casino:bar:drink:' .. drink.label,
            icon = 'fa-solid fa-cocktail',
            label = drink.label .. ' (' .. formatMoney(drink.price) .. ')',
            canInteract = function() return LocalPlayer.state.canUseCasino or false end,
            onSelect = function() onSelect(i) end,
        })
    end
    addEntityOptions(entity, options)
end

function cleanupBarInteractions(entity)
    removeEntityOptions(entity)
end

AddStateBagChangeHandler('isDead', 'player:' .. cache.serverId, function(_, _, value)
    if value then TriggerEvent('ovr_casino:forceClose') end
end)

AddStateBagChangeHandler('isHandcuffed', 'player:' .. cache.serverId, function(_, _, value)
    if value then TriggerEvent('ovr_casino:forceClose') end
end)