---------------------------------------------------------------------
-- FRAMEWORK ADAPTER -----------------------------------------------
-- Runs server-side only. Auto-detects QBCore / QBox / ESX, or
-- falls back to standalone so you can wire in your own system.
---------------------------------------------------------------------
if not IsDuplicityVersion() then return end  -- server-only guard

fw      = nil   -- resolved framework name (global for cross-file access)
QBCore  = nil   -- global for cross-file access
ESX     = nil   -- global for cross-file access

local moneySys      = 'auto'  -- resolved money system override
local hasOkokBank   = false   -- okokBankingV2 transaction logging

local L = Config.Locale

local function SDbg(msg)
    if Config.debug then print('[Logistics Money] ' .. msg) end
end

-- Get player identifier for okokBankingV2 transaction logging
local function GetPlayerCitizenId(src)
    if fw == 'qbcore' then
        local Player = QBCore and QBCore.Functions.GetPlayer(src)
        return Player and Player.PlayerData.citizenid
    elseif fw == 'qbox' then
        local Player = exports.qbx_core:GetPlayer(src)
        return Player and Player.PlayerData.citizenid
    elseif fw == 'esx' then
        local xPlayer = ESX.GetPlayerFromId(src)
        return xPlayer and xPlayer.identifier
    end
    return nil
end

CreateThread(function()
    Wait(500)  -- let all framework resources finish starting

    -- honour a manual override from config, otherwise auto-detect
    if Config.framework and Config.framework ~= 'auto' then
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
    elseif fw == 'esx' then
        ESX = exports['es_extended']:getSharedObject()
    end

    -- Resolve money system override
    local cfgMs = Config.moneySystem or 'auto'
    if cfgMs ~= 'auto' then
        moneySys = cfgMs
    elseif GetResourceState('BigDaddy-Money') == 'started' then
        moneySys = 'bigdaddy'
    else
        moneySys = 'auto' -- fall back to framework-native money
    end

    -- Detect okokBankingV2 for transaction logging (works alongside any money system)
    local okokCfg = Config.okokBankingLogs
    if okokCfg == true or okokCfg == 'true' then
        hasOkokBank = true
    elseif okokCfg ~= false and okokCfg ~= 'false' then
        -- 'auto' or nil: detect at runtime
        if GetResourceState('okokBanking') == 'started' then
            hasOkokBank = true
        end
    end

    SDbg('Payment framework: ' .. fw .. ' | Money system: ' .. moneySys
        .. ' | okokBanking logs: ' .. tostring(hasOkokBank))
    SDbg('Money enabled=' .. tostring(Config.money and Config.money.enabled)
        .. ' payPerBox=' .. tostring(Config.money and Config.money.payPerBoxPackaged)
        .. ' payPerPallet=' .. tostring(Config.money and Config.money.payPerPalletMoved)
        .. ' moneyType=' .. tostring(Config.moneyType))
    SDbg('Job restriction enabled=' .. tostring(Config.jobRestriction and Config.jobRestriction.enabled))
    SDbg('Economy mode=' .. tostring(Config.economy and Config.economy.mode))
end)

-- Get player's character name (not Windows username)
function GetFrameworkPlayerName(source)
    local response

    if fw == 'qbox' then
        local Player = exports.qbx_core:GetPlayer(source)
        if Player then
            response = Player.PlayerData.charinfo.firstname .. ' ' .. Player.PlayerData.charinfo.lastname
        end
    elseif fw == 'qbcore' then
        local Player = QBCore and QBCore.Functions.GetPlayer(source)
        if Player then
            response = Player.PlayerData.charinfo.firstname .. ' ' .. Player.PlayerData.charinfo.lastname
        end
    elseif fw == 'esx' then
        local Player = ESX.GetPlayerFromId(source)
        if Player then
            response = Player.get('firstName') .. ' ' .. Player.get('lastName')
        end
    end

    if not response then
        response = GetPlayerName(source) or 'Unknown'
    end

    return response
end

-- Forward declaration (defined below, after ProcessPayment)
PassesJobCheck = nil  -- global, used by server.lua and server_truck_delivery.lua

