--[[
    server/framework.lua
    Framework adapter — auto-detect QBCore / QBox / ESX / standalone
]]

Framework = {}

local detected = 'standalone'
local QBCore, ESX = nil, nil
local resolvedCurrency = 'freeplay'  -- startup snapshot for the banner / GetCurrencyMode; live resolution is in resolveDetailed()

---------------------------------------------------------------
-- Detection
---------------------------------------------------------------
local function detectFramework()
    local cfgFw = Config.Framework or 'auto'

    if cfgFw ~= 'auto' then
        -- Explicit config — validate the resource is running
        if cfgFw == 'qbox' and GetResourceState('qbx_core') == 'started' then
            detected = 'qbox'
        elseif (cfgFw == 'qbcore' or cfgFw == 'qbox') and GetResourceState('qb-core') == 'started' then
            detected = 'qbcore'
        elseif cfgFw == 'esx' and GetResourceState('es_extended') == 'started' then
            detected = 'esx'
        elseif cfgFw == 'standalone' then
            detected = 'standalone'
        else
            print(('[prompt_poker] ^1WARNING: Config says "%s" but resource not found. Falling back to standalone.^0'):format(cfgFw))
            detected = 'standalone'
        end
    else
        -- Auto-detect: check resource state first, never call exports blindly
        if GetResourceState('qbx_core') == 'started' then
            detected = 'qbox'
        elseif GetResourceState('qb-core') == 'started' then
            detected = 'qbcore'
        elseif GetResourceState('es_extended') == 'started' then
            detected = 'esx'
        else
            detected = 'standalone'
        end
    end

    -- Only call exports AFTER confirming the resource is running
    if detected == 'qbcore' then
        QBCore = exports['qb-core']:GetCoreObject()
    elseif detected == 'qbox' then
        -- qbox uses qbx_core exports directly, no GetCoreObject needed
    elseif detected == 'esx' then
        ESX = exports['es_extended']:getSharedObject()
    end

    local freePlayNote = Config.Defaults.freePlay and ' ^3(freePlay enabled — no money ops)^0' or ''
    print(('[prompt_poker] ^2Framework: %s^0%s'):format(detected, freePlayNote))
end

---------------------------------------------------------------
-- Money helpers — QBCore / QBox
---------------------------------------------------------------
local function qbGetPlayer(src)
    if not QBCore then return nil end
    return QBCore.Functions.GetPlayer(tonumber(src))
end

---------------------------------------------------------------
-- Money helpers — ESX
---------------------------------------------------------------
local function esxGetPlayer(src)
    if not ESX then return nil end
    return ESX.GetPlayerFromId(tonumber(src))
end

---------------------------------------------------------------
-- Public API
---------------------------------------------------------------

local function dbg(msg, ...)
    if not Config.Debug then return end
    print(('[prompt_poker:framework] ' .. msg):format(...))
end

--- Read the casino's live, server-published currency state.
--- Returns nil when ovr_casino_prompt isn't running or hasn't resolved yet.
---@return table|nil
local function casinoState()
    if GetResourceState('ovr_casino_prompt') ~= 'started' then return nil end
    local currency = GlobalState.casinoCurrency
    if currency == nil then return nil end -- casino hasn't finished resolving yet
    return { usingChips = GlobalState.casinoUsingChips == true, currency = currency }
end

--- Is any supported inventory running? (needed for chip-item modes)
local function hasInventory()
    return GetResourceState('ox_inventory') == 'started'
        or GetResourceState('qs-inventory') == 'started'
        or GetResourceState('ps-inventory') == 'started'
        or GetResourceState('codem-inventory') == 'started'
        or GetResourceState('qb-inventory') == 'started'
end

