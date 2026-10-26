--[[
    Framework Adapter - Money + Jobs for QBCore/QBox/ESX/Standalone
]]

FrameworkAdapter = {}

local QBCore = nil
local ESX = nil
local framework = nil

local function Debug(...)
    print('[YouTool Framework]', ...)
end

CreateThread(function()
    Wait(500)

    if GetResourceState('qbx_core') == 'started' then
        -- qbx_core has no GetCoreObject export (only its optional qb-core bridge,
        -- off with qbx:enablebridge false), so use its own exports. They return
        -- the same player objects (PlayerData, Functions.AddMoney/RemoveMoney).
        QBCore = { Functions = {
            GetPlayer = function(src) return exports.qbx_core:GetPlayer(src) end,
            GetPlayerByCitizenId = function(cid) return exports.qbx_core:GetPlayerByCitizenId(cid) end,
        } }
        framework = "qbox"
        Debug('Using QBox (qbx_core)')
    elseif GetResourceState('qb-core') == 'started' then
        QBCore = exports['qb-core']:GetCoreObject()
        framework = "qbcore"
        Debug('Using QBCore')
    elseif GetResourceState('es_extended') == 'started' then
        ESX = exports['es_extended']:getSharedObject()
        framework = "esx"
        Debug('Using ESX')
    else
        framework = "standalone"
        Debug('No framework - money/job checks disabled')
    end
end)

function FrameworkAdapter.GetIdentifier(source)
    if not source or source <= 0 then return nil end   -- console/invalid src: no identifier (GetPlayerIdentifierByType(0,...) would crash)
    if framework == "qbcore" or framework == "qbox" then
        local Player = QBCore.Functions.GetPlayer(source)
        if Player then
            return Player.PlayerData.citizenid
        end
    elseif framework == "esx" then
        local xPlayer = ESX.GetPlayerFromId(source)
        if xPlayer then
            return xPlayer.identifier
        end
    end
    return GetPlayerIdentifierByType(source, 'license')
end

-- Resolve a stored identifier (QBCore citizenid / ESX identifier) to a human
-- display name for the terminal UI. Tries the online player first, then the DB;
-- returns nil when unknown or on standalone so callers fall back to the raw id.
function FrameworkAdapter.GetCharacterName(identifier)
    if not identifier or identifier == '' then return nil end
    -- Players choose their own character names: drop < and > so a name can never
    -- become HTML in another player's Staff tab or hire list.
    local function trim(s) return ((tostring(s or '')):gsub('[<>]', '')):match('^%s*(.-)%s*$') end

    if framework == "qbcore" or framework == "qbox" then
        local Player = QBCore.Functions.GetPlayerByCitizenId and QBCore.Functions.GetPlayerByCitizenId(identifier)
        if Player and Player.PlayerData and Player.PlayerData.charinfo then
            local ci = Player.PlayerData.charinfo
            local name = trim((ci.firstname or '') .. ' ' .. (ci.lastname or ''))
            if name ~= '' then return name end
        end
        local ok, row = pcall(MySQL.single.await, 'SELECT charinfo FROM players WHERE citizenid = ?', { identifier })
        if ok and row and row.charinfo then
            local dok, ci = pcall(json.decode, row.charinfo)
            if dok and type(ci) == 'table' then
                local name = trim((ci.firstname or '') .. ' ' .. (ci.lastname or ''))
                if name ~= '' then return name end
            end
        end
    elseif framework == "esx" then
        local xPlayer = ESX.GetPlayerFromIdentifier and ESX.GetPlayerFromIdentifier(identifier)
        if xPlayer and xPlayer.getName then
            local name = trim(xPlayer.getName())
            if name ~= '' then return name end
        end
        local ok, row = pcall(MySQL.single.await, 'SELECT firstname, lastname FROM users WHERE identifier = ?', { identifier })
        if ok and row then
            local name = trim((row.firstname or '') .. ' ' .. (row.lastname or ''))
            if name ~= '' then return name end
        end
    end
    return nil
end

