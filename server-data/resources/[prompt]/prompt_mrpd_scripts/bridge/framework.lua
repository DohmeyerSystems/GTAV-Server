-- ════════════════════════════════════════════════════════════════════════════
--  FRAMEWORK BRIDGE   (OPEN FILE — edit freely)
--  SERVER-AUTHORITATIVE detection. The server resolves the framework AND the
--  target system (retrying, so any server.cfg ensure order works), then every
--  client fetches the verdict once via lib.callback('mrpd:bridge').
--  Set Config.framework = 'custom' and fill the Custom* hooks at the bottom.
--
--  Debugging the chain (Config.debug = true), in order:
--    SERVER  '[MRPD] bridge: attempt N …'        detection polling + states
--    SERVER  '[MRPD] bridge resolved …'           the verdict (always printed)
--    SERVER  '[MRPD] bridge: served to <player>'  each client fetch
--    CLIENT  '[MRPD] bridge: received …'          client got the verdict
--    CLIENT  '[MRPD] target: ready …'             target system live, queue flushed
--    SERVER  '[MRPD] access: DENY …'              why a specific check failed
--  Timeout/misorder warnings always print, even with debug off.
-- ════════════════════════════════════════════════════════════════════════════

Framework = {
    name     = 'standalone',  -- 'qbox' | 'qbcore' | 'esx' | 'standalone' | 'custom'
    target   = 'none',        -- server verdict: 'ox_target' | 'qb-target' | 'custom' | 'none'
    resolved = false,         -- true once detection settled (each side)
    via      = 'pending',     -- 'forced' | 'detected' | 'timeout' | 'late-start'
    ms       = 0,             -- how long resolution took
}

local QBCore, ESX

