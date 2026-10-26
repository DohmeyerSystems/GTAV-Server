local config = require 'config.config_s'
local mainConfig = require 'config.config'
local server = {}
local inventory

-- Showcase / demo mode: per-player virtual bankroll, no real economy. Active when
-- Casino.currency == 'showcase' (config.chipsItem = 'showcase'). Lazy-inits to
-- config.showcaseBalance on first touch; cleared on disconnect.
local showcaseBalance = {}
local function showcaseGet(src)
    if showcaseBalance[src] == nil then
        showcaseBalance[src] = mainConfig.showcaseBalance or 1000000
    end
    return showcaseBalance[src]
end

-- True for the showcase virtual currency, and (while showcase is active) for real
-- money/bank too — so reward paths that pass 'money'/'bank' don't leak real economy.
local function isShowcase(item)
    if item == 'showcase' then return true end
    return Casino ~= nil and Casino.currency == 'showcase' and (item == 'money' or item == 'bank')
end

AddEventHandler('playerDropped', function()
    showcaseBalance[source] = nil
end)

-- Auto-detect the running inventory. First started match wins.
-- Export signatures ported from kq_link (Kuzkay/kq_link, links/inventories/*).
local SUPPORTED_INVENTORIES = { 'ox_inventory', 'qs-inventory', 'ps-inventory', 'codem-inventory', 'qb-inventory' }
for _, inv in ipairs(SUPPORTED_INVENTORIES) do
    if GetResourceState(inv) == 'started' then
        inventory = inv
        break
    end
end

if not inventory then
    lib.print.warn('No supported inventory resource found. Casino will run in cash/bank mode.')
end

-- Item-level adapters. Money ('money') and bank ('bank') are handled by the
-- framework branches in server.inventory below, NOT here.
-- NOTE: qs/ps/codem AddItem return values are not guaranteed booleans across
-- versions — the cashier never trusts these return values; it uses the
-- count-delta verifier (giveChipsVerified) as the source of truth.
local itemAdapters = {
    ['ox_inventory'] = {
        add = function(src, item, amount) return exports.ox_inventory:AddItem(src, item, amount) and true or false end,
        remove = function(src, item, amount) return exports.ox_inventory:RemoveItem(src, item, amount) and true or false end,
        count = function(src, item) return exports.ox_inventory:GetItemCount(src, item) or 0 end,
    },
    ['qb-inventory'] = {
        add = function(src, item, amount) return exports['qb-inventory']:AddItem(src, item, amount) and true or false end,
        remove = function(src, item, amount) return exports['qb-inventory']:RemoveItem(src, item, amount) and true or false end,
        count = function(src, item) return exports['qb-inventory']:GetItemCount(src, item) or 0 end,
    },
    ['qs-inventory'] = {
        add = function(src, item, amount) return exports['qs-inventory']:AddItem(src, item, amount) and true or false end,
        remove = function(src, item, amount) return exports['qs-inventory']:RemoveItem(src, item, amount) and true or false end,
        count = function(src, item) return exports['qs-inventory']:GetItemTotalAmount(src, item) or 0 end,
    },
    ['ps-inventory'] = {
        add = function(src, item, amount) return exports['ps-inventory']:AddItem(src, item, amount) and true or false end,
        remove = function(src, item, amount) return exports['ps-inventory']:RemoveItem(src, item, amount) and true or false end,
        count = function(src, item)
            local items = exports['ps-inventory']:GetItemsByName(src, item) or {}
            local total = 0
            for _, it in pairs(items) do total = total + (it.amount or it.count or 0) end
            return total
        end,
    },
    ['codem-inventory'] = {
        add = function(src, item, amount) return exports['codem-inventory']:AddItem(src, item, amount) and true or false end,
        remove = function(src, item, amount) return exports['codem-inventory']:RemoveItem(src, item, amount) and true or false end,
        count = function(src, item) return exports['codem-inventory']:GetItemsTotalAmount(src, item) or 0 end,
    },
}

-- ox_inventory models money as a normal item named 'money'; qb-family treat
-- cash as framework money. This decides where 'money' is routed.
local function moneyIsItem()
    return inventory == 'ox_inventory'
end

-- CUSTOM FRAMEWORK / MONEY BRIDGE ---------------------------------------------
-- For standalone servers or frameworks that are not auto-detected below
-- (ESX / QBox / QBCore). Implement any of these and they take priority over
-- the built-in branches; leave them nil and nothing changes.
--
--   account is 'money' (cash) or 'bank'.
--   getMoney(source, account)            -> number
--   addMoney(source, account, amount)    -> boolean success
--   removeMoney(source, account, amount) -> boolean success
--   NOTE: when ox_inventory is running, cash is the ox 'money' item, so these
--   are only consulted for 'bank' (and for 'money' on every other setup).
--
--   Item hooks are only needed when chips are an item AND your inventory is
--   not one of the auto-detected ones (ox/qs/ps/codem/qb). Implement all
--   three together — chip deliveries are verified via count before/after.
--   getItemCount(source, item)           -> number
--   addItem(source, item, amount)        -> boolean success
--   removeItem(source, item, amount)     -> boolean success
--
--   getIdentifier(source)                -> string  character id (lucky wheel
--                                           free-spin cooldowns)
--   giveVehicle(source, model, props)    -> lucky wheel vehicle reward; route
--                                           it to your garage system
--
-- Player readiness needs no hook: the client fires ovr_casino:playerReady on
-- start, which sets canUseCasino on ANY framework (access control lives in
-- config_s.lua -> canUseCasino).
server.custom = {
    -- getMoney = function(source, account) return 0 end,
    -- addMoney = function(source, account, amount) return true end,
    -- removeMoney = function(source, account, amount) return true end,

    -- getItemCount = function(source, item) return 0 end,
    -- addItem = function(source, item, amount) return true end,
    -- removeItem = function(source, item, amount) return true end,

    -- getIdentifier = function(source) return GetPlayerIdentifier(source, 0) end,
    -- giveVehicle = function(source, model, props) end,
}

server.inventory = {
    ---@return boolean success
    add = function(source, item, amount)
        if isShowcase(item) then
            showcaseBalance[source] = showcaseGet(source) + amount
            return true
        end
        if item == 'bank' then
            if server.custom.addMoney then
                return server.custom.addMoney(source, 'bank', amount) and true or false
            end
            if server.framework.type == 'ESX' then
                local xPlayer = ESX.GetPlayerFromId(source)
                if xPlayer then xPlayer.addAccountMoney('bank', amount) end
            elseif server.framework.type == 'QBOX' then
                exports.qbx_core:AddMoney(source, 'bank', amount)
            elseif server.framework.type == 'QBCore' then
                local Player = QBCore.Functions.GetPlayer(source)
                if Player then Player.Functions.AddMoney('bank', amount) end
            else
                return false
            end
            return true
        end

        if item == 'money' and not moneyIsItem() then
            if server.custom.addMoney then
                return server.custom.addMoney(source, 'money', amount) and true or false
            end
            if server.framework.type == 'QBCore' then
                local Player = QBCore.Functions.GetPlayer(source)
                if Player then Player.Functions.AddMoney('cash', amount) end
            elseif server.framework.type == 'QBOX' then
                exports.qbx_core:AddMoney(source, 'cash', amount)
            elseif server.framework.type == 'ESX' then
                local xPlayer = ESX.GetPlayerFromId(source)
                if xPlayer then xPlayer.addMoney(amount) end
            else
                return false
            end
            return true
        end

        if server.custom.addItem then
            return server.custom.addItem(source, item, amount) and true or false
        end
        if not inventory then return false end
        return itemAdapters[inventory].add(source, item, amount)
    end,

    ---@return boolean success
    remove = function(source, item, amount)
        if isShowcase(item) then
            showcaseBalance[source] = math.max(0, showcaseGet(source) - amount)
            return true
        end
        if item == 'bank' then
            if server.custom.removeMoney then
                return server.custom.removeMoney(source, 'bank', amount) and true or false
            end
            if server.framework.type == 'ESX' then
                local xPlayer = ESX.GetPlayerFromId(source)
                if xPlayer then xPlayer.removeAccountMoney('bank', amount) end
            elseif server.framework.type == 'QBOX' then
                exports.qbx_core:RemoveMoney(source, 'bank', amount)
            elseif server.framework.type == 'QBCore' then
                local Player = QBCore.Functions.GetPlayer(source)
                if Player then Player.Functions.RemoveMoney('bank', amount) end
            else
                return false
            end
            return true
        end

        if item == 'money' and not moneyIsItem() then
            if server.custom.removeMoney then
                return server.custom.removeMoney(source, 'money', amount) and true or false
            end
            if server.framework.type == 'QBCore' then
                local Player = QBCore.Functions.GetPlayer(source)
                if Player then Player.Functions.RemoveMoney('cash', amount) end
            elseif server.framework.type == 'QBOX' then
                exports.qbx_core:RemoveMoney(source, 'cash', amount)
            elseif server.framework.type == 'ESX' then
                local xPlayer = ESX.GetPlayerFromId(source)
                if xPlayer then xPlayer.removeMoney(amount) end
            else
                return false
            end
            return true
        end

        if server.custom.removeItem then
            return server.custom.removeItem(source, item, amount) and true or false
        end
        if not inventory then return false end
        return itemAdapters[inventory].remove(source, item, amount)
    end,

    ---@return number
    count = function(source, item)
        if isShowcase(item) then
            return showcaseGet(source)
        end
        if item == 'bank' then
            if server.custom.getMoney then
                return server.custom.getMoney(source, 'bank') or 0
            end
            if server.framework.type == 'ESX' then
                local xPlayer = ESX.GetPlayerFromId(source)
                return (xPlayer and xPlayer.getAccount('bank').money) or 0
            elseif server.framework.type == 'QBOX' then
                return exports.qbx_core:GetMoney(source, 'bank') or 0
            elseif server.framework.type == 'QBCore' then
                local Player = QBCore.Functions.GetPlayer(source)
                return (Player and Player.Functions.GetMoney('bank')) or 0
            end
            return 0
        end

        if item == 'money' and not moneyIsItem() then
            if server.custom.getMoney then
                return server.custom.getMoney(source, 'money') or 0
            end
            if server.framework.type == 'QBCore' then
                local Player = QBCore.Functions.GetPlayer(source)
                return (Player and Player.PlayerData.money['cash']) or 0
            elseif server.framework.type == 'QBOX' then
                return exports.qbx_core:GetMoney(source, 'cash') or 0
            elseif server.framework.type == 'ESX' then
                local xPlayer = ESX.GetPlayerFromId(source)
                return (xPlayer and xPlayer.getMoney()) or 0
            end
            return 0
        end

        if server.custom.getItemCount then
            return server.custom.getItemCount(source, item) or 0
        end
        if not inventory then return 0 end
        return itemAdapters[inventory].count(source, item)
    end,

    -- Is this item registered/defined in the inventory's item database?
    -- Only ox_inventory and the QBCore shared registry expose this; everything
    -- else returns true (cannot verify) and relies on the count-delta guard.
    ---@return boolean
    itemExists = function(item)
        if item == 'bank' or item == 'money' then return true end
        if inventory == 'ox_inventory' then
            return exports.ox_inventory:Items(item) ~= nil
        end
        if server.framework.type == 'QBCore' and QBCore then
            -- qb-core stores the key verbatim; qb-inventory looks it up lowercased. Check both.
            return (QBCore.Shared.Items[item] or QBCore.Shared.Items[item:lower()]) ~= nil
        end
        return true
    end,

    getItemLabel = function(item)
        if inventory == 'ox_inventory' then
            local itemData = exports.ox_inventory:Items(item)
            return itemData and itemData.label or nil
        end
        if server.framework.type == 'QBCore' and QBCore then
            local itemData = QBCore.Shared.Items[item:lower()]
            return itemData and itemData.label or nil
        end
        return nil
    end
}

server.framework = {
    ---@param source number
    ---@return string? identifier
    getIdentifier = function(source)
        if server.custom.getIdentifier then
            return server.custom.getIdentifier(source)
        end
        if server.framework.type == 'ESX' then
            local xPlayer = ESX.GetPlayerFromId(source)
            return xPlayer and xPlayer.identifier or nil
        elseif server.framework.type == 'QBOX' then
            local Player = exports.qbx_core:GetPlayer(source)
            return Player and Player.PlayerData.citizenid or nil
        elseif server.framework.type == 'QBCore' then
            local Player = QBCore.Functions.GetPlayer(source)
            return Player and Player.PlayerData.citizenid or nil
        end
    end,
    onPlayerLoaded = function(source)
        local canUseCasino = config.canUseCasino(source) or false
        Player(source).state:set('canUseCasino', canUseCasino, true)
    end
}


if GetResourceState('es_extended') == 'started' then
    server.framework.type = 'ESX'
    ESX = exports['es_extended']:getSharedObject()
    AddEventHandler('esx:playerLoaded', function(playerId)
        server.framework.onPlayerLoaded(playerId)
    end)
elseif GetResourceState('qbx_core') == 'started' then
    server.framework.type = 'QBOX'
    RegisterNetEvent('QBCore:Server:OnPlayerLoaded', function()
        server.framework.onPlayerLoaded(source)
    end)
elseif GetResourceState('qb-core') == 'started' then
    server.framework.type = 'QBCore'
    QBCore = exports['qb-core']:GetCoreObject()
    RegisterNetEvent('QBCore:Server:OnPlayerLoaded', function()
        server.framework.onPlayerLoaded(source)
    end)
else
    server.framework.type = 'none'
    lib.print.warn('No supported framework detected. Some features may not work properly.')
end

-- Universal player-ready fallback: the client fires this on resource start, so
-- canUseCasino gets set on EVERY framework AND on standalone (where no framework
-- playerLoaded event fires). Without it, standalone/showcase joiners can't interact.
RegisterNetEvent('ovr_casino:playerReady', function()
    server.framework.onPlayerLoaded(source)
end)

---@param message string
---@param source number  (-1 or 0 = server-side event)
---@param data table?
server.log = function(message, source, data)
    if not config.logging.enabled then return end

    local playerName = (source and source > 0) and (GetPlayerName(source) or 'Unknown') or 'Server'
    local playerId   = (source and source > 0) and source or -1

    if config.logging.method == 'ox_lib' then
        local tags = {}
        if data then
            for k, v in pairs(data) do
                local val = type(v) == 'table' and json.encode(v) or tostring(v)
                tags[#tags + 1] = k .. '=' .. val
            end
        end
        lib.logger(playerId > 0 and playerId or 'Server', 'CASINO', message, table.unpack(tags))

    elseif config.logging.method == 'discord' then
        if config.logging.discordWebhook == 'your_discord_webhook_here' then
            return lib.print.warn('Discord logging is enabled but no webhook is set. Please set your webhook URL in the config.')
        end
        local fields = {}
        if data then
            for k, v in pairs(data) do
                local val = type(v) == 'table' and json.encode(v) or tostring(v)
                fields[#fields + 1] = { name = k, value = val, inline = true }
            end
        end
        PerformHttpRequest(config.logging.discordWebhook, function() end, 'POST', json.encode({
            embeds = {{
                title = '[CASINO] ' .. message,
                color = 3447003,
                fields = fields,
                footer = { text = playerName .. ' [' .. playerId .. '] • ' .. os.date('%Y-%m-%d %H:%M:%S') }
            }}
        }), { ['Content-Type'] = 'application/json' })

    elseif config.logging.method == 'console' then
        local parts = {}
        if data then
            for k, v in pairs(data) do
                local val = type(v) == 'table' and json.encode(v) or tostring(v)
                parts[#parts + 1] = '^3' .. k .. '^0=^7' .. val .. '^0'
            end
        end

        local playerTag = playerId > 0
            and ('^2' .. playerName .. '^0 ^8[' .. playerId .. ']^0')
            or  '^3[SERVER]^0'

        local dataStr = #parts > 0 and ('^8 { ^0' .. table.concat(parts, '^8, ^0') .. '^8 }^0') or ''

        print(string.format('^5[CASINO]^0 ^8[%s]^0 %s ^8|^0 ^7%s^0%s',
            os.date('%H:%M:%S'),
            playerTag,
            message,
            dataStr
        ))
    elseif config.logging.method == 'custom' then
        -- implement your custom logging method here, for example sending logs to an external service
        -- make sure to include all relevant data in the log, such as player identifiers, reward details, etc.
        -- you can use the message, playerName, playerId and data parameters to construct your log entry
    else
        lib.print.warn('Invalid logging method configured: ' .. tostring(config.logging.method))
    end
end

server.luckywheel = {
    ---@param source number
    ---@return boolean, number? -- can spin, time left for free spin
    checkFreeSpin = function(source)
        local identifier = server.framework.getIdentifier(source) or GetPlayerIdentifier(source, 0)

        if config.luckywheel.freeSpin.saveMethod == 'oxmysql' or (config.luckywheel.freeSpin.saveMethod == 'auto' and GetResourceState('oxmysql') == 'started') then

            local result = exports.oxmysql:single_async('SELECT last_spin FROM casino_luckywheel WHERE identifier = ?', { identifier })
            if result and result.last_spin then
                local lastSpin = result.last_spin
                local cooldown = config.luckywheel.freeSpin.cooldown * 3600 -- convert hours to seconds
                local timePassed = os.time() - lastSpin

                if timePassed >= cooldown then
                    return true, 0
                else
                    return false, cooldown - timePassed
                end
            else
                return true, 0 -- no record, can spin for free
            end
        else
            local freeSpinData = server.luckywheel.freeSpinData[identifier]
            if freeSpinData then
                local lastSpin = freeSpinData.last_spin
                local cooldown = config.luckywheel.freeSpin.cooldown * 3600 -- convert hours to seconds
                local timePassed = os.time() - lastSpin

                if timePassed >= cooldown then
                    return true, 0
                else
                    return false, cooldown - timePassed
                end
            else
                return true, 0 -- no record, can spin for free
            end
        end
    end,

    ---@param source number
    setFreeSpinCooldown = function(source)
        local identifier = server.framework.getIdentifier(source) or GetPlayerIdentifier(source, 0)
        local currentTime = os.time()

        if config.luckywheel.freeSpin.saveMethod == 'oxmysql' or (config.luckywheel.freeSpin.saveMethod == 'auto' and GetResourceState('oxmysql') == 'started') then
            exports.oxmysql:execute('INSERT INTO casino_luckywheel (identifier, last_spin) VALUES (?, ?) ON DUPLICATE KEY UPDATE last_spin = ?', { identifier, currentTime, currentTime })
        else
            server.luckywheel.freeSpinData[identifier] = { last_spin = currentTime }
            SaveResourceFile(cache.resource, 'freeSpinData.json', json.encode(server.luckywheel.freeSpinData), -1)
        end
    end,

    giveVehicle = function(source, model, props)
        if server.custom.giveVehicle then
            return server.custom.giveVehicle(source, model, props)
        end
        if server.framework.type == 'none' then
            return lib.print.error('No supported framework detected. Cannot give vehicle reward.')
        end

        local identifier = server.framework.getIdentifier(source)
        if not identifier then
            return lib.print.error('Could not get player identifier. Cannot give vehicle reward.')
        end

        if server.framework.type == 'ESX' then
            exports.oxmysql:insert_async('INSERT INTO owned_vehicles (owner, plate, vehicle) VALUES (?, ?, ?)', {
                identifier,
                props.plate,
                json.encode({
                    model = model,
                })
            })
        elseif server.framework.type == 'QBOX' and GetResourceState('qbx_vehicles') == 'started' then
            exports.qbx_vehicles:CreatePlayerVehicle({
                model = model,
                citizenid = identifier,
                props = props
            })
        elseif server.framework.type == 'QBCore' or (server.framework.type == 'QBOX' and GetResourceState('qbx_vehicles') ~= 'started') then
            exports.oxmysql:insert_async('INSERT INTO player_vehicles (license, citizenid, hash, mods, plate) VALUES (?, ?, ?, ?, ?)', {
                identifier,
                identifier,
                model,
                json.encode(props or {}),
                props.plate
            })
        end
    end
}

if config.luckywheel.freeSpin.enabled then
    if config.luckywheel.freeSpin.saveMethod == 'oxmysql' or (config.luckywheel.freeSpin.saveMethod == 'auto' and GetResourceState('oxmysql') == 'started') then
        server.luckywheel.saveMethod = 'oxmysql'
        if config.luckywheel.freeSpin.autoCreateTable then
            exports.oxmysql:execute('CREATE TABLE IF NOT EXISTS casino_luckywheel (identifier VARCHAR(255) PRIMARY KEY, last_spin INT)')
        end
    else
        server.luckywheel.saveMethod = 'json'
        server.luckywheel.freeSpinData = {}

        local file = LoadResourceFile(cache.resource, 'freeSpinData.json')
        if file then
            server.luckywheel.freeSpinData = json.decode(file)
        else
            SaveResourceFile(cache.resource, 'freeSpinData.json', '{}', -1)
        end
    end
end

return server