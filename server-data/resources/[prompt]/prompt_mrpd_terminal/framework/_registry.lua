-- ============================================================================
-- Framework layer — identity/job/duty adapter axis (ORTHOGONAL to MDT adapters)
-- ============================================================================
-- MDT adapters (wasabi/lb/p_mdt/…) own POLICE DATA. This layer owns FRAMEWORK
-- IDENTITY. MDT adapters must never contain framework branches — they call
-- the `Framework` facade below.
--
-- Adding a NEW framework = drop framework/<id>.lua calling RegisterFramework()
-- with this contract + add one line to fxmanifest.lua. Every adapter function
-- works with it immediately — nothing else changes.
--
-- Contract (all functions take/return the NORMALIZED shapes, never raw ones):
--   id                 string      unique key, e.g. 'qb'
--   priority           number      lower = preferred when several detect (qbx=1, qb=2, esx=3)
--   detect()           boolean     is this framework running
--   resolveIdentifier(src)         -> string?   citizenid/identifier for a server id
--   identifierToSource(identifier) -> number?   online server id for an identifier (nil = offline)
--   getJob(src)        -> { name, label, grade:number, gradeLabel, onDuty:boolean }?
--   getName(src)       -> "First Last"?         character (NOT account) name
--   onlinePlayers()    -> map identifier -> { source:number, job = <getJob shape> }
--   setDuty(src, on)   -> ok:boolean, err?      toggle framework duty
--   setLicenseMeta(targetSrc, licenseId, granted) -> ok:boolean, err?
--   db = { players, vehicles }                  table names for read-only SQL fallbacks
-- ============================================================================

FrameworkAdapters = FrameworkAdapters or {}

function RegisterFramework(def)
    assert(def.id, 'framework module must have an id')
    assert(def.detect, 'framework module must have a detect() fn')
    FrameworkAdapters[def.id] = def
end

-- ----------------------------------------------------------------------------
-- Facade — resolved lazily so boot order never matters. Config.framework
-- forces an id; 'auto' picks the lowest-priority detected module.
-- ----------------------------------------------------------------------------

Framework = { id = nil }

local active = nil

local function resolve()
    if active and active.detect() then return active end
    active = nil
    local forced = Config.framework
    if forced and forced ~= 'auto' then
        local def = FrameworkAdapters[forced]
        if def and def.detect() then active = def end
    else
        local best
        for _, def in pairs(FrameworkAdapters) do
            if def.detect() and (not best or (def.priority or 99) < (best.priority or 99)) then
                best = def
            end
        end
        active = best
    end
    Framework.id = active and active.id or nil
    return active
end

-- Every facade call is pcall'd: a framework-side error degrades to nil/false,
-- it never kills the calling adapter's callback.
local function call(method, ...)
    local impl = resolve()
    if not impl or not impl[method] then return nil end
    local ok, a, b = pcall(impl[method], ...)
    if not ok then
        if Config.debug then
            print(('^3[MRPD Terminal/framework]^7 %s.%s failed: %s'):format(impl.id, method, tostring(a)))
        end
        return nil
    end
    return a, b
end

-- Warm the detection (e.g. from adapter boot threads / test batteries) so
-- Framework.id is readable without a prior facade call.
function Framework.ensure()                      return resolve() ~= nil end

function Framework.resolveIdentifier(src)        return call('resolveIdentifier', src) end
function Framework.identifierToSource(identifier) return call('identifierToSource', identifier) end
function Framework.getJob(src)                   return call('getJob', src) end
function Framework.getName(src)                  return call('getName', src) end
function Framework.onlinePlayers()               return call('onlinePlayers') or {} end

function Framework.setDuty(src, onDuty)
    local impl = resolve()
    if not impl then return false, 'no framework detected' end
    local ok, a, b = pcall(impl.setDuty, src, onDuty)
    if not ok then return false, tostring(a) end
    return a, b
end

function Framework.setLicenseMeta(targetSrc, licenseId, granted)
    local impl = resolve()
    if not impl then return false, 'no framework detected' end
    local ok, a, b = pcall(impl.setLicenseMeta, targetSrc, licenseId, granted)
    if not ok then return false, tostring(a) end
    return a, b
end

-- Table names for read-only SQL fallbacks (nil-safe defaults keep queries valid)
function Framework.dbTable(key)
    local impl = resolve()
    return (impl and impl.db and impl.db[key]) or nil
end
