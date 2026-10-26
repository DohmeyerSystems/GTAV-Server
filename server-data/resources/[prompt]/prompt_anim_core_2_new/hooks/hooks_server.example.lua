-- ════════════════════════════════════════════════════════════════════════════
--  SERVER hooks (authoritative). On first run this template is copied to
--  hooks/hooks_server.lua — edit THAT file; this one is only the template.
--
--  Feature 'anim' — per-spot interaction hooks. Spot ids look like
--  '<locationName>:<equipType>:<n>' (e.g. 'vinewood:speedbag:1') or the
--  instance name for deprecated custom equipment.
--
--  Events:
--    canUse(ctx)  -> return false to BLOCK the interaction (server authority)
--    onStart(ctx) -> fired once when the player is posed and the anim begins
--    onRep(ctx)   -> fired for every COMPLETED rep (wire XP/drug/stat systems here)
--    onEnd(ctx)   -> fired once when the spot is freed (stop / disconnect)
--  ctx: { source, spotId, spot = { equipType, index, locationName, coords } }
--
--  Every handler is pcall'd and FAILS OPEN — a broken hook never blocks play.
--
--  Handlers must NOT yield — no Wait, no lib.callback.await, no blocking DB
--  call. onEnd runs on the teardown path (spot freed / player disconnect),
--  so a yield there delays every OTHER player's viewer cleanup, not just
--  yours. Need to do something slow? Kick it off with CreateThread instead.
-- ════════════════════════════════════════════════════════════════════════════

return {
    -- Feature 'shop' — the supplement shop. id = the spot id of a placed machine,
    -- or 'shop' entries keyed 'world' for a vending machine that is part of the map.
    --   canOpen(ctx) -> false BLOCKS the menu (checked again on the client)
    --   canBuy(ctx)  -> false BLOCKS the purchase; the player is told it was refused
    --   onBuy(ctx)   -> after the money is taken; ctx.code = 'bought' | 'consumed'
    -- ctx: { source, spotId, world, model, coords, item, label, price, moneyType, code }
    shop = {
        global = {
            -- canBuy = function(ctx)
            --     -- e.g. no supplements while on duty:
            --     -- return not IsOnDuty(ctx.source)
            --     return true
            -- end,
            -- onBuy = function(ctx) end,
        },
        entries = {},
    },

    -- Feature 'supplements' — the buffs themselves, however they start (shop,
    -- an item used from the inventory, or the ActivateSupplement export).
    --   canActivate(ctx) -> false BLOCKS the buff
    --   onActivate(ctx)  -> a buff started; ctx.duration in minutes
    --   onExpire(ctx)    -> it ran out
    -- id = the item name, so entries key by item: ['coffee'] = { ... }
    supplements = {
        global = {
            -- canActivate = function(ctx) return true end,
            -- onActivate = function(ctx) end,
        },
        entries = {},
    },

    anim = {
        global = {
            -- canUse = function(ctx)
            --     -- e.g. block all machines during a server event:
            --     -- if GlobalState.lockdown then return false end
            --     return true
            -- end,
            -- onStart = function(ctx) end,
            -- onEnd = function(ctx) end,
        },
        entries = {
            -- ['vinewood:speedbag:1'] = {
            --     canUse = function(ctx) return true end,
            --     onStart = function(ctx) print(('%d started %s'):format(ctx.source, ctx.spotId)) end,
            -- },
        },
    },
}