--- Resolve the effective currency for a table, LIVE (re-evaluated each call so it
--- tracks the casino even if the casino starts after this resource).
---@param tableId number|nil
---@return string mode 'free'|'casino_chips'|'money', string|nil item, string|nil account
local function resolveDetailed(tableId)
    if Config.Defaults.freePlay then return 'free' end

    -- Per-table override wins over the global mode (unless it's 'auto')
    local tableSetting
    if tableId and getTableSetting then
        tableSetting = getTableSetting(tableId, 'currencyMode')
    end
    local want = (tableSetting and tableSetting ~= 'auto') and tableSetting or (Config.CurrencyMode or 'auto')

    -- AUTO: mirror the casino when present; else framework money; else free.
    if want == 'auto' then
        local cs = casinoState()
        if cs then
            if cs.usingChips and hasInventory() then
                return 'casino_chips', cs.currency
            end
            if detected ~= 'standalone' then
                return 'money', nil, (cs.currency == 'bank') and 'bank' or 'cash'
            end
            return 'free'
        end
        if detected ~= 'standalone' then
            return 'money', nil, (Config.MoneyType == 'bank') and 'bank' or 'cash'
        end
        return 'free'
    end

    -- Explicit casino_chips
    if want == 'casino_chips' then
        if not hasInventory() then return 'free' end
        local cs = casinoState()
        local item = (cs and cs.usingChips and cs.currency) or Config.CasinoChipsItem or 'casino_chips'
        return 'casino_chips', item
    end

    -- Explicit money (cash-only poker, with or without the casino present)
    if want == 'money' then
        if detected == 'standalone' then return 'free' end
        return 'money', nil, (Config.MoneyType == 'bank') and 'bank' or 'cash'
    end

    if want == 'free' or want == 'freeplay' then return 'free' end
    return 'free'
end

--- Public: resolve just the mode string ('free'|'casino_chips'|'money').
--- Kept for the client/NUI tableInfo payload.
---@param tableId number|nil
---@return string
function Framework.ResolveTableCurrency(tableId)
    return (resolveDetailed(tableId))
end

--- Inventory helpers (shared by HasMoney/AddMoney/RemoveMoney).
--- Detection order and signatures mirror the casino wrapper so both pick the same item.
local function invCount(src, item)
    if GetResourceState('ox_inventory') == 'started' then
        return exports.ox_inventory:GetItemCount(src, item) or 0
    elseif GetResourceState('qs-inventory') == 'started' then
        return exports['qs-inventory']:GetItemTotalAmount(src, item) or 0
    elseif GetResourceState('ps-inventory') == 'started' then
        local items = exports['ps-inventory']:GetItemsByName(src, item) or {}
        local total = 0
        for _, it in pairs(items) do total = total + (it.amount or it.count or 0) end
        return total
    elseif GetResourceState('codem-inventory') == 'started' then
        return exports['codem-inventory']:GetItemsTotalAmount(src, item) or 0
    elseif GetResourceState('qb-inventory') == 'started' then
        return exports['qb-inventory']:GetItemCount(src, item) or 0
    end
    return 0
end

local function invAdd(src, item, amount)
    if GetResourceState('ox_inventory') == 'started' then
        return exports.ox_inventory:AddItem(src, item, amount) and true or false
    elseif GetResourceState('qs-inventory') == 'started' then
        return exports['qs-inventory']:AddItem(src, item, amount) and true or false
    elseif GetResourceState('ps-inventory') == 'started' then
        return exports['ps-inventory']:AddItem(src, item, amount) and true or false
    elseif GetResourceState('codem-inventory') == 'started' then
        return exports['codem-inventory']:AddItem(src, item, amount) and true or false
    elseif GetResourceState('qb-inventory') == 'started' then
        return exports['qb-inventory']:AddItem(src, item, amount) and true or false
    end
    return false
end

local function invRemove(src, item, amount)
    if GetResourceState('ox_inventory') == 'started' then
        return exports.ox_inventory:RemoveItem(src, item, amount) and true or false
    elseif GetResourceState('qs-inventory') == 'started' then
        return exports['qs-inventory']:RemoveItem(src, item, amount) and true or false
    elseif GetResourceState('ps-inventory') == 'started' then
        return exports['ps-inventory']:RemoveItem(src, item, amount) and true or false
    elseif GetResourceState('codem-inventory') == 'started' then
        return exports['codem-inventory']:RemoveItem(src, item, amount) and true or false
    elseif GetResourceState('qb-inventory') == 'started' then
        return exports['qb-inventory']:RemoveItem(src, item, amount) and true or false
    end
    return false
end

function Framework.AddMoney(src, amount, tableId, reason)
    amount = math.floor(amount)
    if amount <= 0 then return false end

    local mode, item, account = resolveDetailed(tableId)
    dbg('AddMoney — src=%d amount=%d mode=%s tableId=%s', src, amount, mode, tostring(tableId or '?'))

    if mode == 'free' then return true end

    if mode == 'casino_chips' then
        local ok = invAdd(src, item, amount)
        dbg('AddMoney casino_chips(%s) — src=%d amount=%d ok=%s', tostring(item), src, amount, tostring(ok))
        return ok
    end

    reason = reason or 'poker_winnings'
    if detected == 'qbcore' then
        local p = qbGetPlayer(src)
        if not p then return false end
        return p.Functions.AddMoney(account, amount, reason)
    elseif detected == 'qbox' then
        return exports.qbx_core:AddMoney(src, account, amount, reason)
    elseif detected == 'esx' then
        local xPlayer = esxGetPlayer(src)
        if not xPlayer then return false end
        if account == 'bank' then
            xPlayer.addAccountMoney('bank', amount, reason)
        else
            xPlayer.addMoney(amount, reason)
        end
        return true
    end
    return true
end

function Framework.RemoveMoney(src, amount, tableId, reason)
    amount = math.floor(amount)
    if amount <= 0 then return false end

    local mode, item, account = resolveDetailed(tableId)
    dbg('RemoveMoney — src=%d amount=%d mode=%s tableId=%s', src, amount, mode, tostring(tableId or '?'))

    if mode == 'free' then return true end

    if mode == 'casino_chips' then
        local ok = invRemove(src, item, amount)
        dbg('RemoveMoney casino_chips(%s) — src=%d amount=%d ok=%s', tostring(item), src, amount, tostring(ok))
        return ok
    end

    reason = reason or 'poker_buyin'
    if detected == 'qbcore' then
        local p = qbGetPlayer(src)
        if not p then return false end
        return p.Functions.RemoveMoney(account, amount, reason)
    elseif detected == 'qbox' then
        return exports.qbx_core:RemoveMoney(src, account, amount, reason)
    elseif detected == 'esx' then
        local xPlayer = esxGetPlayer(src)
        if not xPlayer then return false end
        if account == 'bank' then
            xPlayer.removeAccountMoney('bank', amount, reason)
        else
            xPlayer.removeMoney(amount, reason)
        end
        return true
    end
    return true
end

function Framework.HasMoney(src, amount, tableId)
    amount = math.floor(amount)
    if amount <= 0 then return true end

    local mode, item, account = resolveDetailed(tableId)

    if mode == 'free' then
        dbg('HasMoney — src=%d amount=%d mode=free → true', src, amount)
        return true
    end

    if mode == 'casino_chips' then
        local count = invCount(src, item)
        dbg('HasMoney casino_chips(%s) — src=%d need=%d have=%d', tostring(item), src, amount, count)
        return count >= amount
    end

    if detected == 'qbcore' then
        local p = qbGetPlayer(src)
        if not p then return false end
        local bal = p.PlayerData.money[account] or 0
        dbg('HasMoney money(qb:%s) — src=%d need=%d have=%d', account, src, amount, bal)
        return bal >= amount
    elseif detected == 'qbox' then
        local bal = exports.qbx_core:GetMoney(src, account) or 0
        dbg('HasMoney money(qbox:%s) — src=%d need=%d have=%d', account, src, amount, bal)
        return bal >= amount
    elseif detected == 'esx' then
        local xPlayer = esxGetPlayer(src)
        if not xPlayer then return false end
        local bal
        if account == 'bank' then
            bal = (xPlayer.getAccount('bank') and xPlayer.getAccount('bank').money) or 0
        else
            bal = xPlayer.getMoney() or 0
        end
        dbg('HasMoney money(esx:%s) — src=%d need=%d have=%d', account, src, amount, bal)
        return bal >= amount
    end

    dbg('HasMoney — src=%d standalone, returning true', src)
    return true
end

--- Get a display name for the player
---@param src number
---@return string
function Framework.GetPlayerName(src)
    src = tonumber(src)
    if not src then return 'Unknown' end

    if detected == 'qbcore' then
        local p = qbGetPlayer(src)
        if p then
            local cd = p.PlayerData.charinfo
            if cd then return (cd.firstname or '') .. ' ' .. (cd.lastname or '') end
        end
    elseif detected == 'esx' then
        local xPlayer = esxGetPlayer(src)
        if xPlayer then return xPlayer.getName() or GetPlayerName(src) or 'Unknown' end
    end

    return GetPlayerName(src) or ('Player_' .. src)
end

--- Get a unique identifier for the player
---@param src number
---@return string|nil
function Framework.GetPlayerIdentifier(src)
    src = tonumber(src)
    if not src then return nil end

    if detected == 'qbcore' then
        local p = qbGetPlayer(src)
        if p then return p.PlayerData.citizenid end
    elseif detected == 'esx' then
        local xPlayer = esxGetPlayer(src)
        if xPlayer then return xPlayer.getIdentifier() end
    end

    -- Fallback: FiveM license identifier
    for i = 0, GetNumPlayerIdentifiers(src) - 1 do
        local id = GetPlayerIdentifier(src, i)
        if id and id:find('^license:') then
            return id
        end
    end
    return 'src:' .. tostring(src)
end

--- Get detected framework name
---@return string
function Framework.GetName()
    return detected
end

--- Get resolved currency mode
---@return string
function Framework.GetCurrencyMode()
    return resolvedCurrency
end

--- Spendable balance of the resolved currency for a table context (read-only).
--- Uses the same resolution as the money functions so it always counts the right thing.
---@param src number
---@param tableId number|nil
---@return number balance, string mode, string label
function Framework.GetBalance(src, tableId)
    local mode, item, account = resolveDetailed(tableId)
    if mode == 'casino_chips' then
        return invCount(src, item), mode, 'item:' .. tostring(item)
    elseif mode == 'money' then
        if detected == 'qbcore' then
            local p = qbGetPlayer(src)
            return ((p and p.PlayerData.money[account]) or 0), mode, 'money:' .. account
        elseif detected == 'qbox' then
            return (exports.qbx_core:GetMoney(src, account) or 0), mode, 'money:' .. account
        elseif detected == 'esx' then
            local xp = esxGetPlayer(src)
            local bal = 0
            if xp then
                if account == 'bank' then
                    bal = (xp.getAccount('bank') and xp.getAccount('bank').money) or 0
                else
                    bal = xp.getMoney() or 0
                end
            end
            return bal, mode, 'money:' .. account
        end
        return 0, mode, 'money:' .. tostring(account)
    end
    return 0, 'free', 'free'
end

---------------------------------------------------------------
-- Currency mode detection (startup banner snapshot; live truth is resolveDetailed)
---------------------------------------------------------------

local function detectCurrencyMode()
    local mode = Config.CurrencyMode or 'auto'

    local hasCasino   = GetResourceState('ovr_casino_prompt') == 'started'
    local invName
    for _, inv in ipairs({ 'ox_inventory', 'qs-inventory', 'ps-inventory', 'codem-inventory', 'qb-inventory' }) do
        if GetResourceState(inv) == 'started' then invName = inv break end
    end
    local hasInventory = invName ~= nil

    print('[prompt_poker] ┌─────────────────────────────────────')
    print('[prompt_poker] │ Economy Detection')
    print('[prompt_poker] │')
    print(('[prompt_poker] │  Framework:    %s'):format(detected))
    print(('[prompt_poker] │  Inventory:    %s'):format(invName or '^1NOT FOUND^0'))
    print(('[prompt_poker] │  Casino:       %s'):format(hasCasino and '^2ovr_casino_prompt^0' or '^3not running^0'))
    print(('[prompt_poker] │  Config mode:  %s'):format(mode))

    if mode == 'auto' then
        if hasCasino and hasInventory then
            resolvedCurrency = 'casino_chips'
            print(('[prompt_poker] │  ^2→ CASINO CHIPS mode^0 (item: %s via %s)'):format(
                Config.CasinoChipsItem or 'casino_chips', invName))
        elseif detected ~= 'standalone' then
            resolvedCurrency = 'money'
            print(('[prompt_poker] │  ^2→ MONEY mode^0 (%s %s)'):format(detected, Config.MoneyType or 'cash'))
        else
            resolvedCurrency = 'freeplay'
            print('[prompt_poker] │  ^3→ FREE PLAY mode^0 (no economy detected, chips are free)')
        end
    elseif mode == 'casino_chips' then
        if not hasInventory then
            print('[prompt_poker] │  ^1WARNING: casino_chips mode but no inventory system found!^0')
            print('[prompt_poker] │  ^1Falling back to FREE PLAY — start ox_inventory or qb-inventory^0')
            resolvedCurrency = 'freeplay'
        elseif not hasCasino then
            print('[prompt_poker] │  ^3NOTE: casino_chips mode but ovr_casino_prompt not running^0')
            print('[prompt_poker] │  ^3Players can use chips but have no cashier to buy/sell them^0')
            resolvedCurrency = 'casino_chips'
        else
            resolvedCurrency = 'casino_chips'
            print(('[prompt_poker] │  ^2→ CASINO CHIPS mode^0 (item: %s via %s)'):format(
                Config.CasinoChipsItem or 'casino_chips', invName))
        end
    elseif mode == 'money' then
        if detected == 'standalone' then
            print('[prompt_poker] │  ^3NOTE: money mode but no framework — using FREE PLAY^0')
            resolvedCurrency = 'freeplay'
        else
            resolvedCurrency = 'money'
            print(('[prompt_poker] │  ^2→ MONEY mode^0 (%s %s)'):format(detected, Config.MoneyType or 'cash'))
        end
    else
        resolvedCurrency = 'freeplay'
        print(('[prompt_poker] │  ^1Unknown CurrencyMode "%s" — using FREE PLAY^0'):format(tostring(mode)))
    end

    print('[prompt_poker] └─────────────────────────────────────')
end

---------------------------------------------------------------
-- Init on resource start
---------------------------------------------------------------
CreateThread(function()
    Wait(500) -- let framework resources finish starting
    detectFramework()
    detectCurrencyMode()
end)
