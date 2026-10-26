-- OWNER HOOKS (server) — auto-copied to hooks/hooks_server.lua on first start.
-- Edit the live file; updates never overwrite it. Gates: return false to BLOCK
-- (nil/true allows). Reactions: fire-and-forget. Every handler runs in pcall.
return {
    machine = {
        global = {
            -- canPlay = function(ctx)          -- ctx: source, machineId, coords, price
            --     return not exports.myjail:IsJailed(ctx.source)
            -- end,
            -- onRecord = function(ctx)         -- ctx: source, machineId, score, previous
            --     exports.myrewards:GivePrize(ctx.source, 'boxing_champ')
            -- end,
        },
        entries = {
            -- ['cfg_1'] = { canPlay = function(ctx) return true end },
        },
    },
    creator = {
        global = {
            -- canPlace = function(ctx)         -- ctx: source, coords, price
            --     return ctx.coords.x < 1000.0 -- example: fence off part of the map
            -- end,
        },
        entries = {},
    },
}
