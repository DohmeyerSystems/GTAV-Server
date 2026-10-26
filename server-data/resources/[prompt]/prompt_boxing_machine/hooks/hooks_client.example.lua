-- OWNER HOOKS (client) — auto-copied to hooks/hooks_client.lua on first start.
-- Edit the live file; updates never overwrite it. Gates: return false to BLOCK
-- (nil/true allows). Reactions: fire-and-forget. Every handler runs in pcall.
return {
    machine = {
        global = {
            -- canPlay = function(ctx)          -- ctx: machineId, coords, price, ped
            --     return not IsPedInAnyVehicle(ctx.ped, false)
            -- end,
        },
        entries = {},
    },
}
