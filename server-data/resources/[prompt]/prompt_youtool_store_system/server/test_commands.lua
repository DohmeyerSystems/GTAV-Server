--[[
    YouTool Store — Tester Commands

    Mission: zero-crash diagnostic harness for testers. Every external call is
    pcall-wrapped, every nil is checked, every phase runs in isolation so one
    broken integration cannot abort the rest. Output goes to console + chat +
    a per-run log file (data/test_logs/<ts>_<src>_<identifier>.log). LRU
    rotation via .index.json keeps the directory bounded.

    Commands (all gated by Config.TestCommands.enabled and acePerm/admin job):
      /youtool_testall      [serverId]   — runs the full battery
      /youtool_diag         [serverId]   — env + adapter detection only (read-only)
      /youtool_owntest      [serverId]   — ownership + houses listing
      /youtool_addsingle    [serverId]   — adds 1 cheap item, verifies persistence
      /youtool_testcheckout [serverId]   — full money + checkout round-trip
      /youtool_catalogcheck              — validates every catalog entry
      /youtool_validate_full [serverId]  — feeds every catalog item to the active housing
                                           adapter and reports which it accepts vs rejects.
                                           SLOW + DESTRUCTIVE — every accept inserts a real
                                           row into the test property's stash.
      /youtool_validate_sample [serverId] — same as above but only the first 200 items.
                                            Use this on slow adapters (rtx_housing) where
                                            the full 2112 audit can hang the watchdog.
      /youtool_vms_test [citizenid]      — vms_housing integration battery (headless;
                                           defaults to citizenid JZC48490). Destructive:
                                           fills the test property's furniture limit.

    A missing [serverId] targets the caller. Numeric or 'me' both work.
]]

if not Config or not Config.TestCommands or not Config.TestCommands.enabled then
    return
end

local TC = Config.TestCommands
local LOG_DIR  = (TC.logDir or 'data/test_logs/'):gsub('\\', '/')
if not LOG_DIR:match('/$') then LOG_DIR = LOG_DIR .. '/' end
local MAX_LOGS = tonumber(TC.maxLogs) or 50
local ACE_PERM = TC.acePerm or 'youtool.tester'
local ADMIN_PERM = (Config.PriceAdmin and Config.PriceAdmin.acePermission) or 'youtool.admin'
local ADMIN_JOBS = (Config.PriceAdmin and Config.PriceAdmin.jobs) or {}

local resourceName = GetCurrentResourceName()

-- ----------------------------------------------------------------
-- Safe helpers
-- ----------------------------------------------------------------
local function safeCall(fn, ...)
    if type(fn) ~= 'function' then
        return false, 'not a function'
    end
    return pcall(fn, ...)
end

local function tostr(v)
    local ok, s = pcall(tostring, v)
    if ok then return s end
    return '<tostring failed>'
end

local function tlen(t)
    if type(t) ~= 'table' then return 0 end
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

