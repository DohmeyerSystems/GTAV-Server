---------------------------------------------------------------------
-- JOB VALIDATORS — CUSTOM CHECKS ----------------------------------
-- This file is NOT encrypted, so you can edit it freely.
-- Called before any job starts. Return true to allow, false to block.
---------------------------------------------------------------------
if not IsDuplicityVersion() then return end  -- server-only guard

--- Called before a player can start any logistics job.
--- @param src number — player server id
--- @param jobType string — 'forklift' | 'packing' | 'truckDelivery'
--- @return boolean — true = allow, false = block (player gets a notification)
function CustomCanStartJob(src, jobType)
    -- Add your own checks here. Examples:
    --
    -- Daily job limit:
    --   local count = myDailyJobCount[src] or 0
    --   if count >= 5 then return false end
    --
    -- Frozen/jailed player check:
    --   local player = exports.qbx_core:GetPlayer(src)
    --   if player and player.PlayerData.metadata.isFrozen then return false end
    --
    return true
end
