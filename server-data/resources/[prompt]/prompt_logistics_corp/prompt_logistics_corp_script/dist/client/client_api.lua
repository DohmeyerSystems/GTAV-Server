---------------------------------------------------------------------
-- PROMPT LOGISTICS — Client API (exports for other client resources)
--
-- Usage from another client resource:
--   exports.prompt_logistics_corp:isWorking()        → false | 'packing' | 'forklift' | 'delivery'
--   exports.prompt_logistics_corp:getDeliveryPhase() → nil | 'loading' | 'hitching' | 'driving' | 'dropping' | 'returning'
---------------------------------------------------------------------

local function isEnabled(name)
    local api = Config.api
    if not api then return false end
    if api.enableAll then return true end
    return api.clientExports and api.clientExports[name]
end

---------------------------------------------------------------------
-- isWorking() → false | job type string
---------------------------------------------------------------------
exports('isWorking', function()
    if not isEnabled('isWorking') then return false end

    -- Check delivery (uses global function from client_truck_delivery.lua)
    if GetDeliveryClientState then
        local active = GetDeliveryClientState()
        if active then return 'delivery' end
    end

    -- Check forklift (global from client.lua)
    if FORKLIFT_JOB_ACTIVE then return 'forklift' end

    -- Check packing (updated by packing loop in client.lua)
    if LOGISTICS_CLIENT_STATE and LOGISTICS_CLIENT_STATE.packing then return 'packing' end

    return false
end)

---------------------------------------------------------------------
-- getDeliveryPhase() → nil | phase string
---------------------------------------------------------------------
exports('getDeliveryPhase', function()
    if not isEnabled('getDeliveryPhase') then return nil end
    if not GetDeliveryClientState then return nil end
    local active, phase = GetDeliveryClientState()
    if not active then return nil end
    return phase
end)
