-- ════════════════════════════════════════════════════════════════════════════
--  CLIENT hooks (visibility / local reactions). On first run this template is
--  copied to hooks/hooks_client.lua — edit THAT file; this one is the template.
--  The source is pushed to clients by the server at connect time.
--
--  Feature 'anim':
--    canUse(ctx)  -> return false to locally hide/deny the interaction
--                    (the server re-checks authoritatively either way)
--    onStart(ctx) / onEnd(ctx) -> local reactions on the doer's own client
--  ctx: { spotId, spot, ped }
-- ════════════════════════════════════════════════════════════════════════════

return {
    -- Feature 'shop' — client side, so purely what the player SEES. The server
    -- checks canOpen again and owns canBuy; blocking here only hides the menu.
    --   canOpen(ctx) -> false hides the menu for this player
    --   onOpen(ctx) / onClose(ctx)
    -- ctx: { spotId, entity, model, world }
    shop = {
        global = {
            -- canOpen = function(ctx) return true end,
            -- onOpen = function(ctx) end,
        },
        entries = {},
    },

    anim = {
        global = {
            -- canUse = function(ctx) return true end,
        },
        entries = {},
    },
}
