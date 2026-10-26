local config = require 'config.config'
local framework, inventory = 'none', 'none'

local FRAMEWORK_RESOURCE_NAMES = {
    qbx = 'qbx_core',
    qb  = 'qb-core',
    esx = 'es_extended',
}

local INVENTORY_RESOURCE_NAMES = {
    ox_inventory  = 'ox_inventory',
    ['qb-inventory'] = 'qb-inventory',
    ps_inventory  = 'ps-inventory',
}

if config.framework == 'auto' then
    for name, resource in pairs(FRAMEWORK_RESOURCE_NAMES) do
        if GetResourceState(resource) == 'started' then
            framework = name
            break
        end
    end
elseif FRAMEWORK_RESOURCE_NAMES[config.framework] then
    if GetResourceState(FRAMEWORK_RESOURCE_NAMES[config.framework]) == 'started' then
        framework = config.framework
    else
        lib.print.error(('Configured framework "%s" not found or not started!'):format(config.framework))
    end
end

if framework == 'none' and (config.framework ~= 'none' and config.framework ~= 'auto') then
    lib.print.error('Could not detect configured framework!')
end

if framework == 'qb' then
    QBCore = exports['qb-core']:GetCoreObject()
elseif framework == 'esx' then
    ESX = exports['es_extended']:getSharedObject()
end

if config.inventory == 'auto' then
    for name, resource in pairs(INVENTORY_RESOURCE_NAMES) do
        if GetResourceState(resource) == 'started' then
            inventory = name
            break
        end
    end
    if inventory == 'none' and framework == 'esx' then
        inventory = 'esx'
    end
elseif config.inventory ~= 'none' then
    inventory = config.inventory
end

-- ---------------------------------------------------------------------------
-- Standalone ticket store (inventory = 'none')
-- No inventory resource: the script stores tickets itself, keyed by player
-- identifier, persisted to standalone_tickets.json so they survive restarts
-- and reconnects. Tickets expire 24h after purchase.
-- ---------------------------------------------------------------------------
local Standalone

