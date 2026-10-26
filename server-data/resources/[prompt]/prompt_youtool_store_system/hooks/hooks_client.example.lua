-- ════════════════════════════════════════════════════════════════════════════
--  CLIENT HOOKS  (open file — safe to edit)
--  Auto-created on first start as hooks/hooks_client.lua and pushed to every
--  client by the server. UPDATES NEVER OVERWRITE your hooks/hooks_client.lua.
--  Every player's game receives this file's text: never put secrets here.
--  Restart the resource to apply changes.
--
--  Gates here only control VISIBILITY. The server re-checks every action with
--  hooks_server.lua — never rely on a client gate alone.
--
--  tablet   (id = storeId)
--    canOpen(ctx)   ctx = { storeId, ped }   false = no tablet and no "[E] Open Tablet" prompt
-- ════════════════════════════════════════════════════════════════════════════
return {
    tablet = {
        global = {
            canOpen = function(ctx) return true end,
        },
        entries = {
            -- Example — no tablet while sitting in a vehicle in the Sandy store:
            -- ['youtool_sandy'] = { canOpen = function(ctx) return not IsPedInAnyVehicle(ctx.ped, false) end },
        },
    },
}