---------------------------------------------------------------------
-- GLOBAL: process a payment for a player --------------------------
---------------------------------------------------------------------
function ProcessPayment(source, amount, reason)
    if not Config.money or not Config.money.enabled then return end
    if amount <= 0 then return end
    if not PassesJobCheck(source) then
        local cfg = Config.jobRestriction
        TriggerClientEvent('ox_lib:notify', source, {
            description = L.jobRestrictionBlocked or ('You need the "%s" job to get paid here.'):format(cfg and cfg.jobName or '?'),
            type = 'error',
            duration = 5000,
        })
        return
    end

    local moneyType = Config.moneyType or 'bank'
    local paid = false

    -- ── Standalone money system (overrides framework) ────────────
    if moneySys == 'bigdaddy' then
        local data = exports['BigDaddy-Money']:GetAccounts(source, source, -1)
        local accounts = json.decode(data)
        if accounts then
            local newBank = accounts.bank or 0
            local newCash = accounts.cash or 0
            local dirty  = accounts.dirty or 0
            if moneyType == 'bank' then
                newBank = newBank + amount
            else
                newCash = newCash + amount
            end
            exports['BigDaddy-Money']:UpdateTotals(source, newBank, newCash, dirty, -1)
            paid = true
        end

    elseif moneySys == 'custom' then
        if CustomAddMoney then CustomAddMoney(source, amount, moneyType, reason) end
        paid = true
    end

    -- ── Framework-native money (when no standalone override) ─────
    if not paid then
        if fw == 'qbcore' then
            local Player = QBCore and QBCore.Functions.GetPlayer(source)
            if Player then
                Player.Functions.AddMoney(moneyType, amount, reason)
                paid = true
            end
        elseif fw == 'qbox' then
            local Player = exports.qbx_core:GetPlayer(source)
            if Player then
                Player.Functions.AddMoney(moneyType, amount, reason)
                paid = true
            end
        elseif fw == 'esx' then
            local xPlayer = ESX.GetPlayerFromId(source)
            if xPlayer then
                if moneyType == 'bank' then
                    xPlayer.addAccountMoney('bank', amount)
                else
                    xPlayer.addMoney(amount)
                end
                paid = true
            end
        elseif fw == 'standalone' then
            -- paste your money call here (see comments in original AddMoney)
        end
    end

    if not paid then
        SDbg('ProcessPayment: FAILED src=' .. tostring(source) .. ' $' .. amount .. ' (' .. tostring(reason) .. ') — player not found or no money system')
        return
    end

    -- ── okokBankingV2 transaction logging ────────────────────────
    if hasOkokBank then
        local citizenId = GetPlayerCitizenId(source)
        if citizenId then
            exports['okokBanking']:AddTransaction(citizenId, {
                sender_identifier = 'logistics',
                sender_name       = L.transactionSenderName or 'Prompt Logistics Corp',
                receiver_identifier = citizenId,
                receiver_name     = GetPlayerName(source) or 'Player',
                value             = amount,
                type              = 'deposit',
                reason            = reason or L.transactionReason or 'Logistics Payment',
            }, source)
        end
    end

    -- Notify client (skip for truck delivery — jobEnded event handles that notification)
    if reason ~= 'Truck Delivery' then
        TriggerClientEvent('prompt_logistics:paymentReceived', source, amount, reason)
    end
    TriggerLogisticsEvent('paymentProcessed', source, amount, reason, Config.moneyType or 'bank')
    SDbg('ProcessPayment: paid src=' .. tostring(source) .. ' $' .. amount .. ' (' .. tostring(reason) .. ')')
end

