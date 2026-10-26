-- ════════════════════════════════════════════════════════════════════════════
--  SERVER HOOKS  (open file — safe to edit)
--  Auto-created from this template on first start as hooks/hooks_server.lua.
--  UPDATES NEVER OVERWRITE your hooks/hooks_server.lua — edit it freely.
--  Restart the resource to apply changes.
--
--  Gates (can*) return false to BLOCK — server-authoritative, always re-checked
--  here even when the client already hid the option. Reactions (on*) are
--  fire-and-forget. `global` runs for EVERY entry; `entries` adds per id.
--
--  mri
--    ['bed']       canUse(ctx)          ctx = { source }                  patient lies down
--                  onStart(ctx)         ctx = { source }
--                  onEnd(ctx)           ctx = { source, reason }          'getup' | 'released' | 'dropped' | 'stop'
--    ['controls']  canOperate(ctx)      ctx = { source }                  open the operator menu / any control
--                  onScanStart(ctx)     ctx = { source = operator, patient }
--                  onScanComplete(ctx)  ctx = { source = operator, patient }   -> medical records, rewards, …
--    built-in: Config.MRI.operatorAccess = medical staff (Config.access) for the controls
--
--  elevator  (id = destination floor: 'b2' | 'b1' | 'main' | 'roof')
--    canAccess(ctx)   ctx = { source, elevatorId, floor, fromFloor }   may travel TO this floor
--    onTravel(ctx)    same ctx                                        trip approved
--    built-in: Config.Elevator.access = medical staff when true
-- ════════════════════════════════════════════════════════════════════════════
return {
    mri = {
        global = {
            canUse         = function(ctx) return true end,
            canOperate     = function(ctx) return true end,
            onStart        = function(ctx) end,
            onEnd          = function(ctx) end,
            onScanStart    = function(ctx) end,
            onScanComplete = function(ctx)
                -- Example: hand the result to your medical-records script
                -- TriggerClientEvent('hospital:mriResult', ctx.patient)
            end,
        },
        entries = {},
    },

    elevator = {
        global  = { canAccess = function(ctx) return true end, onTravel = function(ctx) end },
        entries = {
            -- Example — rooftop helipad: medical staff only (uses the same policy as Config.access)
            -- ['roof'] = { canAccess = function(ctx) return Framework.HasAccess(ctx.source) end },
            -- Example — log every trip to the basement
            -- ['b2'] = { onTravel = function(ctx)
            --     print(('%s took elevator %s to B2'):format(GetPlayerName(ctx.source), ctx.elevatorId))
            -- end },
        },
    },
}
