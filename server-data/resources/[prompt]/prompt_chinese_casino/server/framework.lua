-- Server-side framework detection + access control
-- Follows the same pattern as prompt_logistics_corp

fw = nil
QBCore = nil
ESX = nil

local hasOxInventory = false
local hasQbInventory = false

-- ============================================
-- Framework Detection
-- ============================================

CreateThread(function()
    Wait(500) -- let framework resources finish starting

    if Config.framework ~= 'auto' then
        fw = Config.framework
    elseif GetResourceState('qbx_core') == 'started' then
        fw = 'qbox'
    elseif GetResourceState('qb-core') == 'started' then
        fw = 'qbcore'
    elseif GetResourceState('es_extended') == 'started' then
        fw = 'esx'
    else
        fw = 'standalone'
    end

    if fw == 'qbcore' then
        QBCore = exports['qb-core']:GetCoreObject()
    elseif fw == 'qbox' then
        -- qbox uses qbx_core exports directly
    elseif fw == 'esx' then
        ESX = exports['es_extended']:getSharedObject()
    end

    -- Detect inventory system
    hasOxInventory = GetResourceState('ox_inventory') == 'started'
    hasQbInventory = GetResourceState('qb-inventory') == 'started'

    if Config.debug then
        print(('[chinese_casino] Framework: %s | ox_inventory: %s | qb-inventory: %s'):format(
            fw,
            tostring(hasOxInventory),
            tostring(hasQbInventory)
        ))
    end
end)

-- ============================================
-- Player Data Helpers
-- ============================================

---@param source number
---@return {name: string, grade: number, onDuty: boolean}|nil
local function GetPlayerJob(source)
    if fw == 'qbcore' then
        local Player = QBCore and QBCore.Functions.GetPlayer(source)
        if not Player then return nil end
        local job = Player.PlayerData.job
        return { name = job.name, grade = (job.grade and job.grade.level) or 0, onDuty = job.onduty }

    elseif fw == 'qbox' then
        local Player = exports.qbx_core:GetPlayer(source)
        if not Player then return nil end
        local job = Player.PlayerData.job
        return { name = job.name, grade = (job.grade and job.grade.level) or 0, onDuty = job.onduty }

    elseif fw == 'esx' then
        local xPlayer = ESX.GetPlayerFromId(source)
        if not xPlayer then return nil end
        return { name = xPlayer.job.name, grade = xPlayer.job.grade, onDuty = true }

    elseif fw == 'standalone' then
        return { name = 'unknown', grade = 0, onDuty = true }
    end

    return nil
end

---@param source number
---@param itemName string
---@return boolean
local function HasItem(source, itemName)
    if hasOxInventory then
        local count = exports.ox_inventory:Search(source, 'count', itemName)
        return count and count > 0
    elseif hasQbInventory then
        return exports['qb-inventory']:HasItem(source, itemName)
    else
        if Config.debug then
            print('[chinese_casino] No supported inventory system detected for item check')
        end
        return false
    end
end

-- ============================================
-- Access Control
-- ============================================

---@param source number
---@return boolean allowed, string? denyReason
function CanPlayerUseElevator(source)
    local access = Config.access

    -- Job check
    if access.job.enabled then
        local job = GetPlayerJob(source)
        if not job then
            return false, 'Unable to verify job'
        end

        local jobAllowed = false
        for _, allowedJob in ipairs(access.job.jobs) do
            if job.name == allowedJob then
                jobAllowed = true
                break
            end
        end

        if not jobAllowed then
            return false, 'You don\'t have access to this elevator'
        end

        if access.job.requireOnDuty and not job.onDuty then
            return false, 'You must be on duty'
        end
    end

    -- Item check
    if access.item.enabled then
        if not HasItem(source, access.item.itemName) then
            return false, ('You need a %s'):format(access.item.itemName)
        end
    end

    -- Custom check
    if access.custom.enabled then
        if not CustomAccessCheck(source) then
            return false, 'Access denied'
        end
    end

    return true
end

-- ============================================
-- Money System
-- ============================================

---@param source number
---@param amount number
---@param moneyType string 'cash' | 'bank'
---@param reason string
---@return boolean success
function RemovePlayerMoney(source, amount, moneyType, reason)
    if amount <= 0 then return true end

    -- Custom payment system
    if Config.dancers.moneySystem == 'custom' then
        return CustomDancerPayment(source, amount, moneyType, reason)
    end

    if fw == 'qbcore' then
        local Player = QBCore and QBCore.Functions.GetPlayer(source)
        if not Player then return false end
        return Player.Functions.RemoveMoney(moneyType, amount, reason)

    elseif fw == 'qbox' then
        local Player = exports.qbx_core:GetPlayer(source)
        if not Player then return false end
        return Player.Functions.RemoveMoney(moneyType, amount, reason)

    elseif fw == 'esx' then
        local xPlayer = ESX.GetPlayerFromId(source)
        if not xPlayer then return false end
        if moneyType == 'bank' then
            local current = xPlayer.getAccount('bank')
            if current and current.money >= amount then
                xPlayer.removeAccountMoney('bank', amount)
                return true
            end
            return false
        else
            if xPlayer.getMoney() >= amount then
                xPlayer.removeMoney(amount)
                return true
            end
            return false
        end

    elseif fw == 'standalone' then
        -- Standalone: override CustomDancerPayment in server/custom_check.lua
        if Config.debug then
            print('[chinese_casino] Standalone: no money system — allowing free')
        end
        return true
    end

    return false
end

-- ============================================
-- Callback: client asks "can I use the elevator?"
-- ============================================

if GetResourceState('ox_lib') == 'started' then
    lib.callback.register('chinese_casino:canUse', function(source)
        local allowed, reason = CanPlayerUseElevator(source)
        return allowed, reason
    end)
else
    RegisterNetEvent('chinese_casino:checkAccess', function()
        local src = source
        local allowed, reason = CanPlayerUseElevator(src)
        TriggerClientEvent('chinese_casino:accessResult', src, allowed, reason)
    end)
end
