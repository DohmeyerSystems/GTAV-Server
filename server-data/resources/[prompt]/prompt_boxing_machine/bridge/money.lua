-- ════════════════════════════════════════════════════════════════════════════
--  MONEY BRIDGE (OPEN, server) — the only file that can take money.
--  moneySystem 'auto' uses BigDaddy-Money when installed, else the framework.
--  For anything else, implement CustomCharge below and set moneySystem='custom'.
-- ════════════════════════════════════════════════════════════════════════════
if not IsDuplicityVersion() then return end

Money = {}
local dbg = Boxing.logger('money')
local freeNotified = {}
AddEventHandler('playerDropped', function() freeNotified[source] = nil end)

local function chargeBigDaddy(src, amount, account)
    local ok, raw = pcall(function() return exports['BigDaddy-Money']:GetAccounts(src, src, -1) end)
    local decodeOk, accounts = false, nil
    if ok and raw then
        decodeOk, accounts = pcall(json.decode, raw)
    end
    if not decodeOk or type(accounts) ~= 'table' then return false, 'no_money' end
    local key = account == 'cash' and 'cash' or 'bank'
    if (accounts[key] or 0) < amount then return false, 'no_money' end
    accounts[key] = accounts[key] - amount
    exports['BigDaddy-Money']:UpdateTotals(src, accounts.bank or 0, accounts.cash or 0, accounts.dirty or 0, -1)
    return true
end

local function chargeFramework(src, amount, account)
    if Framework.name == 'qbcore' or Framework.name == 'qbox' then
        local player = Framework.GetPlayer(src)
        if not player then return false, 'no_money' end
        return (player.Functions.RemoveMoney(account, amount, 'boxing-machine') and true or false), 'no_money'
    elseif Framework.name == 'esx' then
        local xPlayer = Framework.GetPlayer(src)
        if not xPlayer then return false, 'no_money' end
        local acc = account == 'cash' and 'money' or account
        local data = xPlayer.getAccount(acc)
        if not data or data.money < amount then return false, 'no_money' end
        xPlayer.removeAccountMoney(acc, amount)
        return true
    end
    return false, 'no_money'
end

function Money.Charge(src, amount, account, reason)
    if not Config.Payment.enabled or not amount or amount <= 0 then return true end

    local sys = Config.Payment.moneySystem or 'auto'
    if sys == 'custom' then
        if not CustomCharge then
            Boxing.error('money', 'moneySystem=custom but CustomCharge is not defined')
            return false, 'no_money'
        end
        local ok, paid = pcall(CustomCharge, src, amount, account, reason)
        return (ok and paid) and true or false, 'no_money'
    end
    if sys == 'bigdaddy' or (sys == 'auto' and GetResourceState('BigDaddy-Money') == 'started') then
        return chargeBigDaddy(src, amount, account)
    end

    -- Framework native — standalone (no framework detected) is free play: no economy
    -- to charge, tell the player once. Anything else charges through chargeFramework.
    if not Framework.name or Framework.name == 'standalone' then
        if not freeNotified[src] then
            freeNotified[src] = true
            TriggerClientEvent('pbx:notify', src, loc('free_play'), 'inform')
        end
        return true
    end

    local ok, err = chargeFramework(src, amount, account)
    if ok then dbg('charged %d (%s) from %d — %s', amount, account, src, tostring(reason)) end
    return ok, err
end

-- function CustomCharge(src, amount, account, reason)
--     return exports.my_money:Remove(src, account, amount)
-- end