-- ----------------------------------------------------------------
-- Output sink — collects lines for log + emits to console/chat
-- ----------------------------------------------------------------
local function newReport(src, target)
    local lines = {}
    local r = {
        src = src,
        target = target,
        passed = 0,
        failed = 0,
        warned = 0,
        startedAt = os.time(),
        lines = lines,
    }

    local function emit(prefix, color, msg)
        local line = ('%s %s'):format(prefix, msg)
        lines[#lines + 1] = ('[%s] %s'):format(prefix, msg)
        -- Console (always)
        local ok = pcall(print, ('^7[YouTool/Test] %s%s^7'):format(color, line))
        if not ok then pcall(print, '[YouTool/Test] (print failed)') end
    end

    function r:header(text)
        local bar = string.rep('=', 60)
        emit('=====', '^5', bar)
        emit('PHASE', '^5', text)
        emit('=====', '^5', bar)
    end
    function r:info(msg)  emit('INFO ', '^7', tostr(msg)) end
    -- logOnly writes to the persisted log file but skips console + chat output.
    -- Use for bulk dumps (e.g. all 700+ rejected models) that would flood chat.
    function r:logOnly(msg) lines[#lines + 1] = ('[LOG  ] %s'):format(tostr(msg)) end
    function r:pass(msg)  self.passed = self.passed + 1; emit('PASS ', '^2', tostr(msg)) end
    function r:warn(msg)  self.warned = self.warned + 1; emit('WARN ', '^3', tostr(msg)) end
    function r:fail(msg, fix)
        self.failed = self.failed + 1
        emit('FAIL ', '^1', tostr(msg))
        if fix then emit(' >>>', '^3', 'suggested fix: ' .. tostr(fix)) end
    end

    function r:finalize()
        local secs = os.time() - self.startedAt
        emit('-----', '^7', string.rep('-', 60))
        emit('DONE ', '^6', ('%d passed | %d warned | %d failed | %ds elapsed'):format(
            self.passed, self.warned, self.failed, secs))
        return self.lines
    end

    return r
end

-- ----------------------------------------------------------------
-- Log persistence + LRU rotation
-- ----------------------------------------------------------------
local function writeLogFile(report, identifier)
    local ts = os.time()
    local ident = (identifier or 'unknown'):gsub('[^%w_-]', '_')
    local fileName = ('%d_%d_%s.log'):format(ts, report.src or 0, ident)
    local fullPath = LOG_DIR .. fileName
    local body = ('YouTool tester run\nresource=%s\nsource=%s\nidentifier=%s\ntimestamp=%d\n\n%s\n'):format(
        resourceName, tostr(report.src), tostr(identifier), ts,
        table.concat(report.lines, '\n'))

    local ok, result = pcall(SaveResourceFile, resourceName, fullPath, body, -1)
    -- FXServer's SaveResourceFile native returns 1 on success, 0/false on
    -- failure. The Lua wrapper sometimes surfaces it as a number, sometimes
    -- as a boolean — accept both truthy forms.
    local saved = ok and (result == true or result == 1)
    if not saved then
        print(('[YouTool/Test] ^3WARN: SaveResourceFile failed for %s (ok=%s result=%s)^7'):format(
            fullPath, tostring(ok), tostring(result)))
    end
    return fileName, saved
end

-- LRU: keep an index of saved logs in <LOG_DIR>.index.json. Trim oldest.
local function rotateLogs(newFile)
    local indexPath = LOG_DIR .. '.index.json'
    local index = {}
    local raw = LoadResourceFile(resourceName, indexPath)
    if raw and #raw > 0 then
        local ok, decoded = pcall(json.decode, raw)
        if ok and type(decoded) == 'table' then index = decoded end
    end
    table.insert(index, { file = newFile, ts = os.time() })

    -- Trim to MAX_LOGS, oldest first
    while #index > MAX_LOGS do
        local victim = table.remove(index, 1)
        if victim and victim.file then
            -- Overwrite with empty body — best we can do without os.remove
            pcall(SaveResourceFile, resourceName, LOG_DIR .. victim.file, '', -1)
        end
    end

    pcall(SaveResourceFile, resourceName, indexPath, json.encode(index), -1)
end

-- ----------------------------------------------------------------
-- Auth
-- ----------------------------------------------------------------
local function isAuthorized(src)
    if src == 0 then return true end -- console
    if IsPlayerAceAllowed(src, ACE_PERM) then return true end
    if IsPlayerAceAllowed(src, ADMIN_PERM) then return true end
    -- Job match (QBCore-style) — pulled via export, framework.lua keeps QBCore local
    local ok, ident = pcall(function()
        if GetResourceState('qb-core') ~= 'started' then return nil end
        local QB = exports['qb-core']:GetCoreObject()
        if not QB or not QB.Functions then return nil end
        local p = QB.Functions.GetPlayer(src)
        if p and p.PlayerData and p.PlayerData.job then
            return p.PlayerData.job.name
        end
        return nil
    end)
    if ok and ident then
        for _, j in ipairs(ADMIN_JOBS) do
            if j == ident then return true end
        end
    end
    return false
end

-- These tests spend the target's money and put furniture in their house, so a
-- player can only test themselves; another player can only be targeted from the
-- server console.
local function resolveTarget(src, args)
    local arg1 = args and args[1]
    if not arg1 or arg1 == '' or arg1 == 'me' then
        return src
    end
    if src ~= 0 then return src end
    local n = tonumber(arg1)
    if not n then return nil end
    -- Validate player exists
    if GetPlayerName(n) == nil then return nil end
    return n
end

-- ----------------------------------------------------------------
-- Phase implementations — each returns nothing; reports its own results.
-- Wrap each in pcall when invoking from runner.
-- ----------------------------------------------------------------
local Phases = {}

function Phases.environment(r)
    r:header('1. ENVIRONMENT')
    r:info('resource = ' .. resourceName)
    r:info('os.time   = ' .. tostr(os.time()))
    if FrameworkAdapter and FrameworkAdapter.GetFramework then
        local ok, fw = safeCall(FrameworkAdapter.GetFramework)
        if ok then r:info('framework = ' .. tostr(fw))
        else r:warn('FrameworkAdapter.GetFramework crashed: ' .. tostr(fw)) end
    else
        r:fail('FrameworkAdapter not loaded',
            'check fxmanifest server_scripts order — framework.lua must load before this file')
    end
    if HousingAdapter and HousingAdapter.GetName then
        local ok, name = safeCall(HousingAdapter.GetName)
        if ok then
            r:info('housing adapter = ' .. tostr(name))
            if name == 'none' then
                r:warn('No housing system detected. Furniture purchases will be blocked.')
            end
        else
            r:warn('HousingAdapter.GetName crashed: ' .. tostr(name))
        end
    else
        r:fail('HousingAdapter not loaded',
            'check fxmanifest server_scripts — adapters/init.lua must load before integrations')
    end
    if Config and Config.Stores then
        r:info('configured stores = ' .. tostr(#Config.Stores))
    end
end

function Phases.catalog(r)
    r:header('2. CATALOG')
    if not catalogById then
        r:fail('catalogById global not exposed',
            'server/main.lua must define catalogById at file scope (see loadCatalog)')
        return
    end
    local count = tlen(catalogById)
    if count == 0 then
        r:fail('catalog is empty', 'verify data/catalog.json exists and parses as JSON array')
        return
    end
    r:pass('catalog loaded with ' .. count .. ' items')
    -- Sample 3 random items
    local sampled = 0
    for id, item in pairs(catalogById) do
        if sampled >= 3 then break end
        if not item.model then r:warn(('catalog id=%s has no model'):format(tostr(id)))
        elseif not item.price then r:warn(('catalog id=%s has no price'):format(tostr(id)))
        else r:info(('sample id=%s model=%s price=%s'):format(tostr(id), tostr(item.model), tostr(item.price))) end
        sampled = sampled + 1
    end
end

function Phases.config(r)
    r:header('3. CONFIG')
    if not Config then
        r:fail('Config not loaded')
        return
    end
    r:info('Config.Debug          = ' .. tostr(Config.Debug))
    r:info('Config.PriceAdmin.enabled = ' .. tostr(Config.PriceAdmin and Config.PriceAdmin.enabled))
    r:info('Config.PriceAtlas.enabled = ' .. tostr(Config.PriceAtlas and Config.PriceAtlas.enabled))
    r:info('Config.Cart.maxItems  = ' .. tostr(Config.Cart and Config.Cart.maxItems))
    r:pass('Config block accessible')
end

function Phases.adapterPresence(r)
    r:header('4. ADAPTER PRESENCE')
    if not HousingAdapter then r:fail('HousingAdapter missing'); return end
    local methods = { 'IsActive','GetName','PlayerOwnsHouse','GetPlayerHouses','AddFurniture','AddMultipleFurniture','VerifyFurniturePlaced' }
    for _, m in ipairs(methods) do
        if type(HousingAdapter[m]) == 'function' then
            r:pass('HousingAdapter.' .. m .. '() present')
        else
            r:warn('HousingAdapter.' .. m .. '() missing')
        end
    end
end

function Phases.identifier(r, target)
    r:header('5. IDENTIFIER')
    if not target or target <= 0 then
        r:warn('no target player to test against')
        return nil
    end
    if not FrameworkAdapter or not FrameworkAdapter.GetIdentifier then
        r:fail('FrameworkAdapter.GetIdentifier missing')
        return nil
    end
    local ok, ident = safeCall(FrameworkAdapter.GetIdentifier, target)
    if not ok then
        r:fail('GetIdentifier crashed: ' .. tostr(ident),
            'check framework.lua — player ' .. target .. ' may not exist or framework not initialized')
        return nil
    end
    if not ident then
        r:fail('identifier is nil for player ' .. target,
            'player not loaded into framework yet — try after they finish spawning')
        return nil
    end
    r:pass('identifier = ' .. tostr(ident))
    return ident
end

function Phases.ownership(r, target)
    r:header('6. OWNERSHIP')
    if not target or target <= 0 then
        r:warn('no target to test ownership for')
        return nil
    end
    if not HousingAdapter or not HousingAdapter.IsActive() then
        r:warn('no housing adapter active — skipping ownership phase')
        return nil
    end

    local ok, owns = safeCall(HousingAdapter.PlayerOwnsHouse, target)
    if not ok then
        r:fail('PlayerOwnsHouse crashed: ' .. tostr(owns),
            'adapter ' .. tostr(HousingAdapter.GetName()) .. ' raised an error — see console stack')
        return nil
    end
    r:info('PlayerOwnsHouse = ' .. tostr(owns))

    local ok2, houses = safeCall(HousingAdapter.GetPlayerHouses, target)
    if not ok2 then
        r:fail('GetPlayerHouses crashed: ' .. tostr(houses))
        return nil
    end
    if type(houses) ~= 'table' then
        r:fail('GetPlayerHouses returned ' .. type(houses) .. ' (expected table)')
        return nil
    end
    r:pass(('GetPlayerHouses returned %d house(s)'):format(#houses))
    for i, h in ipairs(houses) do
        if i > 5 then r:info(('... +%d more'):format(#houses - 5)); break end
        r:info(('  [%d] id=%s name=%s'):format(i, tostr(h.id), tostr(h.name)))
    end
    return houses
end

local function pickCheapItem()
    if not catalogById then return nil end
    local best
    for _, item in pairs(catalogById) do
        if item and item.model and item.price and tonumber(item.price) then
            if not best or tonumber(item.price) < tonumber(best.price) then
                best = item
            end
        end
    end
    return best
end

local function pickItems(n)
    if not catalogById then return {} end
    local items = {}
    for _, item in pairs(catalogById) do
        if item and item.model and item.price then
            items[#items + 1] = item
            if #items >= n then break end
        end
    end
    return items
end

function Phases.singleAdd(r, target, houses)
    r:header('7. SINGLE ADD + VERIFY')
    if not target or target <= 0 then r:warn('no target'); return end
    if type(houses) ~= 'table' or #houses == 0 then
        r:warn('player owns no houses — skipping single-add')
        return
    end
    if not HousingAdapter or not HousingAdapter.IsActive() then
        r:warn('no adapter active'); return
    end

    local item = pickCheapItem()
    if not item then
        r:fail('no usable catalog item found for test',
            'verify catalog has at least one entry with model + numeric price')
        return
    end
    local houseId = houses[1].id
    r:info(('attempting AddFurniture: house=%s model=%s'):format(tostr(houseId), tostr(item.model)))

    local before, _ = 0, nil
    local okBefore, beforeCount = safeCall(HousingAdapter.VerifyFurniturePlaced, target, houseId, item.model)
    if okBefore then before = tonumber(beforeCount) or 0 end

    local ok, success, err = safeCall(HousingAdapter.AddFurniture, target, houseId, {
        id = item.id, model = item.model, name = item.name, price = item.price,
    })
    if not ok then
        r:fail('AddFurniture crashed: ' .. tostr(success),
            'adapter ' .. tostr(HousingAdapter.GetName()) .. ' raised an error')
        return
    end
    if not success then
        r:fail('AddFurniture returned false: ' .. tostr(err),
            'check housing script logs / DB connection / ownership match')
        return
    end
    r:pass('AddFurniture call returned true')

    -- Async adapters (brutal, rtx) persist after a round-trip: poll until the row
    -- lands, then wait again so a late duplicate write is counted too.
    local okAfter, afterCount, vErr
    for _ = 1, 10 do
        Wait(250)
        okAfter, afterCount, vErr = safeCall(HousingAdapter.VerifyFurniturePlaced, target, houseId, item.model)
        if okAfter and (tonumber(afterCount) or 0) > before then break end
    end
    Wait(1000)
    okAfter, afterCount, vErr = safeCall(HousingAdapter.VerifyFurniturePlaced, target, houseId, item.model)
    if not okAfter then
        r:warn('VerifyFurniturePlaced crashed: ' .. tostr(afterCount))
        return
    end
    if afterCount == nil then
        r:warn('verify could not confirm persistence: ' .. tostr(vErr))
        return
    end
    afterCount = tonumber(afterCount) or 0
    if afterCount == before + 1 then
        r:pass(('persistence confirmed: %d → %d row(s) for model'):format(before, afterCount))
    elseif afterCount > before + 1 then
        r:fail(('DUPLICATE delivery: %d → %d row(s) for ONE item'):format(before, afterCount),
            'the player paid for 1 and received ' .. (afterCount - before))
    else
        r:fail(('persistence NOT confirmed: still %d row(s) (was %d)'):format(afterCount, before),
            'AddFurniture returned true but DB count did not increase — check housing export semantics')
    end
end

function Phases.bulkAdd(r, target, houses)
    r:header('8. BULK ADD + VERIFY')
    if not target or target <= 0 then r:warn('no target'); return end
    if type(houses) ~= 'table' or #houses == 0 then
        r:warn('player owns no houses — skipping bulk-add')
        return
    end
    if not HousingAdapter or not HousingAdapter.IsActive() then
        r:warn('no adapter active'); return
    end

    local items = pickItems(3)
    if #items < 1 then
        r:warn('not enough catalog items for bulk test')
        return
    end
    local houseId = houses[1].id
    r:info(('attempting AddMultipleFurniture: house=%s items=%d'):format(tostr(houseId), #items))

    local payload, before, expected = {}, {}, {}
    for _, it in ipairs(items) do
        payload[#payload + 1] = { id = it.id, model = it.model, name = it.name, price = it.price }
        expected[it.model] = (expected[it.model] or 0) + 1
        if before[it.model] == nil then
            local okB, c = safeCall(HousingAdapter.VerifyFurniturePlaced, target, houseId, it.model)
            before[it.model] = okB and (tonumber(c) or 0) or 0
        end
    end

    local ok, success, addedCount, err = safeCall(HousingAdapter.AddMultipleFurniture, target, houseId, payload)
    if not ok then
        r:fail('AddMultipleFurniture crashed: ' .. tostr(success))
        return
    end
    addedCount = tonumber(addedCount) or 0
    if addedCount == #items then
        r:pass(('added all %d/%d items'):format(addedCount, #items))
    elseif addedCount > 0 then
        r:warn(('partial add: %d/%d items (err=%s)'):format(addedCount, #items, tostr(err)))
    else
        r:fail(('bulk add failed: 0/%d (err=%s)'):format(#items, tostr(err)),
            'check housing export — AddMultipleFurniture returned no successes')
        return
    end

    -- Some adapters (rtx_housing, brutal_housing) persist asynchronously
    -- via read-modify-write on a JSON column — a fixed Wait can race the
    -- commit. Poll-with-timeout: re-check each model up to ~1.5s, exit
    -- early as soon as it shows up. Cheap on fast adapters, robust on slow.
    Wait(200)

    -- Exact delta per model: a duplicate write is a billing bug, not a pass.
    for model, want in pairs(expected) do
        local delta, vErr, lastOk = 0, nil, false
        for attempt = 1, 7 do  -- up to 7 × 200ms = 1.4s additional
            local okV, c, e = safeCall(HousingAdapter.VerifyFurniturePlaced, target, houseId, model)
            lastOk, delta, vErr = okV, (tonumber(c) or 0) - before[model], e
            if okV and delta >= want then break end
            Wait(200)
        end
        if lastOk and delta >= want then
            Wait(1000)   -- let a late duplicate land before judging
            local okV, c = safeCall(HousingAdapter.VerifyFurniturePlaced, target, houseId, model)
            if okV then delta = (tonumber(c) or 0) - before[model] end
        end
        if not lastOk then
            r:warn(('verify model=%s crashed: %s'):format(tostr(model), tostr(vErr)))
        elseif delta == want then
            r:pass(('verify model=%s +%d row(s)'):format(tostr(model), delta))
        elseif delta > want then
            r:fail(('DUPLICATE delivery: model=%s +%d row(s) for %d item(s)'):format(tostr(model), delta, want))
        else
            r:warn(('verify model=%s +%d row(s), expected +%d'):format(tostr(model), delta, want))
        end
    end
end

function Phases.moneyRoundtrip(r, target)
    r:header('9. MONEY ROUNDTRIP')
    if not target or target <= 0 then r:warn('no target'); return end
    if not FrameworkAdapter then r:fail('FrameworkAdapter missing'); return end

    local AMOUNT = 1
    local okR, removed = safeCall(FrameworkAdapter.RemoveMoney, target, AMOUNT, 'bank')
    if not okR then
        r:fail('RemoveMoney crashed: ' .. tostr(removed),
            'player may not have a bank account or framework not initialized')
        return
    end
    if not removed then
        r:warn('RemoveMoney returned false — player may have $0 bank, refunding skipped')
        return
    end
    r:pass('RemoveMoney $' .. AMOUNT .. ' OK')

    local okA, added = safeCall(FrameworkAdapter.AddMoney, target, AMOUNT, 'bank')
    if not okA then
        r:fail('AddMoney crashed: ' .. tostr(added),
            'CRITICAL: $' .. AMOUNT .. ' was removed but refund failed — manually refund player ' .. target)
        return
    end
    if not added then
        r:fail('AddMoney returned false', 'CRITICAL: $' .. AMOUNT .. ' was removed but refund failed')
        return
    end
    r:pass('AddMoney $' .. AMOUNT .. ' OK — money roundtrip clean')
end

function Phases.checkout(r, target, houses)
    r:header('10. CHECKOUT (REAL TRANSACTION)')
    if not target or target <= 0 then r:warn('no target'); return end
    if type(houses) ~= 'table' or #houses == 0 then
        r:warn('player owns no houses — checkout requires ownership'); return
    end
    if not _G.ProcessFurniturePurchase then
        r:fail('ProcessFurniturePurchase global not exposed',
            'server/main.lua must define ProcessFurniturePurchase at file scope')
        return
    end
    if not _G.pendingCheckouts then
        r:fail('pendingCheckouts global not exposed',
            'server/main.lua must define pendingCheckouts at file scope')
        return
    end

    local item = pickCheapItem()
    if not item then r:warn('no item to checkout'); return end

    local houseId = houses[1].id
    local total = tonumber(item.price) or 0
    r:info(('staging checkout: 1× %s ($%d) → house %s'):format(tostr(item.model), total, tostr(houseId)))

    -- Simulate validated cart shape used by ProcessFurniturePurchase
    local identifier
    if FrameworkAdapter and FrameworkAdapter.GetIdentifier then
        local okI, ident = pcall(FrameworkAdapter.GetIdentifier, target)
        if okI then identifier = ident end
    end
    _G.pendingCheckouts[target] = {
        cart = { { id = item.id, model = item.model, name = item.name, price = total, quantity = 1 } },
        total = total,
        identifier = identifier or 'tester',
    }

    local ok, err = safeCall(_G.ProcessFurniturePurchase, target, houseId)
    if not ok then
        r:fail('ProcessFurniturePurchase crashed: ' .. tostr(err),
            'CRITICAL: check player ' .. target .. ' bank balance — manual refund may be needed')
        _G.pendingCheckouts[target] = nil
        return
    end
    r:pass('ProcessFurniturePurchase completed without error (REAL $' .. total .. ' charged)')
end

-- ----------------------------------------------------------------
-- Full catalog validation — calls AddFurniture for every catalog
-- item and reports which models the active housing system accepts
-- vs rejects. Slow (~30s on fast adapters, several minutes on
-- adapters with per-call Wait throttles). Destructive: every accept
-- inserts a real row into the test property's furniture stash.
-- Run on a throwaway test property, not on production data.
-- ----------------------------------------------------------------
function Phases.fullCatalogValidate(r, target, houses, sampleLimit)
    if sampleLimit then
        r:header(('CATALOG VALIDATION SAMPLE (first %d items)'):format(sampleLimit))
    else
        r:header('FULL CATALOG VALIDATION (slow — runs every catalog item)')
    end
    if not target or target <= 0 then r:warn('no target'); return end
    if type(houses) ~= 'table' or #houses == 0 then
        r:warn('player owns no houses — skipping full validation')
        return
    end
    if not HousingAdapter or not HousingAdapter.IsActive() then
        r:warn('no adapter active'); return
    end
    if not catalogById then r:fail('catalogById missing'); return end

    local houseId = houses[1].id
    local adapter = HousingAdapter.GetName()

    -- Sort so output order is deterministic across runs
    local items = {}
    for _, item in pairs(catalogById) do
        if item and item.model then items[#items + 1] = item end
    end
    table.sort(items, function(a, b) return tostring(a.model) < tostring(b.model) end)

    if sampleLimit and sampleLimit > 0 and sampleLimit < #items then
        local capped = {}
        for j = 1, sampleLimit do capped[j] = items[j] end
        items = capped
    end

    r:info(('adapter=%s house=%s items=%d'):format(tostr(adapter), tostr(houseId), #items))
    r:warn('every accepted model persists into your test property — clean up afterwards')

    local accepted = 0
    local rejected = 0
    local crashed = 0
    local rejectByReason = {}
    local startedAt = os.clock()
    local lastTick = os.time()
    local lastYield = GetGameTimer and GetGameTimer() or 0  -- ms-precision clock

    for i, item in ipairs(items) do
        local ok, success, err = safeCall(HousingAdapter.AddFurniture, target, houseId, {
            id = item.id, model = item.model, name = item.name, price = item.price,
        })

        if not ok then
            crashed = crashed + 1
            local reason = 'crash: ' .. tostr(success)
            rejectByReason[reason] = rejectByReason[reason] or {}
            rejectByReason[reason][#rejectByReason[reason] + 1] = item.model
        elseif success then
            accepted = accepted + 1
        else
            rejected = rejected + 1
            local reason = tostr(err) ~= '' and tostr(err) or 'no error message'
            rejectByReason[reason] = rejectByReason[reason] or {}
            rejectByReason[reason][#rejectByReason[reason] + 1] = item.model
        end

        if os.time() - lastTick >= 10 then
            r:info(('progress: %d/%d (accepted=%d rejected=%d crashed=%d)'):format(
                i, #items, accepted, rejected, crashed))
            lastTick = os.time()
        end

        -- Yield whenever we've blocked the server thread for >1000ms so
        -- txAdmin's heartbeat watchdog doesn't kill the server. Adaptive
        -- to per-call cost — rtx_housing's read-modify-write on a growing
        -- JSON column gets progressively slower (~500ms+ per call near
        -- the end), so a fixed every-N-items yield isn't enough.
        local now = GetGameTimer and GetGameTimer() or 0
        if now - lastYield >= 1000 then
            Wait(0)
            lastYield = GetGameTimer and GetGameTimer() or 0
        end
    end

    local elapsed = os.clock() - startedAt
    r:info(('finished in %.1fs — accepted=%d rejected=%d crashed=%d / total=%d'):format(
        elapsed, accepted, rejected, crashed, #items))

    if accepted > 0 then
        r:pass(('%d/%d models accepted by %s'):format(accepted, #items, tostr(adapter)))
    end
    if rejected == 0 and crashed == 0 then
        r:pass('no rejections — full catalog passes')
        return
    end

    -- Grouped by reason so output stays readable even with thousands of items
    local reasons = {}
    for reason, _ in pairs(rejectByReason) do reasons[#reasons + 1] = reason end
    table.sort(reasons)

    if rejected + crashed > 0 then
        r:warn(('%d failures grouped by reason:'):format(rejected + crashed))
    end
    for _, reason in ipairs(reasons) do
        local list = rejectByReason[reason]
        r:info(('  — %s   [%d models]'):format(reason, #list))
        local sample = math.min(8, #list)
        for j = 1, sample do
            r:info(('      %s'):format(list[j]))
        end
        if #list > sample then
            r:info(('      ... +%d more (full list in log file)'):format(#list - sample))
            -- Persist the full list to the log file (silent in console).
            r:logOnly(('FULL REJECT LIST for reason: %s'):format(reason))
            for j = 1, #list do
                r:logOnly(('  %s'):format(list[j]))
            end
        end
    end
end

function Phases.catalogAudit(r)
    r:header('CATALOG AUDIT')
    if not catalogById then r:fail('catalogById missing'); return end
    local total, badModel, badPrice, badName = 0, 0, 0, 0
    for id, item in pairs(catalogById) do
        total = total + 1
        if not item or not item.model or item.model == '' then badModel = badModel + 1 end
        if not item or not tonumber(item.price) then badPrice = badPrice + 1 end
        if not item or not item.name or item.name == '' then badName = badName + 1 end
    end
    r:info(('total catalog entries = %d'):format(total))
    if badModel > 0 then r:warn(('%d entries missing model'):format(badModel)) else r:pass('all entries have model') end
    if badPrice > 0 then r:warn(('%d entries missing/invalid price'):format(badPrice)) else r:pass('all entries have numeric price') end
    if badName  > 0 then r:warn(('%d entries missing name'):format(badName))  else r:pass('all entries have name') end
end

-- ----------------------------------------------------------------
-- Runner
-- ----------------------------------------------------------------
local function runPhases(report, target, identifier, list)
    for _, fn in ipairs(list) do
        local ok, err = pcall(fn.fn, report, target, fn.extra)
        if not ok then
            report:fail(('phase %s crashed: %s'):format(fn.name, tostr(err)),
                'this is a bug in test_commands.lua — please report')
        end
    end

    -- Persist log
    local file, saved = writeLogFile(report, identifier)
    if saved then
        rotateLogs(file)
        report:info('log saved to ' .. LOG_DIR .. tostr(file))
    else
        report:info('log NOT persisted (SaveResourceFile failed) — see console for path')
    end
    report:finalize()
end

local function runFullBattery(src, args)
    if not isAuthorized(src) then
        if src > 0 then
            print(('[YouTool/Test] %s (player %s)'):format('You are not authorized.', tostr(src)))
        end
        return
    end
    local target = resolveTarget(src, args)
    if not target then
        if src > 0 then
            print(('[YouTool/Test] %s (player %s)'):format('Invalid target serverId.', tostr(src)))
        end
        return
    end

    local report = newReport(src, target)
    report:info(('caller=%s target=%s'):format(tostr(src), tostr(target)))

    -- Pre-resolve identifier so we have a filename hint even if identifier phase fails
    local identifier
    if FrameworkAdapter and FrameworkAdapter.GetIdentifier then
        local ok, ident = pcall(FrameworkAdapter.GetIdentifier, target)
        if ok and ident then identifier = ident end
    end

    -- Phase 5/6 results feed phases 7/8/10
    local capturedHouses = nil
    runPhases(report, target, identifier, {
        { name = 'environment',     fn = Phases.environment },
        { name = 'catalog',         fn = Phases.catalog },
        { name = 'config',          fn = Phases.config },
        { name = 'adapterPresence', fn = Phases.adapterPresence },
        { name = 'identifier',      fn = function(r, t) local got = Phases.identifier(r, t); identifier = identifier or got end },
        { name = 'ownership',       fn = function(r, t) capturedHouses = Phases.ownership(r, t) end },
        { name = 'singleAdd',       fn = function(r, t) Phases.singleAdd(r, t, capturedHouses) end },
        { name = 'bulkAdd',         fn = function(r, t) Phases.bulkAdd(r, t, capturedHouses) end },
        { name = 'moneyRoundtrip',  fn = Phases.moneyRoundtrip },
        { name = 'checkout',        fn = function(r, t) Phases.checkout(r, t, capturedHouses) end },
        { name = 'catalogAudit',    fn = Phases.catalogAudit },
    })
end

-- ----------------------------------------------------------------
-- Command registration
-- ----------------------------------------------------------------
local function makeCmd(name, phases, needsTarget)
    RegisterCommand(name, function(src, args)
        CreateThread(function()
            local ok, crashErr = pcall(function()
                if not isAuthorized(src) then
                    if src > 0 then
                        print(('[YouTool/Test] %s (player %s)'):format('You are not authorized.', tostr(src)))
                    end
                    return
                end
                local target = resolveTarget(src, args)
                if needsTarget and not target then
                    if src > 0 then
                        print(('[YouTool/Test] %s (player %s)'):format('Invalid target serverId.', tostr(src)))
                    end
                    return
                end

                local report = newReport(src, target)
                local identifier
                if needsTarget and FrameworkAdapter and FrameworkAdapter.GetIdentifier then
                    local okI, ident = pcall(FrameworkAdapter.GetIdentifier, target)
                    if okI then identifier = ident end
                end

                local capturedHouses
                local list = {}
                for _, p in ipairs(phases) do
                    list[#list + 1] = {
                        name = p,
                        fn = function(r, t)
                            if p == 'identifier' then local got = Phases.identifier(r, t); identifier = identifier or got
                            elseif p == 'ownership' then capturedHouses = Phases.ownership(r, t)
                            elseif p == 'singleAdd' then Phases.singleAdd(r, t, capturedHouses)
                            elseif p == 'checkout' then Phases.checkout(r, t, capturedHouses)
                            elseif p == 'fullCatalogValidate' then Phases.fullCatalogValidate(r, t, capturedHouses)
                            elseif p == 'sampleCatalogValidate' then Phases.fullCatalogValidate(r, t, capturedHouses, sampleLimit or 200)
                            else Phases[p](r, t) end
                        end
                    }
                end
                runPhases(report, target, identifier, list)
            end)
            if not ok then
                print('[YouTool/Test] ^1' .. name .. ' crashed: ' .. tostr(crashErr) .. '^7')
            end
        end)
    end, false)
end

-- All commands run inside CreateThread so Wait() inside phases is safe.
RegisterCommand('youtool_testall', function(src, args)
    CreateThread(function()
        local ok, err = pcall(runFullBattery, src, args)
        if not ok then
            print('[YouTool/Test] ^1runFullBattery crashed: ' .. tostr(err) .. '^7')
        end
    end)
end, false)
makeCmd('youtool_diag',         { 'environment', 'catalog', 'config', 'adapterPresence' }, false)
makeCmd('youtool_owntest',      { 'identifier', 'ownership' }, true)
makeCmd('youtool_addsingle',    { 'identifier', 'ownership', 'singleAdd' }, true)
makeCmd('youtool_testcheckout', { 'identifier', 'ownership', 'moneyRoundtrip', 'checkout' }, true)
makeCmd('youtool_catalogcheck', { 'catalogAudit' }, false)
makeCmd('youtool_validate_full',   { 'environment', 'catalog', 'adapterPresence', 'identifier', 'ownership', 'fullCatalogValidate' }, true)
-- 200-item sample audit for slow adapters (rtx_housing's growing-JSON write
-- model can hang the watchdog on the full 2112). Enough to surface model-level
-- whitelist holes without torture-testing the persistence layer.
makeCmd('youtool_validate_sample', { 'environment', 'catalog', 'adapterPresence', 'identifier', 'ownership', 'sampleCatalogValidate' }, true)

-- ----------------------------------------------------------------
-- vms_housing integration battery (headless — no player needed).
-- /youtool_vms_test [citizenid]   (default citizenid: JZC48490)
-- Requires: vms_housing started, its SQL imported, and a property in
-- `houses` owned/rented by the citizenid. Asserts the full adapter
-- contract: probe, registration (+idempotency +price), single/bulk adds,
-- per-model trim, global limit trim-to-fit, non-owner rejection, and the
-- raw model_is_not_available reason.
-- NOTE: destructive for the test property (fills its furniture limit).
-- ----------------------------------------------------------------
local function runVmsBattery(src, args)
    local ident = (args and args[1] and args[1] ~= '' and args[1]) or 'JZC48490'
    local r = newReport(src, src)
    r:header('VMS-HOUSING INTEGRATION BATTERY (identifier=' .. ident .. ')')

    if GetResourceState('vms_housing') ~= 'started' then
        r:fail('vms_housing not started — battery requires it on this server')
        r:finalize(); return
    end
    local T = VMSHousingAdapter and VMSHousingAdapter._test
    if not T then
        r:fail('VMSHousingAdapter._test missing (adapter not loaded — check fxmanifest)')
        r:finalize(); return
    end
    if T.ready() then r:pass('contract probe: AddMultipleFurniture present')
    else
        r:fail('contract probe says exports missing — old vms build?')
        r:finalize(); return
    end

    -- [REG] registration --------------------------------------------------
    local reg1 = T.registerCatalog()
    if type(reg1) == 'table' then
        r:pass(('registration ran: +%d inserted, %d repriced, %d already present')
            :format(reg1.inserted, reg1.repriced, reg1.present))
        if (reg1.inserted + reg1.present) >= 2100 then
            r:pass('full catalog coverage (inserted + present >= 2100)')
        else
            r:fail(('coverage gap: inserted+present = %d'):format(reg1.inserted + reg1.present))
        end
    else
        r:fail('registerCatalog() returned no summary (SQL missing?)')
        r:finalize(); return
    end

    local oursCount = MySQL.scalar.await(
        [[SELECT COUNT(*) FROM houses_furniture_list WHERE metadata LIKE '%"source":"youtool"%']])
    if (tonumber(oursCount) or 0) > 1500 then
        r:pass(('DB holds %d youtool-registered models'):format(oursCount))
    else
        r:fail(('expected >1500 youtool rows, got %s'):format(tostr(oursCount)))
    end

    local reg2 = T.registerCatalog()
    if reg2 and reg2.inserted == 0 then r:pass('idempotent: second run inserted 0')
    else r:fail(('second run inserted %s (expected 0)'):format(tostr(reg2 and reg2.inserted))) end

    -- price spot-check on one of OUR rows (skip vames-owned overlap rows)
    local spot = MySQL.query.await(
        [[SELECT model, price FROM houses_furniture_list WHERE metadata LIKE '%"source":"youtool"%' LIMIT 1]])
    if spot and spot[1] then
        local model, dbPrice = spot[1].model, tonumber(spot[1].price)
        local base = nil
        local okCat, catalog = pcall(json.decode,
            LoadResourceFile(resourceName, 'data/catalog.json') or '')
        if okCat and catalog and catalog.items then
            for _, it in ipairs(catalog.items) do
                if it.model == model then base = it.price break end
            end
        end
        if base then
            local expected = T.computePrice(base)
            if dbPrice == expected then
                r:pass(('price spot-check: %s = %d (base %d)'):format(model, dbPrice, base))
            else
                r:fail(('price spot-check: %s db=%s expected=%d'):format(model, tostr(dbPrice), expected))
            end
        else
            r:warn('spot-check model not found in catalog.json: ' .. tostr(model))
        end
    else
        r:fail('no youtool-marked rows found for price spot-check')
    end

    -- [OWN] ownership ------------------------------------------------------
    local props = T.propsFor(ident)
    local houseId = nil
    for _, p in pairs(props) do
        if type(p) == 'table' and p.id then houseId = p.id break end
    end
    if houseId then r:pass('test property found: #' .. tostr(houseId))
    else
        r:fail('no property for ' .. ident .. ' — create one via the vms creator and GiveProperty it first')
        r:finalize(); return
    end
    if #T.propsFor('NOPE00000') == 0 then r:pass('unknown identifier owns nothing')
    else r:fail('unknown identifier unexpectedly owns properties') end

    local function dbRows()
        return tonumber(MySQL.scalar.await(
            'SELECT COUNT(*) FROM houses_furniture WHERE house_id = ?', { houseId })) or 0
    end

    -- [CLEAN] reset the test property so the battery is idempotent.
    -- Preferred: vms's own WipeProperty (cache-coherent). Fallback: SQL
    -- delete + bounce vms_housing so its in-memory caches reload.
    if dbRows() > 0 then
        pcall(function() exports.vms_housing:WipeProperty(houseId) end)
        Wait(1000)
        if dbRows() > 0 then
            MySQL.query.await('DELETE FROM houses_furniture WHERE house_id = ?', { houseId })
            StopResource('vms_housing')
            Wait(1500)
            StartResource('vms_housing')
            local waited = 0
            while GetResourceState('vms_housing') ~= 'started' and waited < 15000 do
                Wait(500); waited = waited + 500
            end
            Wait(2500) -- vms init
        end
        -- WipeProperty may clear ownership — restore it either way.
        pcall(function() exports.vms_housing:GiveProperty(ident, houseId) end)
        Wait(500)
        if dbRows() == 0 then r:pass('test property reset (0 furniture rows)')
        else r:warn(('property reset incomplete: %d rows remain'):format(dbRows())) end
    end
    local before = dbRows()

    -- [ADD] single + bulk --------------------------------------------------
    local ok1, n1, err1 = T.addForIdentifier(ident, houseId, { { model = 'prop_bar_caddy' } })
    if ok1 and n1 == 1 then r:pass('single add ok')
    else r:fail(('single add: ok=%s n=%s err=%s'):format(tostr(ok1), tostr(n1), tostr(err1))) end

    local ok3, n3, err3 = T.addForIdentifier(ident, houseId, {
        { model = 'prop_bar_caddy' }, { model = 'prop_bar_caddy' }, { model = 'prop_tv_03' } })
    if ok3 and n3 == 3 then r:pass('bulk add 3 ok')
    else r:fail(('bulk add: ok=%s n=%s err=%s'):format(tostr(ok3), tostr(n3), tostr(err3))) end

    local afterAdds = dbRows()
    if afterAdds - before == 4 then r:pass('houses_furniture rows +4')
    else r:fail(('rows delta %d (expected 4)'):format(afterAdds - before)) end

    -- [ADD] non-owner rejection ---------------------------------------------
    local okN, nN, errN = T.addForIdentifier('NOPE00000', houseId, { { model = 'prop_bar_caddy' } })
    if (not okN) and nN == 0 then r:pass('non-owner rejected: ' .. tostr(errN))
    else r:fail('non-owner was NOT rejected') end

    -- [RAW] unregistered model reason ---------------------------------------
    local okRaw, success, data = pcall(function()
        return exports.vms_housing:AddMultipleFurniture(tonumber(houseId) or houseId,
            { 'youtool_fake_model_xyz' }, { checkEnvironment = true, checkUpdatingStatus = true })
    end)
    if okRaw and success == false and type(data) == 'table' and data.reason == 'model_is_not_available' then
        r:pass('raw contract: model_is_not_available confirmed')
    else
        r:warn(('raw fake-model call: ok=%s success=%s data=%s'):format(
            tostr(okRaw), tostr(success),
            type(data) == 'table' and json.encode(data) or tostr(data)))
    end

    -- [LIM] per-model trim (p_v_43_safe_s has a default per-model limit) -----
    local okC, reached = pcall(function()
        return exports.vms_housing:CheckFurnitureModelLimit({}, 'p_v_43_safe_s', 999)
    end)
    if okC and reached == true then
        local okM, nM, errM = T.addForIdentifier(ident, houseId, {
            { model = 'p_v_43_safe_s' }, { model = 'p_v_43_safe_s' }, { model = 'p_v_43_safe_s' },
            { model = 'p_v_43_safe_s' }, { model = 'p_v_43_safe_s' } })
        if nM ~= nil and nM >= 0 and nM < 5 then
            r:pass(('per-model trim: 5 safes -> %d delivered (err=%s)'):format(nM, tostr(errM)))
        else
            r:fail(('per-model trim did not trim: n=%s err=%s'):format(tostr(nM), tostr(errM)))
        end
    else
        r:warn('no per-model limit on p_v_43_safe_s — SKIP per-model trim assert')
    end

    -- [LIM] global limit trim-to-fit (oversize order; no GetFurnitureLimit
    -- export — the adapter trims off the reached_furniture_limit response) ---
    local rowsBeforeOversize = dbRows()
    local big = {}
    for i = 1, 50 do big[i] = { model = 'prop_bar_caddy' } end
    local okB, nB, errB = T.addForIdentifier(ident, houseId, big)
    local rowsAfterOversize = dbRows()
    if nB and nB > 0 and nB < 50 then
        r:pass(('global trim-to-fit: 50 ordered -> %d delivered (note: %s)'):format(nB, tostr(errB)))
    else
        r:fail(('global trim: 50 ordered -> n=%s err=%s (expected 0<n<50)'):format(tostr(nB), tostr(errB)))
    end
    -- THE money invariant: reported delivered == rows that actually landed.
    -- (vms partially inserts on both success and failure paths — observed
    -- live 2026-07-30 — so the adapter settles delivered from the DB delta.)
    if rowsAfterOversize - rowsBeforeOversize == (nB or 0) then
        r:pass('DB rows grew exactly by delivered count')
    else
        r:fail(('DB rows grew %d but delivered=%s'):format(rowsAfterOversize - rowsBeforeOversize, tostr(nB)))
    end

    -- Beyond the limit, vms ACCEPTS stash items (placement-time enforcement
    -- is their design). Whatever happens, delivered must equal the DB delta
    -- so the player is charged exactly for what landed.
    local rowsBeforeExtra = dbRows()
    local okF, nF, errF = T.addForIdentifier(ident, houseId, {
        { model = 'prop_bar_caddy' }, { model = 'prop_bar_caddy' } })
    local extraDelta = dbRows() - rowsBeforeExtra
    if (nF or 0) == extraDelta then
        if nF == 0 and tostr(errF):lower():find('limit') then
            r:pass('over-limit order refused cleanly: ' .. tostr(errF))
        else
            r:pass(('over-limit order: delivered=%d == DB delta (vms stash accepts past limit; placement enforces)'):format(nF or 0))
        end
    else
        r:fail(('over-limit accounting broken: delivered=%s but DB delta=%d'):format(tostr(nF), extraDelta))
    end

    r:finalize()
end

RegisterCommand('youtool_vms_test', function(src, args)
    CreateThread(function()
        if src ~= 0 then return end   -- destructive (resets a property): console only
        local ok, err = pcall(runVmsBattery, src, args)
        if not ok then
            pcall(print, '^1[YouTool/Test] youtool_vms_test crashed: ' .. tostring(err) .. '^7')
        end
    end)
end, false)

print('[YouTool/Test] commands registered (acePerm=' .. ACE_PERM .. ', maxLogs=' .. MAX_LOGS .. ')')
