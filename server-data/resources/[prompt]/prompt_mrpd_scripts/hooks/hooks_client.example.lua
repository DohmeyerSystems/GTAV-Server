-- ════════════════════════════════════════════════════════════════════════════
--  CLIENT HOOKS  (open file — safe to edit)
--  Auto-created on first start as hooks/hooks_client.lua and pushed to every
--  client by the server. UPDATES NEVER OVERWRITE your hooks/hooks_client.lua.
--  Restart the resource to apply changes.
--
--    canUse(ctx)  -> return false to BLOCK / hide the option (client-side check)
--    onStart(ctx) -> runs once on the doer's client when it begins
--    onEnd(ctx)   -> runs once on the doer's client when it ends
--
--  ctx (client) = { spotId, spot, ped, coords }
--  showers: spotId = shower index (config/showers.lua); onEnd ctx also has `durationMs`
--  (time under the water) and `reason` ('stopped' = X/ESC, 'interrupted' = died/ragdolled).
-- ════════════════════════════════════════════════════════════════════════════
return {
    showers = {
        global = {
            canUse  = function(ctx) return true end,   -- everyone
            onStart = function(ctx) end,
            onEnd   = function(ctx)
                -- Example — relieve stress on qb-hud after 8+ seconds (or call your hygiene / needs script):
                -- if ctx.durationMs >= 8000 and GetResourceState('qb-hud') == 'started' then
                --     TriggerServerEvent('hud:server:RelieveStress', 20)
                -- end
            end,
        },
        entries = {
            -- Example — keep shower 8 out of service:
            -- [8] = { canUse = function(ctx) return false end },
        },
    },

    anims = {
        global = {
            canUse  = function(ctx) return true end,
            onStart = function(ctx) end,
            onEnd   = function(ctx) end,
        },
        entries = {
            -- Example — don't offer this chair while the player is in a vehicle:
            -- ['listening_chair_left_1'] = {
            --     canUse = function(ctx) return not IsPedInAnyVehicle(ctx.ped, false) end,
            -- },
        },
    },
}