-- ── Money mode (Config.MoneySystem: 'auto' | 'free' | 'custom') ────────────
-- 'free' is what a naked standalone gets: no economy, everything succeeds.
-- 'custom' routes to owner-supplied globals and FAILS CLOSED if they're absent
-- (a missing hook must not hand out free furniture).
local FREE_BALANCE = 999999999
local warned = {}

local function moneyMode()
    local m = Config and Config.MoneySystem
    if m == 'free' or m == 'custom' then return m end
    return 'auto'
end

local function warnOnce(key, msg)
    if warned[key] then return end
    warned[key] = true
    print('[YouTool Money] ' .. msg)
end

function FrameworkAdapter.GetMoney(source, moneyType)
    moneyType = moneyType or "bank"
    local mode = moneyMode()

    if mode == 'free' then return FREE_BALANCE end
    if mode == 'custom' then
        if CustomGetMoney then return tonumber(CustomGetMoney(source, moneyType)) or 0 end
        warnOnce('get', "MoneySystem='custom' but CustomGetMoney() is not defined - treating balance as 0")
        return 0
    end

    if framework == "qbcore" or framework == "qbox" then
        local Player = QBCore.Functions.GetPlayer(source)
        if Player then
            return Player.PlayerData.money[moneyType] or 0
        end
    elseif framework == "esx" then
        local xPlayer = ESX.GetPlayerFromId(source)
        if xPlayer then
            if moneyType == "bank" then
                return xPlayer.getAccount('bank').money or 0
            else
                return xPlayer.getMoney() or 0
            end
        end
    end
    -- 'auto' with no framework = no economy to charge against. A framework that
    -- failed to load (framework still nil) must not hand out free furniture.
    if framework == "standalone" then return FREE_BALANCE end
    return 0
end

function FrameworkAdapter.HasMoney(source, amount, moneyType)
    return FrameworkAdapter.GetMoney(source, moneyType) >= amount
end

function FrameworkAdapter.RemoveMoney(source, amount, moneyType)
    moneyType = moneyType or "bank"
    local mode = moneyMode()

    if mode == 'free' then return true end
    if mode == 'custom' then
        if CustomRemoveMoney then return CustomRemoveMoney(source, amount, moneyType) == true end
        warnOnce('remove', "MoneySystem='custom' but CustomRemoveMoney() is not defined - charge REJECTED")
        return false
    end

    if not FrameworkAdapter.HasMoney(source, amount, moneyType) then
        return false
    end

    if framework == "qbcore" or framework == "qbox" then
        local Player = QBCore.Functions.GetPlayer(source)
        if Player then
            return Player.Functions.RemoveMoney(moneyType, amount, 'youtool-furniture')
        end
    elseif framework == "esx" then
        local xPlayer = ESX.GetPlayerFromId(source)
        if xPlayer then
            if moneyType == "bank" then
                xPlayer.removeAccountMoney('bank', amount)
            else
                xPlayer.removeMoney(amount)
            end
            return true
        end
    elseif framework == "standalone" then
        return true -- Standalone = always succeed
    end

    return false
end

function FrameworkAdapter.AddMoney(source, amount, moneyType)
    moneyType = moneyType or "bank"
    local mode = moneyMode()

    if mode == 'free' then return true end
    if mode == 'custom' then
        if CustomAddMoney then return CustomAddMoney(source, amount, moneyType) == true end
        warnOnce('add', "MoneySystem='custom' but CustomAddMoney() is not defined - payout skipped")
        return false
    end

    if framework == "qbcore" or framework == "qbox" then
        local Player = QBCore.Functions.GetPlayer(source)
        if Player then
            return Player.Functions.AddMoney(moneyType, amount, 'youtool-furniture-refund')
        end
    elseif framework == "esx" then
        local xPlayer = ESX.GetPlayerFromId(source)
        if xPlayer then
            if moneyType == "bank" then
                xPlayer.addAccountMoney('bank', amount)
            else
                xPlayer.addMoney(amount)
            end
            return true
        end
    elseif framework == "standalone" then
        return true -- Standalone = always succeed
    end

    return false
end

function FrameworkAdapter.GetFramework()
    return framework or "unknown"
end

Debug('Framework adapter loaded')