if IsDuplicityVersion() then
    ------------------------------------------------------------------ SERVER ----
    -- When do we STOP waiting for a framework/target that hasn't shown up?
    -- When the server has finished starting — not after a guessed timeout (boots
    -- can take 5+ minutes). There is no official 'boot finished' event, but while
    -- the server.cfg ensure queue is working, at least one resource is always in
    -- state 'starting'; once nothing is 'starting' for QUIET_CHECKS consecutive
    -- seconds, every ensure has had its chance. A mid-session resource restart
    -- therefore settles instantly. Backstops: first player join (boot is
    -- definitely over) and a hard cap for a resource stuck in 'starting' forever.
    local QUIET_CHECKS = 3
    local HARD_CAP = 600000
    local bootOver = false

    AddEventHandler('playerJoining', function() bootOver = true end)

    local function anyResourceStarting()
        local me = GetCurrentResourceName()
        for i = 0, GetNumResources() - 1 do
            local res = GetResourceByFindIndex(i)
            if res and res ~= me and GetResourceState(res) == 'starting' then return res end
        end
        return nil
    end

    local function fwStates()
        return ('qbx_core=%s qb-core=%s es_extended=%s ox_target=%s qb-target=%s'):format(
            GetResourceState('qbx_core'), GetResourceState('qb-core'),
            GetResourceState('es_extended'), GetResourceState('ox_target'),
            GetResourceState('qb-target'))
    end

    -- One attempt each; order matters: qbox ships a qb-core compat resource,
    -- so qbx_core must be checked first.
    local function tryFramework()
        local mode = (Config and Config.framework) or 'auto'
        if mode ~= 'auto' then Framework.name = mode return true end
        if GetResourceState('qbx_core') == 'started' then Framework.name = 'qbox' return true end
        if GetResourceState('qb-core') == 'started' then Framework.name = 'qbcore' return true end
        if GetResourceState('es_extended') == 'started' then Framework.name = 'esx' return true end
        Framework.name = 'standalone'
        return false
    end

    local function tryTarget()
        local mode = (Config and Config.target) or 'auto'
        if mode ~= 'auto' then Framework.target = mode return true end
        if GetResourceState('ox_target') == 'started' then Framework.target = 'ox_target' return true end
        if GetResourceState('qb-target') == 'started' then Framework.target = 'qb-target' return true end
        Framework.target = 'none'
        return false
    end

    -- Grab the core object. With a forced framework the resource may not be up
    -- yet (that's the misorder case) — wait for it instead of erroring out.
    local function captureCore()
        local res = (Framework.name == 'qbcore' and 'qb-core')
            or (Framework.name == 'esx' and 'es_extended') or nil
        if not res then return end
        if GetResourceState(res) ~= 'started' then
            MRPD.warn(('bridge: framework=%s but %s is not started yet — waiting for it (fix server.cfg: ensure %s BEFORE prompt_mrpd_scripts)'):format(Framework.name, res, res))
            local deadline = GetGameTimer() + 60000
            while GetResourceState(res) ~= 'started' and GetGameTimer() < deadline do Wait(250) end
        end
        local ok, core = pcall(function()
            if res == 'qb-core' then return exports['qb-core']:GetCoreObject() end
            return exports['es_extended']:getSharedObject()
        end)
        if ok then
            if res == 'qb-core' then QBCore = core else ESX = core end
        else
            MRPD.error('bridge', ('%s core object grab failed: %s'):format(res, tostring(core)))
        end
    end

    -- A candidate that is 'missing' isn't in the server's resource list at all —
    -- no amount of waiting makes it appear, so settle immediately (fast boot on
    -- true standalone / no-target servers). 'stopped'/'starting' keep polling.
    local function fwAllMissing()
        return GetResourceState('qbx_core') == 'missing'
            and GetResourceState('qb-core') == 'missing'
            and GetResourceState('es_extended') == 'missing'
    end
    local function tgAllMissing()
        return GetResourceState('ox_target') == 'missing'
            and GetResourceState('qb-target') == 'missing'
    end

    CreateThread(function()
        local t0 = GetGameTimer()
        local fwDone, tgDone = false, false
        local attempt = 0
        local quiet = 0
        local lastLogged   -- log attempt 1 + only attempts where a state CHANGED (no spam)
        while true do
            attempt = attempt + 1
            if not fwDone then fwDone = tryFramework() or fwAllMissing() end
            if not tgDone then tgDone = tryTarget() or tgAllMissing() end
            if Config.debug then   -- guard: fwStates() runs 5 natives per call
                local states = fwStates()
                if states ~= lastLogged then
                    lastLogged = states
                    MRPD.dbg('bridge: attempt %d — framework=%s target=%s | %s',
                        attempt, Framework.name, Framework.target, states)
                end
            end
            if fwDone and tgDone then break end
            if bootOver then
                MRPD.dbg('bridge: a player is joining — boot is over, settling')
                break
            end
            if GetGameTimer() - t0 > HARD_CAP then break end
            quiet = anyResourceStarting() and 0 or (quiet + 1)
            if quiet >= QUIET_CHECKS then
                MRPD.dbg('bridge: no resource starting for %ds — boot is over, settling', QUIET_CHECKS)
                break
            end
            Wait(1000)
        end

        Framework.ms = GetGameTimer() - t0
        Framework.via = ((Config.framework or 'auto') ~= 'auto' and 'forced')
            or (fwDone and 'detected') or 'not-found'
        Framework.resolved = true

        MRPD.info(('bridge resolved in %dms — framework=%s (%s)  target=%s (%s)'):format(
            Framework.ms, Framework.name, Framework.via, Framework.target,
            (Config.target or 'auto') ~= 'auto' and 'forced' or (tgDone and 'detected' or 'not-found')))

        if not fwDone and (Config.framework or 'auto') == 'auto' then
            MRPD.warn(('bridge: server finished starting (%ds) and no framework was found — running standalone (ACE-only access). If you run qbx/qb-core/esx: it must be ensured in server.cfg. Truly standalone? Set Config.framework = \'standalone\' to skip this wait.'):format(math.floor(Framework.ms / 1000)))
        end
        if not tgDone and (Config.target or 'auto') == 'auto' then
            MRPD.warn(('bridge: server finished starting (%ds) and no target resource was found — all target interactions disabled. Ensure ox_target / qb-target, or set Config.target.'):format(math.floor(Framework.ms / 1000)))
        end

        -- AFTER publishing: may wait up to 60s for a forced-but-late framework.
        -- GetPlayer/GetJob nil-guard until the core object lands, so nothing
        -- upstream is blocked by this.
        captureCore()
    end)

    -- Late-start recovery: a framework that comes up AFTER we settled (bad ensure
    -- order) is adopted on the fly; a framework RESTART refreshes the core object.
    -- Targets can't be recovered mid-session (clients already skipped registration)
    -- — warn loudly instead.
    AddEventHandler('onResourceStart', function(res)
        if not Framework.resolved then return end
        local fw = (res == 'qbx_core' and 'qbox') or (res == 'qb-core' and 'qbcore')
            or (res == 'es_extended' and 'esx') or nil
        if fw and fw == Framework.name then
            captureCore()   -- framework restarted mid-session: core object went stale
            return
        end
        -- Adopt when we settled standalone; ALSO upgrade qbcore→qbox, because on
        -- qbox servers the qb-core COMPAT resource can start before qbx_core and
        -- win the first adoption (qbx must outrank it, same as in tryFramework).
        local adopt = fw and (Config.framework or 'auto') == 'auto'
            and (Framework.name == 'standalone' or (fw == 'qbox' and Framework.name == 'qbcore'))
        if adopt then
            Framework.name = fw
            Framework.via = 'late-start'
            captureCore()
            MRPD.warn(('bridge: %s started AFTER detection settled — recovered to framework=%s. Fix server.cfg: ensure %s BEFORE prompt_mrpd_scripts.'):format(res, fw, res))
            TriggerClientEvent('mrpd:bridgeChanged', -1, { framework = fw, target = Framework.target })
        end
        if (res == 'ox_target' or res == 'qb-target')
            and Framework.target == 'none' and (Config.target or 'auto') == 'auto' then
            MRPD.warn(('bridge: %s started AFTER detection settled — target registrations were skipped this session. Fix server.cfg ensure order, then restart prompt_mrpd_scripts.'):format(res))
        end
    end)

    -- Clients fetch the verdict here; blocks until detection settled.
    lib.callback.register('mrpd:bridge', function(source)
        local waited = 0
        while not Framework.resolved do Wait(100) waited = waited + 100 end
        if Config.debug then   -- guard: GetPlayerName is a native call
            MRPD.dbg('bridge: served to %s (id %s)%s — framework=%s target=%s',
                GetPlayerName(source) or '?', tostring(source),
                waited > 0 and (' after ' .. waited .. 'ms wait') or '',
                Framework.name, Framework.target)
        end
        return { framework = Framework.name, target = Framework.target, via = Framework.via }
    end)

    function Framework.GetPlayer(src)
        if Framework.name == 'qbox' then
            local ok, p = pcall(function() return exports.qbx_core:GetPlayer(src) end)
            if not ok then MRPD.dbg('bridge: qbx_core GetPlayer(%s) errored: %s', tostring(src), tostring(p)) return nil end
            return p
        end
        if Framework.name == 'qbcore' then return QBCore and QBCore.Functions.GetPlayer(src) end
        if Framework.name == 'esx' then return ESX and ESX.GetPlayerFromId(src) end
        return nil
    end

    ---@return {name:string, grade:number, onDuty:boolean}|nil
    function Framework.GetJob(src)
        if Framework.name == 'custom' then return CustomGetJob and CustomGetJob(src) or nil end
        local p = Framework.GetPlayer(src)
        if not p then return nil end
        if Framework.name == 'esx' then
            local j = p.job
            return j and { name = j.name, grade = j.grade or 0, onDuty = true } or nil
        end
        local j = p.PlayerData and p.PlayerData.job
        return j and { name = j.name, grade = (j.grade and j.grade.level) or 0, onDuty = j.onduty } or nil
    end

    function Framework.GetName(src)
        if Framework.name == 'custom' and CustomGetName then return CustomGetName(src) end
        local p = Framework.GetPlayer(src)
        if p then
            if Framework.name == 'esx' then
                return ('%s %s'):format(p.get('firstName') or '', p.get('lastName') or '')
            end
            local c = p.PlayerData and p.PlayerData.charinfo
            if c then return ('%s %s'):format(c.firstname, c.lastname) end
        end
        return GetPlayerName(src) or ('Officer #%d'):format(src)
    end

    --- Access policy: showcase -> ACE (standalone) -> job+grade (framework).
    --- Every deny states its reason with Config.debug on — the last link of the chain.
    function Framework.HasAccess(src)
        local a = Config.access or {}
        if a.showcase then return true end

        local standalone = (Framework.name == 'standalone') or (Framework.name == 'custom' and not CustomGetJob)
        if standalone then
            local ok = (a.ace ~= nil) and IsPlayerAceAllowed(src, a.ace) or false
            if not ok then MRPD.dbg('access: DENY src %s — standalone mode (via %s), ACE %s not granted', tostring(src), tostring(Framework.via), tostring(a.ace)) end
            return ok
        end

        local job = Framework.GetJob(src)
        if not job then
            MRPD.dbg('access: DENY src %s — framework=%s returned no job (player not loaded / core missing?)', tostring(src), Framework.name)
            return false
        end
        local jobOk = false
        for _, j in ipairs(a.jobs or {}) do if j == job.name then jobOk = true break end end
        if not jobOk then
            if Config.debug then
                MRPD.dbg('access: DENY src %s — job "%s" not in Config.access.jobs [%s]', tostring(src), tostring(job.name), table.concat(a.jobs or {}, ', '))
            end
            return false
        end
        if (job.grade or 0) < (a.minGrade or 0) then
            MRPD.dbg('access: DENY src %s — grade %d < minGrade %d', tostring(src), job.grade or 0, a.minGrade or 0)
            return false
        end
        if a.requireOnDuty and not job.onDuty then
            MRPD.dbg('access: DENY src %s — off duty (requireOnDuty)', tostring(src))
            return false
        end
        return true
    end

    --- Instructor-tier access (stricter than HasAccess). Pass a module's
    --- InstructorAccess table { ace, job, minGrade }:  showcase -> ACE -> job+grade.
    --- Config.debug NEVER grants access — it is logging-only. Standalone = ACE only.
    function Framework.HasInstructorAccess(src, access)
        if not access then return false end
        if (Config.access or {}).showcase then return true end
        if access.ace and IsPlayerAceAllowed(src, access.ace) then return true end

        local standalone = (Framework.name == 'standalone') or (Framework.name == 'custom' and not CustomGetJob)
        if standalone then
            MRPD.dbg('access: DENY src %s — instructor check in standalone mode (via %s), ACE %s not granted', tostring(src), tostring(Framework.via), tostring(access.ace))
            return false
        end

        local job = Framework.GetJob(src)
        if not job or not job.name then
            MRPD.dbg('access: DENY src %s — instructor check, framework=%s returned no job', tostring(src), Framework.name)
            return false
        end

        -- Instructor jobs: access.jobs (list) OR access.job (single, legacy) OR — if neither is
        -- set — the SAME list as regular access (Config.access.jobs), so multi-department servers
        -- work without re-listing departments. minGrade adds the rank floor on top.
        local jobs = access.jobs or (access.job and { access.job })
            or (Config.access and Config.access.jobs) or {}
        local name = job.name:lower()
        local ok = false
        for _, j in ipairs(jobs) do
            if name == tostring(j):lower() then ok = true break end
        end
        if not ok then
            if Config.debug then
                MRPD.dbg('access: DENY src %s — instructor check, job "%s" not in [%s]', tostring(src), name, table.concat(jobs, ', '))
            end
            return false
        end
        if (job.grade or 0) < (access.minGrade or 0) then
            MRPD.dbg('access: DENY src %s — instructor check, grade %d < minGrade %d', tostring(src), job.grade or 0, access.minGrade or 0)
            return false
        end
        return true
    end

    --- Public export: does MRPD consider this player an officer? Same policy as
    --- every police-gated feature (jobs/grade/duty/ACE/showcase). Read-only, so
    --- other resources (dispatch, evidence, MDT) can gate off the SAME rule.
    ---@param src number
    ---@return boolean
    exports('IsOfficer', function(src)
        return Framework.HasAccess(tonumber(src) or src)
    end)
else
    ------------------------------------------------------------------ CLIENT ----
    -- The client does NO detection: it takes the server verdict, then only waits
    -- for the named resources to be started locally (a joining client may still
    -- be starting resources in server order).
    local function captureClientCore()
        local res = (Framework.name == 'qbcore' and 'qb-core')
            or (Framework.name == 'esx' and 'es_extended') or nil
        if not res then return end
        local deadline = GetGameTimer() + 15000
        while GetResourceState(res) ~= 'started' and GetGameTimer() < deadline do Wait(100) end
        if GetResourceState(res) ~= 'started' then
            MRPD.error('bridge', ('%s never reached \'started\' on this client — job checks will fail'):format(res))
            return
        end
        local ok, core = pcall(function()
            if res == 'qb-core' then return exports['qb-core']:GetCoreObject() end
            return exports['es_extended']:getSharedObject()
        end)
        if ok then
            if res == 'qb-core' then QBCore = core else ESX = core end
        else
            MRPD.error('bridge', ('%s core object grab failed: %s'):format(res, tostring(core)))
        end
    end

    CreateThread(function()
        local t0 = GetGameTimer()
        local bridge = lib.callback.await('mrpd:bridge', false)
        if type(bridge) ~= 'table' then
            -- server handler errored (half-edited open file?) — stay standalone
            -- but DO resolve, so nothing downstream waits forever.
            MRPD.error('bridge', 'mrpd:bridge returned nothing — server bridge errored? Client staying standalone.')
            Framework.resolved = true
            return
        end
        Framework.name   = bridge.framework
        Framework.target = bridge.target
        Framework.via    = bridge.via
        Framework.ms = GetGameTimer() - t0
        -- resolve BEFORE the core grab: the target bridge only needs the verdict,
        -- and captureClientCore may legitimately wait ~15s for a late local
        -- resource. GetJob nil-guards until the core object lands.
        Framework.resolved = true
        MRPD.dbg('bridge: received in %dms — framework=%s target=%s (%s)',
            Framework.ms, Framework.name, Framework.target, tostring(Framework.via))
        captureClientCore()
    end)

    RegisterNetEvent('mrpd:bridgeChanged', function(b)
        MRPD.warn(('bridge: server re-resolved framework=%s (late start) — updating client'):format(b.framework))
        Framework.name = b.framework
        captureClientCore()
    end)

    ---@return {name:string, grade:number, onDuty:boolean}|nil  (local player)
    function Framework.GetJob()
        if Framework.name == 'custom' then return CustomGetJobClient and CustomGetJobClient() or nil end
        local pd
        if Framework.name == 'qbox' then
            local ok, res = pcall(function() return exports.qbx_core:GetPlayerData() end)
            if ok then pd = res else MRPD.dbg('bridge: qbx_core GetPlayerData errored (resource not started locally?)') end
        elseif Framework.name == 'qbcore' then pd = QBCore and QBCore.Functions.GetPlayerData()
        elseif Framework.name == 'esx' then pd = ESX and ESX.GetPlayerData() end
        local j = pd and pd.job
        if not j then return nil end
        if Framework.name == 'esx' then return { name = j.name, grade = j.grade or 0, onDuty = true } end
        return { name = j.name, grade = (j.grade and j.grade.level) or 0, onDuty = j.onduty }
    end
end

-- ── CUSTOM FRAMEWORK HOOKS ────────────────────────────────────────────────────
-- Used only when Config.framework = 'custom'.
--   SERVER:  function CustomGetJob(src)  return { name = 'police', grade = 0, onDuty = true } end
--            function CustomGetName(src) return 'John Doe' end
--   CLIENT:  function CustomGetJobClient() return { name = 'police', grade = 0, onDuty = true } end
