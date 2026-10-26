-- ════════════════════════════════════════════════════════════════════════════
--  CLIENT HOOKS  (open file — safe to edit)
--  Auto-created on first start as hooks/hooks_client.lua and pushed to every
--  client by the server. UPDATES NEVER OVERWRITE your hooks/hooks_client.lua.
--  Restart the resource to apply changes.
--
--  Gates here only control VISIBILITY (whether the option is offered). The
--  server re-checks with hooks_server.lua — never rely on a client gate alone.
--
--  mri      ['bed']      canUse(ctx)      ctx = { ped, coords }
--           ['controls'] canOperate(ctx)  ctx = { ped }
--                        onStart / onEnd  (bed) fire on the patient's client
--  elevator [floorId]    canUse(ctx)      ctx = { elevatorId, floor, ped }
--                        onTravel(ctx)    ctx = { elevatorId, floor, fromFloor }  after arrival
-- ════════════════════════════════════════════════════════════════════════════
return {
    mri = {
        global = {
            canUse     = function(ctx) return true end,
            canOperate = function(ctx) return true end,
            onStart    = function(ctx) end,
            onEnd      = function(ctx) end,
        },
        entries = {
            -- Example — don't offer the bed while the player is in a vehicle:
            -- ['bed'] = { canUse = function(ctx) return not IsPedInAnyVehicle(ctx.ped, false) end },
        },
    },
    elevator = {
        global = {
            canUse   = function(ctx) return true end,
            onTravel = function(ctx) end,
        },
        entries = {},
    },
}
