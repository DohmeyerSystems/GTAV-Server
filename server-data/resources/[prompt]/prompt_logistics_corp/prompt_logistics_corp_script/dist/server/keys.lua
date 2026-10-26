---------------------------------------------------------------------
-- VEHICLE KEYS — CUSTOM ADAPTER -----------------------------------
-- This file is NOT encrypted, so you can edit it freely.
-- Only used when Config.vehicleKeys.system = 'custom'.
-- qbx_vehiclekeys and wasabi_carlock are handled automatically.
---------------------------------------------------------------------
if not IsDuplicityVersion() then return end  -- server-only guard

--- Called when a forklift shift starts and the player needs keys.
--- @param src number — player server id
--- @param vehicle number — vehicle entity handle
--- @param plate string — license plate text
function CustomGiveVehicleKey(src, vehicle, plate)
    -- ┌─────────────────────────────────────────────────────────────┐
    -- │  Paste your give-key export/event here.                     │
    -- │                                                             │
    -- │  Examples:                                                  │
    -- │    exports['mykeys']:GiveKey(src, plate)                    │
    -- │    exports['qs-vehiclekeys']:GiveKeys(src, plate)           │
    -- │    TriggerEvent('vehiclekeys:server:SetOwner', plate, src)  │
    -- └─────────────────────────────────────────────────────────────┘
end

--- Called when a forklift shift ends and the player's keys should be revoked.
--- @param src number — player server id
--- @param vehicle number — vehicle entity handle
--- @param plate string — license plate text
function CustomRemoveVehicleKey(src, vehicle, plate)
    -- ┌─────────────────────────────────────────────────────────────┐
    -- │  Paste your remove-key export/event here.                   │
    -- │                                                             │
    -- │  Examples:                                                  │
    -- │    exports['mykeys']:RemoveKey(src, plate)                  │
    -- │    TriggerEvent('vehiclekeys:server:RemoveOwner', plate, src) │
    -- └─────────────────────────────────────────────────────────────┘
end
