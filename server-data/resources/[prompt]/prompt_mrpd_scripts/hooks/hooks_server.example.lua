-- ════════════════════════════════════════════════════════════════════════════
--  SERVER HOOKS  (open file — safe to edit)
--  Auto-created from this template on first start as hooks/hooks_server.lua.
--  UPDATES NEVER OVERWRITE your hooks/hooks_server.lua — edit it freely.
--  Restart the resource (restart prompt_mrpd_scripts) to apply changes.
--
--  Per interaction:
--    canUse(ctx)  -> return false to BLOCK it (server-authoritative)
--    onStart(ctx) -> runs once when it begins
--    onEnd(ctx)   -> runs once when it ends
--  Duo spots (entries with `duo = ...` in config/anims.lua) additionally support:
--    canPartner(ctx) -> return false to REJECT the picked partner (default: anyone)
--                       ctx = { spotId, spot, lead, partner }  (server ids)
--  `global` runs for EVERY entry (write once). `entries` overrides per id.
--
--  ctx (server) = { source = <playerServerId>, spotId, spot, coords }
-- ════════════════════════════════════════════════════════════════════════════
return {
    anims = {
        global = {
            canUse  = function(ctx) return true end,
            onStart = function(ctx) end,
            onEnd   = function(ctx) end,
        },
        entries = {
            -- Example — require $5 (ox_inventory) for coffee vendor #1 and log the use:
            -- ['vend_coffee_1'] = {
            --     canUse  = function(ctx)
            --         return (exports.ox_inventory:Search(ctx.source, 'count', 'money') or 0) >= 5
            --     end,
            --     onStart = function(ctx)
            --         print(('[discord] %s used %s'):format(GetPlayerName(ctx.source), ctx.spotId))
            --     end,
            --     onEnd   = function(ctx) end,
            -- },
            -- Example — duo spot: gate WHO can be picked as the interrogation partner:
            -- ['intertable_1'] = {
            --     canPartner = function(ctx)
            --         return true  -- e.g. require ctx.partner cuffed via your cuff resource's export
            --     end,
            -- },
            -- Example — PARK BENCH (duo spot with park=true). Which hook fires when:
            --   * seating  (picker OR convoy handoff) -> canUse { source = cop } +
            --     canPartner { lead = cop, partner = inmate }. A convoy->bench
            --     handoff runs the SAME gates — nothing extra to write.
            --   * pickup of a parked inmate           -> canUse { source = cop } only
            --     (the partner is whoever is parked; there is no picking).
            --   * onStart/onEnd fire for the whole park lifecycle; onEnd ctx.reason
            --     is 'bail' (death/ragdoll while parked) or 'dropped' (disconnect)
            --     when the inmate left without a pickup.
            -- ['prison_bench_1'] = {
            --     canPartner = function(ctx)
            --         -- realistic check: your police job's cuff state, server-side
            --         -- (qb example; swap for your framework's export/statebag)
            --         local ply = exports['qb-core']:GetCoreObject().Functions.GetPlayer(ctx.partner)
            --         return ply and ply.PlayerData.metadata.ishandcuffed == true
            --     end,
            --     onStart = function(ctx)
            --         print(('%s seated %s on %s'):format(ctx.source, tostring(ctx.partner), ctx.spotId))
            --     end,
            -- },
            -- Example — CONVOY (escort hold, id 'convoy'): gate who can escort and
            -- who can be escorted. ctx: canUse = { source } (the cop);
            -- canPartner = { lead, partner }; onStart/onEnd = { source, partner }.
            -- NOTE: when a convoy ends by flowing INTO a bench seat (the seamless
            -- handoff) its onEnd fires with ctx.silent = true — skip "released"
            -- notifications for that case; the inmate is being seated, not freed.
            -- ['convoy'] = {
            --     canUse     = function(ctx) return true end,
            --     canPartner = function(ctx)
            --         return true  -- e.g. require ctx.partner cuffed via your cuff resource
            --     end,
            --     onEnd      = function(ctx)
            --         if not ctx.silent then --[[ your "escort released" logic ]] end
            --     end,
            -- },
        },
    },

    -- Elevator floor access — restrict who can travel to each floor (by rank/job/item/anything).
    -- ctx = { source, elevatorId, floor, fromFloor }. Omit this block (or return true) = all floors open.
    --
    -- canBreakdown(ctx) -> return false to CANCEL a random breakdown the chance roll just picked
    --                      (config/elevator.lua `breakdown`). Forced ones (export / command) skip it.
    --                      ctx = { source, elevatorId, floor, fromFloor }
    -- onStart(ctx)      -> a ride was accepted and is starting.
    --                      ctx = { source, elevatorId, floor, fromFloor, fromCabin,
    --                              breakdown (bool), arriveFloor, durationMs }
    -- Force the next cabin ride to break down from any server script:
    --   exports.prompt_mrpd_scripts:ForceElevatorBreakdown(elevatorId)
    elevator = {
        global  = {
            canAccess = function(ctx) return true end,   -- runs for every floor

            canBreakdown = function(ctx)
                -- Example — breakdowns only at night (server clock), and never with fewer than 5 online:
                -- local hour = tonumber(os.date('%H'))
                -- if hour >= 6 and hour < 22 then return false end
                -- if #GetPlayers() < 5 then return false end
                return true
            end,

            onStart = function(ctx)
                -- Example — page on-duty mechanics when it breaks down, or log every ride:
                -- if ctx.breakdown then
                --     TriggerEvent('my_mechanic_job:callout', 'MRPD elevator ' .. ctx.elevatorId .. ' stuck')
                -- end
                -- print(('[elevator] %s: %d -> %d%s'):format(GetPlayerName(ctx.source), ctx.fromFloor,
                --     ctx.floor, ctx.breakdown and ' (BREAKDOWN)' or ''))
            end,
        },
        entries = {
            -- [3] = { canAccess = function(ctx)
            --     local job = Framework.GetJob(ctx.source)
            --     return job and job.grade >= 3                    -- e.g. Bureau: grade 3+
            -- end },
            -- [4] = { canAccess = function(ctx)
            --     return (exports.ox_inventory:Search(ctx.source, 'count', 'keycard_4') or 0) > 0
            -- end },
        },
    },

    -- Training — gates for WHO may use each piece, plus session lifecycles.
    -- Entry ids and their ctx:
    --   'instructor' : canUse { source }                      panel visibility + every instructor command
    --   'team'       : canUse { source, team }                joining a team match
    --   'preset'     : canUse { source, preset }              station-wide solo weapon preset
    --   'stall'      : canUse { source, stallIdx }            claiming a range stall
    --                  onStart { source, stallIdx }           claim succeeded
    --                  onEnd { source, stallIdx, reason }     'left' (walked out) | 'dropped' (disconnect)
    --                  onDrillEnd { source, stallIdx, preset, weapon, hits, shots, accuracy, time, completed, reason }
    --                               one range drill finished. preset = leaderboard category ('pistols'...),
    --                               weapon = weapon hash, accuracy 0..1, time in seconds,
    --                               reason 'completed' | 'timeout' | 'left' (walked out mid-run).
    --                               Only completed runs reach the leaderboard. Results are measured on
    --                               the player's client and bounded by the server — cap big rewards.
    --   'killhouse'  : onStart { source }                     entered the killhouse
    --                  onEnd { source, reason }               'left' | 'dropped'
    --                  onLap { source, time, weapon }         valid lap submitted (time in seconds)
    --   'match'      : onStart { mode, red, blue }            team match started (team sizes)
    --                  onEnd { winner?, red?, blue?, reason, redPlayers, bluePlayers }
    --                               reason 'ended' (played out) | 'stopped' (instructor force-stop).
    --                               red/blue = final score (rounds won; kills in TDM), winner nil on a draw.
    --                               redPlayers/bluePlayers = server ids on each team at the end (no bots;
    --                               players who left mid-match aren't listed).
    -- (Weapon give/take is NOT a hook — that's the Config.Weapons provider in config\training.lua.)
    training = {
        global  = {},
        entries = {
            -- ['stall'] = {
            --     canUse  = function(ctx) return true end,
            --     onStart = function(ctx) print(('stall %d claimed by %d'):format(ctx.stallIdx, ctx.source)) end,
            --     onEnd   = function(ctx) print(('stall %d freed (%s)'):format(ctx.stallIdx, ctx.reason)) end,
            --     onDrillEnd = function(ctx)
            --         -- e.g. skill-tree XP: if ctx.completed and ctx.accuracy >= 0.8 then give ctx.source XP end
            --     end,
            -- },
            -- ['killhouse'] = {
            --     onLap = function(ctx)
            --         -- e.g. reward fast laps: if ctx.time < 30 then give ctx.source a coupon
            --     end,
            -- },
            -- ['match'] = {
            --     onEnd = function(ctx)
            --         if ctx.reason == 'ended' then print(('match over: %s won %d-%d'):format(ctx.winner or 'draw', ctx.red, ctx.blue)) end
            --         -- e.g. reward the winners: for _, src in ipairs(ctx.winner == 'red' and ctx.redPlayers or ctx.bluePlayers) do ... end
            --     end,
            -- },
        },
    },

    -- Custody / briefing room. Entry ids and their ctx (all `{ source }`):
    --   'control'  : canUse     umbrella for ALL briefing-room controls — the layout
    --                           toggle, every TV/laptop action, and panel visibility.
    --                           Blocking this hides + blocks everything in the room.
    --   'briefing' : canToggle  just the classroom/briefing layout toggle (finer).
    --   'mugshot'  : canUse     the mugshot camera capture (default open).
    -- custody = {
    --     entries = {
    --         ['control'] = { canUse = function(ctx) return true end },
    --         ['mugshot'] = { canUse = function(ctx) return true end },
    --     },
    -- },

    -- Banners (exterior IPL toggle): built-in access is police OR the ACEs in
    -- config\banners.lua; this hook tightens on top. ctx = { source }.
    -- banners = {
    --     entries = {
    --         ['toggle'] = { canToggle = function(ctx) return true end },
    --     },
    -- },

    -- Future features use the SAME shape, e.g.:
    -- dui = { global = { canOpen = function(ctx) return true end }, entries = {} },
}