---------------------------------------------------------------------
-- INTERNAL: job restriction check ---------------------------------
---------------------------------------------------------------------
PassesJobCheck = function(source)
    local cfg = Config.jobRestriction
    if not cfg or not cfg.enabled then return true end  -- restriction off

    -- Framework not yet detected (500ms startup race)
    if not fw then
        SDbg('[JobCheck] BLOCKED src=' .. tostring(source) .. ' — framework not yet detected (startup race)')
        return false
    end

    local jobName, onDuty

    if fw == 'qbcore' then
        local Player = QBCore and QBCore.Functions.GetPlayer(source)
        if not Player then
            SDbg('[JobCheck] BLOCKED src=' .. tostring(source) .. ' — player object nil (qbcore)')
            return false
        end
        local job = Player.PlayerData.job
        jobName = job and job.name
        onDuty = job and job.onduty

    elseif fw == 'qbox' then
        local Player = exports.qbx_core:GetPlayer(source)
        if not Player then
            SDbg('[JobCheck] BLOCKED src=' .. tostring(source) .. ' — player object nil (qbox)')
            return false
        end
        local job = Player.PlayerData.job
        jobName = job and job.name
        onDuty = job and job.onduty

    elseif fw == 'esx' then
        local xPlayer = ESX.GetPlayerFromId(source)
        if not xPlayer then
            SDbg('[JobCheck] BLOCKED src=' .. tostring(source) .. ' — player object nil (esx)')
            return false
        end
        jobName = xPlayer.job and xPlayer.job.name
        onDuty = true  -- ESX has no native on-duty flag

    elseif fw == 'standalone' then
        return true  -- no way to verify without a framework
    else
        SDbg('[JobCheck] BLOCKED src=' .. tostring(source) .. ' — unknown framework: ' .. tostring(fw))
        return false
    end

    if jobName ~= cfg.jobName then
        SDbg('[JobCheck] BLOCKED src=' .. tostring(source) .. ' — job "' .. tostring(jobName) .. '" ~= required "' .. tostring(cfg.jobName) .. '"')
        return false
    end

    if cfg.requireOnDuty and not onDuty then
        SDbg('[JobCheck] BLOCKED src=' .. tostring(source) .. ' — not on duty (job=' .. tostring(jobName) .. ')')
        return false
    end

    return true
end

---------------------------------------------------------------------
-- EVENT: pay player -----------------------------------------------
-- payType: 'box'    — a box finished the conveyor
--          'pallet' — a forklift pallet was delivered
-- Anti-cheat: validates active session + rate limiting
---------------------------------------------------------------------
RegisterNetEvent("prompt_logistics:PayPlayer", function(payType)
    local src = source
    SDbg('PayPlayer: src=' .. tostring(src) .. ' payType=' .. tostring(payType))

    local now = GetGameTimer()

    if payType == 'box' then
        -- Must be at a packing station (set by setStationState)
        if not activePackers[src] then
            print('[Logistics] PayPlayer: REJECTED src=' .. src .. ' box payment without active packing session')
            return
        end
        -- Rate limit
        if activePackers[src].lastBoxTime + BOX_COOLDOWN_MS > now then
            print('[Logistics] PayPlayer: REJECTED src=' .. src .. ' box rate limited (cooldown=' .. BOX_COOLDOWN_MS .. 'ms)')
            return
        end
        activePackers[src].lastBoxTime = now

        local amount = Config.money and Config.money.payPerBoxPackaged or 0
        ProcessPayment(src, amount, 'Box Packed')

    elseif payType == 'pallet' then
        -- Must have an active forklift job (set by registerForklift)
        if not activeForkliftJobs[src] then
            SDbg('PayPlayer: REJECTED src=' .. src .. ' pallet payment without active forklift job')
            return
        end
        -- Rate limit
        if not activeForkliftRS[src] then activeForkliftRS[src] = { lastPalletTime = 0 } end
        if activeForkliftRS[src].lastPalletTime + PALLET_COOLDOWN_MS > now then
            SDbg('PayPlayer: REJECTED src=' .. src .. ' pallet rate limited')
            return
        end
        activeForkliftRS[src].lastPalletTime = now

        local amount = Config.money and Config.money.payPerPalletMoved or 0
        ProcessPayment(src, amount, 'Pallet Delivered')
        TriggerLogisticsEvent('palletMoved', src, amount)
    else
        SDbg('PayPlayer: REJECTED unknown payType "' .. tostring(payType) .. '"')
    end
end)
