---------------------------------------------------------------------
-- PROMPT LOGISTICS — Server Events
-- Server owners can listen to these events from any other resource:
--
-- ── Core events (controlled by Config.serverEvents) ──────────────
--   AddEventHandler('prompt_logistics:boxPacked',          function(src, packageName) end)
--   AddEventHandler('prompt_logistics:palletMoved',        function(src, palletType, payment) end)
--   AddEventHandler('prompt_logistics:forkliftShiftStart', function(src) end)
--   AddEventHandler('prompt_logistics:forkliftShiftEnd',   function(src, reason) end)
--   AddEventHandler('prompt_logistics:deliveryStarted',    function(src, productType, destination) end)
--   AddEventHandler('prompt_logistics:deliveryCompleted',  function(src, productType, destination, payment) end)
--   AddEventHandler('prompt_logistics:deliveryCancelled',  function(src, reason) end)
--   AddEventHandler('prompt_logistics:stockChanged',       function(packageName, newCount) end)
--
-- ── API events (controlled by Config.api.events) ─────────────────
--   AddEventHandler('prompt_logistics:paymentProcessed',     function(src, amount, reason, method) end)
--   AddEventHandler('prompt_logistics:doorStateChanged',     function(spotIdx, isOpen, triggeredBy) end)
--   AddEventHandler('prompt_logistics:palletStockFull',      function(packageName) end)
--   AddEventHandler('prompt_logistics:playerStartedPacking', function(src, stationName) end)
--   AddEventHandler('prompt_logistics:playerStoppedPacking', function(src, stationName, reason) end)
--
-- 'src' is always the server ID of the player.
-- 'reason' for shift end / delivery cancel: 'normal' | 'abandoned' | 'forklift_crash' | 'truck_gone' | 'timeout'
-- 'triggeredBy' for door: 'delivery' | 'button' | 'admin' | 'api'
-- 'method' for payment: 'bank' | 'cash'
---------------------------------------------------------------------

-- Events the leaderboard always needs, regardless of Config.serverEvents
local LEADERBOARD_EVENTS = {
    boxPacked         = true,
    palletMoved       = true,
    deliveryCompleted = true,
}

-- API events (Config.api.events toggles)
local API_EVENTS = {
    paymentProcessed     = true,
    doorStateChanged     = true,
    palletStockFull      = true,
    playerStartedPacking = true,
    playerStoppedPacking = true,
}

local function isApiEventEnabled(name)
    local api = Config.api
    if not api then return false end
    if api.enableAll then return true end
    return api.events and api.events[name]
end

function TriggerLogisticsEvent(name, ...)
    -- Core events: Config.serverEvents or leaderboard needs
    if API_EVENTS[name] then
        -- API event: check Config.api.events toggle
        if isApiEventEnabled(name) then
            TriggerEvent('prompt_logistics:' .. name, ...)
        end
    else
        -- Core event: check Config.serverEvents or leaderboard
        local needed = Config.serverEvents
            or (Config.leaderboard and Config.leaderboard.enabled and LEADERBOARD_EVENTS[name])
        if not needed then return end
        TriggerEvent('prompt_logistics:' .. name, ...)
    end
end