if inventory == 'none' then
    lib.print.info('No inventory detected - tickets will be stored by the script itself (standalone_tickets.json).')

    local FILE = 'standalone_tickets.json'
    local TICKET_TTL = 24 * 60 * 60
    local store = {}

    local raw = LoadResourceFile(GetCurrentResourceName(), FILE)
    if raw then
        local ok, data = pcall(json.decode, raw)
        if ok and type(data) == 'table' then store = data end
    end

    local function save()
        SaveResourceFile(GetCurrentResourceName(), FILE, json.encode(store), -1)
    end

    local function getIdentifier(source)
        return GetPlayerIdentifierByType(source, 'license')
            or GetPlayerIdentifierByType(source, 'fivem')
            or GetPlayerIdentifierByType(source, 'ip')
    end

    local function getItems(source, item)
        local id = getIdentifier(source)
        if not id then return nil end
        store[id] = store[id] or {}
        store[id][item] = store[id][item] or {}
        local list = store[id][item]

        local now, pruned = os.time(), false
        for i = #list, 1, -1 do
            if (list[i].date or 0) + TICKET_TTL < now then
                table.remove(list, i)
                pruned = true
            end
        end
        if pruned then save() end

        return list
    end

    -- Mirror the ticket count into a statebag so the client-side door gate
    -- (hasInventoryItem in config/client.lua) can check it without callbacks.
    local function syncTicketState(source)
        local list = getItems(source, 'train_ticket')
        Player(source).state:set('trainTickets', list and #list or 0, true)
    end

    Standalone = {
        add = function(source, item, count, metadata)
            local list = getItems(source, item)
            if not list then return false end
            for _ = 1, count or 1 do
                list[#list + 1] = { date = os.time(), metadata = metadata }
            end
            save()
            if item == 'train_ticket' then syncTicketState(source) end
            return true
        end,
        has = function(source, item)
            local list = getItems(source, item)
            return list ~= nil and #list > 0
        end,
        remove = function(source, item, count)
            local list = getItems(source, item)
            if not list or #list == 0 then return false end
            for _ = 1, math.min(count or 1, #list) do
                table.remove(list, 1) -- oldest first
            end
            save()
            if item == 'train_ticket' then syncTicketState(source) end
            return true
        end,
        latest = function(source, item)
            local list = getItems(source, item)
            local entry = list and list[#list]
            return entry and entry.metadata and entry.metadata.ticket or nil
        end,
    }

    AddEventHandler('prompt_train:onPlayerSpawned', function(source)
        syncTicketState(source)
    end)

    for _, ply in ipairs(GetPlayers()) do
        syncTicketState(tonumber(ply))
    end

    -- No usable inventory item in standalone, so let players re-view their
    -- latest ticket with a command.
    RegisterCommand('trainticket', function(source)
        if source == 0 then return end
        local ticket = Standalone.latest(source, 'train_ticket')
        if ticket then showTicket(source, ticket) end
    end, false)
end

Bridge = {}

if framework == 'qbx' then 
    function Bridge.getPlayerName(source)
        local Player = exports.qbx_core:GetPlayer(source)
        if not Player then return 'Unknown' end

        local ci = Player.PlayerData.charinfo
        local name = ci.firstname .. ' ' .. ci.lastname
        return name or 'Unknown'
    end
elseif framework == 'qb' then
    function Bridge.getPlayerName(source)
        local Player = QBCore.Functions.GetPlayer(source)
        if not Player then return 'Unknown' end
        local ci = Player.PlayerData.charinfo
        local name = ci.firstname .. ' ' .. ci.lastname
        return name or 'Unknown'
    end
elseif framework == 'esx' then
    function Bridge.getPlayerName(source)
        local xPlayer = ESX.GetPlayerFromId(source)
        return xPlayer and xPlayer.getName() or 'Unknown'
    end
else
    function Bridge.getPlayerName(source)
        return GetPlayerName(source) or 'Unknown'
    end
end

if inventory == 'ox_inventory' then
    function Bridge.addItem(source, item, count, metadata)
        return exports.ox_inventory:AddItem(source, item, count, metadata) and true or false
    end
elseif inventory == 'qb-inventory' or inventory == 'ps_inventory' then
    function Bridge.addItem(source, item, count, metadata)
        local Player = QBCore.Functions.GetPlayer(source)
        if not Player then return false end
        return Player.Functions.AddItem(item, count, false, metadata)
    end
elseif inventory == 'esx' then
    function Bridge.addItem(source, item, count, _metadata)
        local xPlayer = ESX.GetPlayerFromId(source)
        if not xPlayer then return false end
        xPlayer.addInventoryItem(item, count)
        return true
    end
else
    function Bridge.addItem(source, item, count, metadata)
        return Standalone.add(source, item, count, metadata)
    end
end

if inventory == 'ox_inventory' then
    function Bridge.hasItem(source, item)
        local count = exports.ox_inventory:GetItemCount(source, item)
        return count ~= nil and count > 0
    end
elseif inventory == 'qb-inventory' or inventory == 'ps_inventory' then
    function Bridge.hasItem(source, item)
        local Player = QBCore.Functions.GetPlayer(source)
        if not Player then return false end
        local found = Player.Functions.GetItemByName(item)
        return found ~= nil and (found.amount or 0) > 0
    end
elseif inventory == 'esx' then
    function Bridge.hasItem(source, item)
        local xPlayer = ESX.GetPlayerFromId(source)
        if not xPlayer then return false end
        local inv_item = xPlayer.getInventoryItem(item)
        return inv_item ~= nil and (inv_item.count or 0) > 0
    end
else
    function Bridge.hasItem(source, item)
        return Standalone.has(source, item)
    end
end

if inventory == 'ox_inventory' then
    function Bridge.removeItem(source, item, count)
        return exports.ox_inventory:RemoveItem(source, item, count or 1) and true or false
    end
elseif inventory == 'qb-inventory' or inventory == 'ps_inventory' then
    function Bridge.removeItem(source, item, count)
        local Player = QBCore.Functions.GetPlayer(source)
        if not Player then return false end
        return Player.Functions.RemoveItem(item, count or 1) and true or false
    end
elseif inventory == 'esx' then
    function Bridge.removeItem(source, item, count)
        local xPlayer = ESX.GetPlayerFromId(source)
        if not xPlayer then return false end
        xPlayer.removeInventoryItem(item, count or 1)
        return true
    end
else
    function Bridge.removeItem(source, item, count)
        return Standalone.remove(source, item, count)
    end
end

if framework == 'qbx' then
    function Bridge.removePayment(source, amount)
        return exports.qbx_core:RemoveMoney(source, config.paymentMethod, amount, 'train-ticket')
    end
elseif framework == 'qb' then
    function Bridge.removePayment(source, amount)
        local Player = QBCore.Functions.GetPlayer(source)
        if not Player then return false end
        return Player.Functions.RemoveMoney(config.paymentMethod, amount, 'train-ticket')
    end
elseif framework == 'esx' then
    function Bridge.removePayment(source, amount)
        local xPlayer = ESX.GetPlayerFromId(source)
        if not xPlayer then return false end
        if config.paymentMethod == 'cash' then
            if xPlayer.getMoney() < amount then return false end
            xPlayer.removeMoney(amount, 'train-ticket')
            return true
        elseif config.paymentMethod == 'bank' then
            if xPlayer.getAccounts().bank.money < amount then return false end
            xPlayer.removeAccountMoney('bank', amount, 'train-ticket')
            return true
        end

        return false
    end
else
    function Bridge.removePayment(_source, _amount)
        lib.print.warn('removePayment called but no framework is configured.')
        return true
    end
end

if framework == 'qbx' or framework == 'qb' then
    RegisterNetEvent('QBCore:Server:OnPlayerLoaded', function()
        TriggerEvent('prompt_train:onPlayerSpawned', source)
    end)
elseif framework == 'esx' then
    AddEventHandler('esx:playerLoaded', function(src)
        TriggerEvent('prompt_train:onPlayerSpawned', src)
    end)
else
    local spawnedPlayers = {}
    RegisterNetEvent('playerJoining', function()
        TriggerEvent('prompt_train:waitForPlayerToSpawn', source)
    end)

    RegisterNetEvent('prompt_train:playerSpawned', function()
        if spawnedPlayers[source] then return end
        spawnedPlayers[source] = true
        TriggerEvent('prompt_train:onPlayerSpawned', source)
    end)
end

if framework == 'qbx' then
    exports.qbx_core:CreateUseableItem('train_ticket', function(source, item)
        local ticket = item.metadata and item.metadata.ticket
        if not ticket then return end
        showTicket(source, ticket)
    end)
elseif framework == 'qb' then
    QBCore.Functions.CreateUseableItem('train_ticket', function(source, item)
        local ticket = item.metadata and item.metadata.ticket
        if not ticket then return end
        showTicket(source, ticket)
    end)
elseif framework == 'esx' then
    ESX.RegisterUsableItem('train_ticket', function(source, item)
        local ticket = item.metadata and item.metadata.ticket
        if not ticket then return end
        showTicket(source, ticket)
    end)
end