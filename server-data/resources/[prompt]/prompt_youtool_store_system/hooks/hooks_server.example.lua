-- ════════════════════════════════════════════════════════════════════════════
--  SERVER HOOKS  (open file — safe to edit)
--  Auto-created from this template on first start as hooks/hooks_server.lua.
--  UPDATES NEVER OVERWRITE your hooks/hooks_server.lua — edit it freely.
--  Restart the resource to apply changes.
--
--  Gates (can*) return false to BLOCK — server-authoritative, always checked
--  AFTER YouTool's own permission checks, so a gate can only take access away,
--  never grant it. Reactions (on*) are fire-and-forget and run after the action
--  succeeded. `global` runs for EVERY id; `entries` adds per id.
--  Handlers run in pcall and FAIL OPEN: a broken hook never blocks and never
--  crashes the resource (the error is printed to the console).
--
--  ctx.source is always the player's server id. storeId is the key of the store
--  in Config.Stores (e.g. 'youtool_sandy').
--
--  ── FEATURES ────────────────────────────────────────────────────────────────
--  purchase   (id = storeId)
--    canPurchase(ctx)  { source, storeId, items, total }
--                      items = { { id, quantity } or { setId, quantity = 1 }, ... }
--    onPurchase(ctx)   { source, storeId, houseId, charged, delivered, ordered, refund }
--
--  markup     (id = storeId)
--    canSet(ctx)       { source, storeId, scope, key, percent }
--                      scope = 'global' | 'category' | 'item', key = category or item id
--    onSet(ctx)        same ctx
--
--  vault      (id = storeId)
--    canWithdraw(ctx)  { source, storeId, amount }
--    onWithdraw(ctx)   same ctx
--    canDeposit(ctx)   { source, storeId, amount }   from the player's own bank
--    onDeposit(ctx)    same ctx
--
--  freight    (id = storeId)   Active economy mode only
--    canOrder(ctx)     { source, storeId, lines, cost, pallets }
--                      lines = { { class, pallets, points, cost }, ... }
--    onOrder(ctx)      { source, storeId, cost, pallets }
--    canDispatch(ctx)  { source, storeId }               driver takes the truck
--    onDispatch(ctx)   { source, storeId }
--    canCancel(ctx)    { source, storeId }
--    onCancel(ctx)     { source, storeId }
--    onArrived(ctx)    { storeId, pallets }              no source: the truck arrived
--    canUnload(ctx)    { source, storeId, pallet }       pick up a box from a pallet
--    onBoxDropped(ctx) { source, storeId, wage }         box stored, wage paid
--    onPalletDone(ctx) { source, storeId, class, points }
--
--  staff      (id = storeId)
--    canEdit(ctx)      { source, storeId, action, target?, roleId?, name? }
--                      action = 'hire' | 'fire' | 'assign' | 'createRole' | 'updateRole'
--                             | 'deleteRole' | 'transferOwner' | 'reorder'
--                      target = citizenid / identifier of the employee
--    onEdit(ctx)       same ctx
--
--  displays   (id = storeId)   display props placed in the store
--    canPlace(ctx)     { source, storeId, catalogItemId }
--    onPlace(ctx)      { source, storeId, catalogItemId, uid }
--    canRemove(ctx)    { source, storeId, uid }
--    onRemove(ctx)     same ctx
--
--  sets       (id = storeId)   furniture sets (bundles)
--    canEdit(ctx)      { source, storeId, action, setId }
--                      action = 'create' | 'update' | 'delete' | 'place'
--                             | 'removeInstance' | 'completeInstance'
--
--  catalog    (id = 'corporate', or storeId for delist)
--    canEdit(ctx)      { source, storeId?, action, modelId, value? }
--                      action = 'price' | 'clearPrice' | 'name' | 'clearName' | 'delist'
-- ════════════════════════════════════════════════════════════════════════════
return {
    purchase = {
        global = {
            canPurchase = function(ctx) return true end,
            onPurchase  = function(ctx) end,
        },
        entries = {
            -- Example — log every Sandy purchase:
            -- ['youtool_sandy'] = { onPurchase = function(ctx)
            --     print(('%s paid $%d for %d items'):format(GetPlayerName(ctx.source), ctx.charged, ctx.delivered))
            -- end },
        },
    },

    vault = {
        global = {
            -- Example — cap a single withdrawal at $50,000:
            -- canWithdraw = function(ctx) return ctx.amount <= 50000 end,
        },
        entries = {},
    },

    freight = {
        global = {},
        entries = {},
    },

    markup  = { global = {}, entries = {} },
    staff   = { global = {}, entries = {} },
    displays = { global = {}, entries = {} },
    sets    = { global = {}, entries = {} },
    catalog = { global = {}, entries = {} },
}
