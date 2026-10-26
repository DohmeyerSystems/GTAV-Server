-- VFD gym (server). Detects anim_core and drives the animated gym via CreateGymLocation
-- (new core) / SpawnGymEquipment (old core), exactly like prompt_mrpd_scripts does.
-- Publishes GlobalState.vfdGymAnimCore so clients know whether to show the static
-- `gym` entity set (fallback) or suppress it (animated gym is up).

local C = Config.VFDGym

local function log(m)  print('^5[vfd_gym]^7 ' .. m) end
local function ok(m)   print('^2[vfd_gym]^7 ' .. m) end
local function warn(m) print('^3[vfd_gym] WARN:^7 ' .. m) end
local function err(m)  print('^1[vfd_gym] ERROR:^7 ' .. m) end

local animCoreName, animCoreType   -- resolved core resource + 'new'/'old'

-- ── anim_core discovery ───────────────────────────────────────────────────────
local function isCoreName(r)
    return r and (r:sub(1, 18) == 'prompt_anim_core_2'
        or r == 'prompt_anim_core' or r == 'prompt_anim_core_limited')
end

local function coreInstalled()               -- exists at all (any state)?
    for i = 0, GetNumResources() - 1 do
        if isCoreName(GetResourceByFindIndex(i)) then return true end
    end
    return false
end

local function findStartedCore()             -- returns name, type or nil
    for i = 0, GetNumResources() - 1 do
        local r = GetResourceByFindIndex(i)
        if r and r:sub(1, 18) == 'prompt_anim_core_2' and GetResourceState(r) == 'started' then
            return r, 'new'
        end
    end
    if GetResourceState('prompt_anim_core') == 'started' then return 'prompt_anim_core', 'old' end
    if GetResourceState('prompt_anim_core_limited') == 'started' then return 'prompt_anim_core_limited', 'old' end
    return nil
end

-- ── config validation (so a typo never silently breaks the gym) ───────────────
local function validate()
    local problems, count = {}, 0
    if type(C.coords) ~= 'vector3' then problems[#problems + 1] = 'coords must be a vec3' end
    if type(C.interiorProbe) ~= 'vector3' then problems[#problems + 1] = 'interiorProbe must be a vec3' end
    if type(C.entitySet) ~= 'string' or C.entitySet == '' then problems[#problems + 1] = 'entitySet must be a non-empty string' end
    for t, list in pairs(C.props or {}) do
        if type(list) ~= 'table' then
            problems[#problems + 1] = ('props.%s must be a table'):format(t)
        else
            for i, sp in ipairs(list) do
                count = count + 1
                local coord = (t == 'bench') and sp.coords or sp
                if type(coord) ~= 'vector4' then
                    problems[#problems + 1] = ('props.%s[%d] must be a vec4%s'):format(t, i, t == 'bench' and ' at .coords' or '')
                end
            end
        end
    end
    return problems, count
end

-- ── spawning ──────────────────────────────────────────────────────────────────
local function locationData()
    return {
        coords            = C.coords,
        renderDistance    = C.renderDistance,
        props             = C.props,
        requireMembership = C.requireMembership,
        blip              = C.blip,
    }
end

local function createNew()
    for attempt = 1, 5 do
        local pok, cok, cerr = pcall(function()
            return exports[animCoreName]:CreateGymLocation(C.location, locationData())
        end)
        if pok and (cok or cerr == 'Location already exists') then return true end
        warn(('CreateGymLocation attempt %d/5 failed: %s'):format(attempt, tostring(not pok and cok or cerr)))
        Wait(1000)
    end
    return false
end

local function spawnOld()
    local benchSkipped = false
    for equipType, list in pairs(C.props) do
        if equipType == 'bench' then
            benchSkipped = true
        else
            for i, sp in ipairs(list) do
                local inst = ('vfd_%s_%d'):format(equipType, i)
                local pok = pcall(function()
                    return exports[animCoreName]:SpawnGymEquipment(equipType, vec3(sp.x, sp.y, sp.z), sp.w or 0.0, C.location, inst)
                end)
                if not pok and C.debug then warn('SpawnGymEquipment failed: ' .. inst) end
            end
        end
    end
    if benchSkipped then
        warn("old anim_core can't animate 'bench' — the 2 bench presses will be missing. Use prompt_anim_core_2 for full equipment.")
    end
    return true
end

local function spawn()
    return (animCoreType == 'new') and createNew() or spawnOld()
end

local function publish(active)
    GlobalState.vfdGymAnimCore = active   -- true = animated up, false = show static set
end

-- ── boot ──────────────────────────────────────────────────────────────────────
CreateThread(function()
    local problems, count = validate()
    if #problems > 0 then
        for _, p in ipairs(problems) do err('config: ' .. p) end
        err("gym config invalid (see above) → static '" .. tostring(C.entitySet) .. "' entity set fallback.")
        publish(false)
        return
    end

    if C.mode == 'static' then
        ok(("mode=static → showing the '%s' entity set (interior @ %s). anim_core ignored."):format(C.entitySet, C.interiorProbe))
        publish(false)
        return
    end

    if not coreInstalled() then
        warn(("anim_core not installed → static '%s' entity set fallback. Add prompt_anim_core_2 for the animated gym."):format(C.entitySet))
        publish(false)
        return
    end

    log('mode=auto → waiting for anim_core to start...')
    Wait(2000)
    local deadline = GetGameTimer() + 20000
    repeat
        animCoreName, animCoreType = findStartedCore()
        if animCoreName then break end
        Wait(1000)
    until GetGameTimer() > deadline

    if not animCoreName then
        warn(("anim_core is installed but didn't start in time → static '%s' entity set fallback."):format(C.entitySet))
        publish(false)
        return
    end

    Wait(1500)   -- let the core finish its own init
    if spawn() then
        publish(true)
        ok(('animated gym active via %s (%s core) — %d pieces. Static entity set suppressed.'):format(animCoreName, animCoreType, count))
    else
        err(("couldn't create the animated gym via %s after retries → static '%s' entity set fallback."):format(animCoreName, C.entitySet))
        publish(false)
    end
end)

-- anim_core (re)started after us → rebuild and switch to animated
AddEventHandler('onResourceStart', function(res)
    if C.mode ~= 'auto' or not isCoreName(res) then return end
    Wait(2000)
    animCoreName, animCoreType = findStartedCore()
    if not animCoreName then return end
    if spawn() then
        publish(true)
        ok('anim_core ' .. res .. ' (re)started → animated gym rebuilt.')
    else
        publish(false)
        err('anim_core ' .. res .. ' started but the gym rebuild failed → static fallback.')
    end
end)

-- anim_core stopped at runtime → fall back to static so the gym isn't left empty
AddEventHandler('onResourceStop', function(res)
    if C.mode ~= 'auto' or res ~= animCoreName then return end
    warn('anim_core ' .. res .. ' stopped → switching to the static entity set.')
    animCoreName, animCoreType = nil, nil
    publish(false)
end)
