-- ============================================================================
-- qb-policejob adapter
-- ============================================================================
-- Verified against qb-policejob HEAD (server/main.lua, server/commands.lua,
-- server/interactions.lua, server/vehicle.lua, client/anpr.lua).
--
-- Limitations / honest notes:
--   * qb's in-memory `Plates` table (server/vehicle.lua:1) is a local Lua
--     upvalue with no read API. We can't see plates flagged via qb's /flagplate.
--     This adapter maintains its own MrpdPlates table that's authoritative for
--     OUR terminal — but won't be visible to qb's ANPR system. Documented gap.
--   * Cameras / Radars: qb stores these in its own Config which is also a
--     local. We use our Config.cameras / Config.radars (admin populates).
-- ============================================================================

if not IsDuplicityVersion() then return end

local QBCore = nil

local function detect()
    return GetResourceState('qb-policejob') == 'started'
        and GetResourceState('qb-core') == 'started'
end

local function init()
    if not QBCore then QBCore = exports['qb-core']:GetCoreObject() end
end

-- ----------------------------------------------------------------------------
-- Adapter-local state (fallback when qb-policejob doesn't expose its Plates)
-- ----------------------------------------------------------------------------

local MrpdPlates = {}  -- { [PLATE] = { reason = string, flaggedBy = cid, at = timestamp } }

-- ----------------------------------------------------------------------------
-- qb-policejob bridge — detects optional exports added by the server admin.
-- If qb-policejob has been patched with the 5 export lines (see README/banner),
-- we read/write its real tables instead of maintaining parallel state.
-- ----------------------------------------------------------------------------

QbBridge = QbBridge or { flagged = false, cameras = false, radars = false, detected = false }

local function detectQbBridge()
    if QbBridge.detected then return QbBridge end
    local function probe(name)
        local ok = pcall(function() return exports['qb-policejob'][name]() end)
        return ok
    end
    QbBridge.flagged  = probe('GetFlaggedPlates')
    QbBridge.cameras  = probe('GetCameras')
    QbBridge.radars   = probe('GetRadars')
    QbBridge.detected = true
    return QbBridge
end

-- ----------------------------------------------------------------------------
-- Helpers
-- ----------------------------------------------------------------------------

local function isLEO(player)
    return player and player.PlayerData and player.PlayerData.job
        and player.PlayerData.job.type == 'leo'
end

local function timeAgo(ts)
    if not ts then return '—' end
    local d = os.time() - ts
    if d < 60 then return d .. 's ago'
    elseif d < 3600 then return math.floor(d/60) .. 'm ago'
    elseif d < 86400 then return math.floor(d/3600) .. 'h ago'
    else return math.floor(d/86400) .. 'd ago' end
end

local function stationDist(coords)
    if not coords or not Config.stationCoords then return 9999 end
    local sc = Config.stationCoords
    local dx = coords.x - sc.x; local dy = coords.y - sc.y; local dz = coords.z - sc.z
    return math.sqrt(dx*dx + dy*dy + dz*dz)
end

local function safeCoords(src)
    local ok, coords = pcall(GetEntityCoords, GetPlayerPed(src))
    if ok then return coords end
    return nil
end

local function fmtArea(coords)
    if not coords then return '—' end
    -- GetStreetNameAtCoord is client-only; on server we return raw coords.
    -- The client can resolve to a street name on render if needed.
    return ('%.0f, %.0f, %.0f'):format(coords.x, coords.y, coords.z)
end

local function age(birthdate)
    if not birthdate or birthdate == '' or birthdate == '00-00-0000' then return nil end
    -- qb-core stores either DD-MM-YYYY (older) or YYYY-MM-DD (newer / qbx).
    -- Auto-detect by checking whether the first chunk looks like a year.
    local a, b, c = birthdate:match('(%d+)[-/](%d+)[-/](%d+)')
    if not c then return nil end
    a, b, c = tonumber(a), tonumber(b), tonumber(c)
    if not c then return nil end

    local d, m, y
    if a > 1900 then
        y, m, d = a, b, c   -- YYYY-MM-DD
    else
        d, m, y = a, b, c   -- DD-MM-YYYY
    end

    if not y or y < 1900 or y > 2200 then return nil end
    local now = os.date('*t')
    local result = now.year - y
    if now.month < m or (now.month == m and now.day < d) then
        result = result - 1
    end
    return result
end

-- ----------------------------------------------------------------------------
-- Capabilities
-- ----------------------------------------------------------------------------

local capabilities = {
    criminalRecords = true,
    mugshots        = false,
    fingerprints    = true,
    cameras         = true,
    -- anklet/impound/anpr/jail now gate the ENFORCEMENT NAV PAGES (explicit
    -- true = page shown). This adapter has no page-shaped data for them —
    -- its jail/impound/anklet methods only back citizen/vehicle detail fields.
    anklet          = false,
    flagPlates      = true,
    impound         = false,
    fines           = true,
    licenses        = true,
    dispatch        = true,
    anpr            = false,
    jail            = false,
}

-- ============================================================================
-- ADAPTER METHODS
-- ============================================================================

local Adapter = {
    id          = 'qb_policejob',
    label       = 'QBCore — qb-policejob',
    priority    = 10,
    detect      = detect,
    capabilities = capabilities,
}

-- ----------------------------------------------------------------------------
-- getOfficerInfo
-- ----------------------------------------------------------------------------

function Adapter.getOfficerInfo(src)
    init()
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return nil end
    local d = Player.PlayerData
    return {
        cid        = d.citizenid,
        firstName  = d.charinfo.firstname,
        lastName   = d.charinfo.lastname,
        callsign   = d.metadata.callsign or '—',
        grade      = d.job.grade.level,
        gradeLabel = d.job.grade.name or ('Grade ' .. d.job.grade.level),
        jobName    = d.job.name,
        onDuty     = d.job.onduty == true,
    }
end

-- ----------------------------------------------------------------------------
-- getOnDutyOfficers
-- ----------------------------------------------------------------------------

function Adapter.getOnDutyOfficers()
    init()
    local result = {}
    for _, p in pairs(QBCore.Functions.GetQBPlayers()) do
        if isLEO(p) and p.PlayerData.job.onduty then
            local coords = safeCoords(p.PlayerData.source)
            table.insert(result, {
                source     = p.PlayerData.source,
                cid        = p.PlayerData.citizenid,
                firstName  = p.PlayerData.charinfo.firstname,
                lastName   = p.PlayerData.charinfo.lastname,
                callsign   = p.PlayerData.metadata.callsign,
                grade      = p.PlayerData.job.grade.level,
                gradeLabel = p.PlayerData.job.grade.name,
                atStation  = coords and stationDist(coords) < (Config.stationRadius or 80.0),
                onDuty     = true,
            })
        end
    end
    return result
end

-- ----------------------------------------------------------------------------
-- getRoster (online only for Phase 1 — offline scan from `players` table TODO)
-- ----------------------------------------------------------------------------

function Adapter.getRoster()
    init()
    local result = {}
    for _, p in pairs(QBCore.Functions.GetQBPlayers()) do
        if isLEO(p) then
            table.insert(result, {
                source     = p.PlayerData.source,
                cid        = p.PlayerData.citizenid,
                firstName  = p.PlayerData.charinfo.firstname,
                lastName   = p.PlayerData.charinfo.lastname,
                callsign   = p.PlayerData.metadata.callsign or '—',
                grade      = p.PlayerData.job.grade.level,
                gradeLabel = p.PlayerData.job.grade.name,
                onDuty     = p.PlayerData.job.onduty == true,
                online     = true,
                lastSeen   = 'Now · in-game',
            })
        end
    end
    return result
end

-- ----------------------------------------------------------------------------
-- getCitizenByCid
-- ----------------------------------------------------------------------------

function Adapter.getCitizenByCid(cid)
    init()
    if not cid or cid == '' then return nil end
    cid = tostring(cid):upper()   -- qb-core CIDs are stored uppercase

    local Player = QBCore.Functions.GetPlayerByCitizenId(cid)
    local online = Player ~= nil
    local d

    if online then
        d = Player.PlayerData
    else
        -- Offline: query the `players` table
        local row = DB.single('SELECT * FROM players WHERE citizenid = ?', { cid })
        if not row then return nil end
        d = {
            citizenid = row.citizenid,
            charinfo  = json.decode(row.charinfo or '{}'),
            job       = json.decode(row.job or '{}'),
            metadata  = json.decode(row.metadata or '{}'),
            money     = json.decode(row.money or '{}'),
            position  = json.decode(row.position or '{}'),
        }
    end

    -- Vehicles owned by this citizen
    local vehicles = DB.query(
        'SELECT plate, vehicle, hash, garage, state, body, engine, fuel, depotprice FROM player_vehicles WHERE citizenid = ?',
        { cid }
    ) or {}

    -- Coords / area
    local coords
    if online then
        coords = safeCoords(Player.PlayerData.source)
    else
        coords = d.position and vec3(d.position.x or 0, d.position.y or 0, d.position.z or 0) or nil
    end

    return {
        cid           = d.citizenid,
        firstName     = d.charinfo.firstname,
        lastName      = d.charinfo.lastname,
        dob           = d.charinfo.birthdate,
        age           = age(d.charinfo.birthdate),
        gender        = d.charinfo.gender == 0 and 'Male' or (d.charinfo.gender == 1 and 'Female' or '—'),
        nationality   = d.charinfo.nationality or '—',
        phone         = d.charinfo.phone or '—',
        online        = online,
        jobName       = d.job.name,
        jobLabel      = d.job.label,
        jobGrade      = d.job.grade and d.job.grade.level or 0,
        jobIsLEO      = d.job.type == 'leo',
        jobOnDuty     = d.job.onduty == true,
        ishandcuffed  = d.metadata.ishandcuffed == true,
        isdead        = d.metadata.isdead == true,
        jailMinutes   = tonumber(d.metadata.injail) or 0,
        tracker       = d.metadata.tracker == true,
        hasFingerprint= d.metadata.fingerprint ~= nil and d.metadata.fingerprint ~= '',
        hasRecord     = d.metadata.criminalrecord and d.metadata.criminalrecord.hasRecord == true,
        recordDate    = (function()
            local r = d.metadata.criminalrecord
            if not r or not r.date then return nil end
            if type(r.date) == 'table' then
                return ('%04d-%02d-%02d'):format(r.date.year or 0, r.date.month or 0, r.date.day or 0)
            end
            return tostring(r.date)
        end)(),
        licenses      = d.metadata.licences or { driver = false, weapon = false, business = false },
        lastArea      = fmtArea(coords),
        vehicles      = vehicles,
    }
end

-- ----------------------------------------------------------------------------
-- searchCitizens (online iter + offline SQL LIKE)
-- ----------------------------------------------------------------------------

function Adapter.searchCitizens(query)
    init()
    if not query or #query < 2 then return {} end
    local q = query:lower()
    local seen = {}
    local results = {}

    -- Online first (fast, low cost)
    for _, p in pairs(QBCore.Functions.GetQBPlayers()) do
        local d = p and p.PlayerData
        if d then
            local hay = ((d.charinfo.firstname or '') .. ' ' .. (d.charinfo.lastname or '') .. ' '
                       .. (d.citizenid or '') .. ' ' .. (d.charinfo.phone or '')):lower()
            if hay:find(q, 1, true) then
                seen[d.citizenid] = true
                table.insert(results, {
                    cid       = d.citizenid,
                    firstName = d.charinfo.firstname,
                    lastName  = d.charinfo.lastname,
                    phone     = d.charinfo.phone,
                    online    = true,
                })
            end
        end
    end

    -- Offline via SQL JSON_EXTRACT (mariadb/mysql 5.7+)
    local likeQ = '%' .. query .. '%'
    local rows = DB.query([[
        SELECT citizenid, charinfo FROM players
        WHERE citizenid LIKE ?
           OR JSON_UNQUOTE(JSON_EXTRACT(charinfo,'$.firstname')) LIKE ?
           OR JSON_UNQUOTE(JSON_EXTRACT(charinfo,'$.lastname'))  LIKE ?
           OR JSON_UNQUOTE(JSON_EXTRACT(charinfo,'$.phone'))     LIKE ?
        LIMIT 30
    ]], { likeQ, likeQ, likeQ, likeQ }) or {}

    for _, row in ipairs(rows) do
        if not seen[row.citizenid] then
            local ci = json.decode(row.charinfo or '{}')
            table.insert(results, {
                cid       = row.citizenid,
                firstName = ci.firstname,
                lastName  = ci.lastname,
                phone     = ci.phone,
                online    = false,
            })
        end
    end

    return results
end

-- ----------------------------------------------------------------------------
-- lookupPlate
-- ----------------------------------------------------------------------------

function Adapter.lookupPlate(plate)
    init()
    if not plate or plate == '' then return nil end
    plate = plate:upper()

    local row = DB.single(
        'SELECT * FROM player_vehicles WHERE plate = ?',
        { plate }
    )
    if not row then return nil end

    -- Lookup owner (citizenid → charinfo)
    local ownerName, ownerCid = '—', row.citizenid
    if row.citizenid then
        local p = QBCore.Functions.GetPlayerByCitizenId(row.citizenid)
        if p then
            ownerName = (p.PlayerData.charinfo.firstname or '') .. ' ' .. (p.PlayerData.charinfo.lastname or '')
        else
            local oRow = DB.single('SELECT charinfo FROM players WHERE citizenid = ?', { row.citizenid })
            if oRow then
                local ci = json.decode(oRow.charinfo or '{}')
                ownerName = (ci.firstname or '') .. ' ' .. (ci.lastname or '')
            end
        end
    end

    -- Resolve flag status: bridge → qb's Plates table; else our MrpdPlates
    detectQbBridge()
    local isFlagged, flagReason = false, nil
    if QbBridge.flagged then
        local qbPlates = exports['qb-policejob']:GetFlaggedPlates() or {}
        local entry = qbPlates[plate]
        if entry and entry.isflagged then
            isFlagged  = true
            flagReason = entry.reason
        end
    else
        local entry = MrpdPlates[plate]
        if entry then
            isFlagged  = true
            flagReason = entry.reason
        end
    end

    return {
        plate       = plate,
        model       = row.vehicle,
        modelName   = row.vehicle,
        hash        = row.hash,
        ownerCid    = ownerCid,
        ownerName   = ownerName,
        state       = row.state,
        garage      = row.garage,
        body        = math.floor((row.body or 0) / 10),
        engine      = math.floor((row.engine or 0) / 10),
        fuel        = row.fuel or 0,
        depotPrice  = row.depotprice,
        isFlagged   = isFlagged,
        flagReason  = flagReason,
    }
end

-- ----------------------------------------------------------------------------
-- getFlaggedPlates (from our local MrpdPlates table)
-- ----------------------------------------------------------------------------

-- Shared owner-lookup helper used by both code paths
local function resolveOwner(plate)
    local row = DB.single('SELECT vehicle, citizenid FROM player_vehicles WHERE plate = ?', { plate })
    if not row then return nil, '?' end
    if not row.citizenid then return row.vehicle, '' end
    local p = QBCore.Functions.GetPlayerByCitizenId(row.citizenid)
    if p then
        return row.vehicle,
            (p.PlayerData.charinfo.firstname or '') .. ' ' .. (p.PlayerData.charinfo.lastname or '')
    end
    local oRow = DB.single('SELECT charinfo FROM players WHERE citizenid = ?', { row.citizenid })
    if oRow then
        local ci = json.decode(oRow.charinfo or '{}')
        return row.vehicle, (ci.firstname or '') .. ' ' .. (ci.lastname or '')
    end
    return row.vehicle, ''
end

function Adapter.getFlaggedPlates()
    init()
    detectQbBridge()
    local list = {}

    if QbBridge.flagged then
        local qbPlates = exports['qb-policejob']:GetFlaggedPlates() or {}
        for plate, info in pairs(qbPlates) do
            if info and info.isflagged then
                local model, owner = resolveOwner(plate)
                table.insert(list, {
                    plate     = plate,
                    model     = model or '?',
                    ownerName = owner or '',
                    reason    = info.reason or '',
                    at        = nil,           -- qb's table doesn't store timestamp
                })
            end
        end
    else
        for plate, info in pairs(MrpdPlates) do
            local model, owner = resolveOwner(plate)
            table.insert(list, {
                plate     = plate,
                model     = model or '?',
                ownerName = owner or '',
                reason    = info.reason,
                at        = info.at,
            })
        end
    end
    return list
end

-- Helper exported to write-action handlers (Phase 3)
function Adapter._setFlag(plate, reason, byOfficerCid)
    if not plate or plate == '' then return false end
    MrpdPlates[plate:upper()] = { reason = reason or 'no reason given', flaggedBy = byOfficerCid, at = os.time() }
    return true
end
function Adapter._clearFlag(plate)
    if not plate then return false end
    MrpdPlates[plate:upper()] = nil
    return true
end

-- ----------------------------------------------------------------------------
-- getImpoundedVehicles
-- ----------------------------------------------------------------------------

function Adapter.getImpoundedVehicles()
    init()
    local rows = DB.query(
        'SELECT plate, vehicle, hash, citizenid, body, engine, fuel, depotprice, garage FROM player_vehicles WHERE state = 2 LIMIT 50'
    ) or {}

    local list = {}
    for _, row in ipairs(rows) do
        local ownerName = '—'
        if row.citizenid then
            local oRow = DB.single(
                'SELECT JSON_UNQUOTE(JSON_EXTRACT(charinfo,\'$.firstname\')) AS fn, JSON_UNQUOTE(JSON_EXTRACT(charinfo,\'$.lastname\')) AS ln FROM players WHERE citizenid = ?',
                { row.citizenid }
            )
            if oRow then ownerName = (oRow.fn or '') .. ' ' .. (oRow.ln or '') end
        end
        table.insert(list, {
            plate       = row.plate,
            model       = row.vehicle,
            modelName   = row.vehicle,
            ownerName   = ownerName,
            body        = math.floor((row.body or 0) / 10),
            engine      = math.floor((row.engine or 0) / 10),
            fuel        = row.fuel or 0,
            depotPrice  = row.depotprice,
            garage      = row.garage,
        })
    end
    return list
end

-- ----------------------------------------------------------------------------
-- getJailed — online players whose metadata.injail > 0
-- ----------------------------------------------------------------------------

function Adapter.getJailed()
    init()
    local list = {}
    for _, p in pairs(QBCore.Functions.GetQBPlayers()) do
        local d = p and p.PlayerData
        if d and tonumber(d.metadata.injail) and tonumber(d.metadata.injail) > 0 then
            table.insert(list, {
                cid         = d.citizenid,
                firstName   = d.charinfo.firstname,
                lastName    = d.charinfo.lastname,
                minutesLeft = tonumber(d.metadata.injail),
            })
        end
    end
    return list
end

-- ----------------------------------------------------------------------------
-- getVehicleStats — DMV totals + police fleet count (fallback: model whitelist)
-- ----------------------------------------------------------------------------

function Adapter.getVehicleStats()
    local registered = DB.scalar('SELECT COUNT(*) FROM player_vehicles') or 0
    local policeFleet = DB.scalar(
        'SELECT COUNT(*) FROM player_vehicles WHERE JSON_UNQUOTE(JSON_EXTRACT(mods, \'$.job\')) = \'police\''
    ) or 0
    if policeFleet == 0 then
        policeFleet = DB.scalar(
            'SELECT COUNT(*) FROM player_vehicles WHERE vehicle IN (\'police\', \'police2\', \'police3\', \'police4\', \'policeb\', \'policet\', \'sheriff\', \'sheriff2\', \'polmav\', \'riot\', \'fbi\', \'fbi2\')'
        ) or 0
    end
    return { registered = registered, policeFleet = policeFleet }
end

-- ----------------------------------------------------------------------------
-- getFleetData — reads qb-policejob's Config.AuthorizedVehicles +
-- Config.Locations.vehicle (via the export bridge). Returns a flat fleet list
-- filtered by the officer's grade plus the spawn-point coords for UI display.
-- ----------------------------------------------------------------------------

function Adapter.getFleetData(src)
    init()
    local hasAV = pcall(function() return exports['qb-policejob']:GetAuthorizedVehicles() end)
    if not hasAV then
        return { ok = false, reason = 'qb-policejob fleet exports missing — see INTEGRATION.md' }
    end

    local authorized = exports['qb-policejob']:GetAuthorizedVehicles() or {}
    local spawns     = exports['qb-policejob']:GetVehicleSpawnPoints() or {}
    local grade      = Permissions.getGrade(src) or 0

    local fleet = {}
    for g, vehicles in pairs(authorized) do
        if tonumber(g) <= grade then
            for model, label in pairs(vehicles) do
                table.insert(fleet, { model = model, label = label, gradeReq = tonumber(g) })
            end
        end
    end
    table.sort(fleet, function(a, b)
        if a.gradeReq == b.gradeReq then return a.label < b.label end
        return a.gradeReq < b.gradeReq
    end)

    local points = {}
    for i, c in ipairs(spawns) do
        table.insert(points, {
            index   = i,
            x = c.x, y = c.y, z = c.z,
            heading = c.w or 0.0,
        })
    end

    return { ok = true, fleet = fleet, spawns = points, officerGrade = grade }
end

-- ============================================================================
-- WRITE METHODS — Phase 3
-- ============================================================================
-- Contract: every method returns ok:boolean, msg:string?
-- The server callback layer (views.lua) is responsible for permission gating,
-- audit logging, and live event propagation. These methods just touch data.

local function trim(s)
    return (s and tostring(s):match('^%s*(.-)%s*$')) or ''
end

local VALID_LICENSES = { driver = true, weapon = true, business = true }

-- ----------------------------------------------------------------------------
-- flagPlate / unflagPlate — toggles the in-memory MrpdPlates table
-- ----------------------------------------------------------------------------

function Adapter.flagPlate(officerSrc, plate, reason)
    init()
    detectQbBridge()
    plate  = trim(plate):upper()
    reason = trim(reason)
    if plate == ''               then return false, 'plate required' end
    if #plate > 8                then return false, 'plate too long (max 8 chars)' end
    if reason == ''              then reason = 'no reason given' end
    if #reason > 120             then return false, 'reason too long (max 120 chars)' end

    -- Sanity: don't flag plates that don't exist in DMV
    if DB and DB.isHealthy() then
        local row = DB.single('SELECT plate FROM player_vehicles WHERE plate = ?', { plate })
        if not row then return false, 'plate not in DMV records' end
    end

    if QbBridge.flagged then
        -- Authoritative source = qb-policejob's Plates table
        local ok = pcall(function() exports['qb-policejob']:AddFlaggedPlate(plate, reason) end)
        if not ok then return false, 'qb-policejob AddFlaggedPlate export failed' end
    else
        -- Fallback: parallel state (qb's /flagplate command won't see this)
        local Player = QBCore.Functions.GetPlayer(officerSrc)
        local officerCid = Player and Player.PlayerData.citizenid or nil
        MrpdPlates[plate] = { reason = reason, flaggedBy = officerCid, at = os.time() }
    end
    return true
end

function Adapter.unflagPlate(officerSrc, plate)
    init()
    detectQbBridge()
    plate = trim(plate):upper()
    if plate == '' then return false, 'plate required' end

    if QbBridge.flagged then
        local qbPlates = exports['qb-policejob']:GetFlaggedPlates() or {}
        if not (qbPlates[plate] and qbPlates[plate].isflagged) then
            return false, 'plate is not currently flagged'
        end
        pcall(function() exports['qb-policejob']:RemoveFlaggedPlate(plate) end)
    else
        if not MrpdPlates[plate] then return false, 'plate is not currently flagged' end
        MrpdPlates[plate] = nil
    end
    return true
end

-- ----------------------------------------------------------------------------
-- broadcastAlert — fires qb's police:server:policeAlert (existing pipeline)
-- so any existing dispatch / map blip system also picks it up.
-- ----------------------------------------------------------------------------

function Adapter.broadcastAlert(officerSrc, message)
    init()
    message = trim(message)
    if message == ''   then return false, 'message required' end
    if #message > 200  then return false, 'message too long (max 200 chars)' end

    -- Fire qb's own server event from the officer's source so qb's handlers
    -- pick up the correct coords/sender. This makes the broadcast appear in
    -- ANY UI listening to police:server:policeAlert (qb's dispatch, ours, etc.)
    TriggerEvent('police:server:policeAlert', message, officerSrc)
    return true
end

-- ----------------------------------------------------------------------------
-- issueFine — deducts from target's BANK account via qb-core
-- ----------------------------------------------------------------------------

function Adapter.issueFine(officerSrc, targetCid, amount, reason)
    init()
    targetCid = trim(targetCid):upper()   -- qb-core CIDs are stored uppercase
    reason    = trim(reason)
    amount    = tonumber(amount)

    if targetCid == ''        then return false, 'target CID required' end
    if not amount             then return false, 'amount must be a number' end
    if amount <= 0            then return false, 'amount must be > 0' end
    if amount > 1000000       then return false, 'amount too high (max $1,000,000)' end
    if reason == ''           then reason = 'unspecified violation' end
    if #reason > 120          then return false, 'reason too long (max 120 chars)' end

    local target = QBCore.Functions.GetPlayerByCitizenId(targetCid)
    if not target then
        return false, 'target not online (offline fines need a banking adapter)'
    end

    local officer = QBCore.Functions.GetPlayer(officerSrc)
    if not officer then return false, 'officer lookup failed' end

    -- Mirror qb's /fine fallback chain: bank → cash → phone invoice
    local method
    if target.Functions.RemoveMoney('bank', amount, 'MRPD fine: ' .. reason) then
        method = 'bank'
    elseif target.Functions.RemoveMoney('cash', amount, 'MRPD fine: ' .. reason) then
        method = 'cash'
    end

    if method then
        pcall(function()
            TriggerClientEvent('QBCore:Notify', target.PlayerData.source,
                ('You were fined $%d (%s) · %s'):format(amount, method, reason), 'error', 10000)
        end)
        -- Deposit to police society account (qb-banking optional)
        pcall(function()
            exports['qb-banking']:AddMoney(officer.PlayerData.job.name, amount, 'Fine')
        end)
        return true, method
    end

    -- Both bank and cash failed → create a phone invoice
    if not DB or not DB.isHealthy() then
        return false, 'target lacks funds; DB unavailable for invoice fallback'
    end

    local ok, err = pcall(function()
        DB.query(
            'INSERT INTO phone_invoices (citizenid, amount, society, sender, sendercitizenid) VALUES (?, ?, ?, ?, ?)',
            {
                target.PlayerData.citizenid,
                amount,
                officer.PlayerData.job.name,
                officer.PlayerData.charinfo.firstname,
                officer.PlayerData.citizenid,
            }
        )
    end)
    if not ok then return false, 'invoice creation failed: ' .. tostring(err) end

    pcall(function()
        TriggerClientEvent('qb-phone:RefreshPhone', target.PlayerData.source)
        TriggerClientEvent('QBCore:Notify', target.PlayerData.source,
            ('Fine invoice received: $%d · %s'):format(amount, reason), 'primary', 10000)
    end)

    return true, 'invoice'
end

-- ----------------------------------------------------------------------------
-- grantLicense / revokeLicense — mutates target's metadata.licences table.
-- Online targets only (offline edits would need DB write into players.metadata).
-- ----------------------------------------------------------------------------

local function setLicense(officerSrc, targetCid, licenseId, value)
    init()
    targetCid = trim(targetCid):upper()   -- qb-core CIDs are stored uppercase
    licenseId = trim(licenseId):lower()
    if targetCid == ''                    then return false, 'target CID required' end
    if licenseId == ''                    then return false, 'license type required' end
    if not VALID_LICENSES[licenseId]      then return false, 'unknown license: ' .. licenseId end

    local target = QBCore.Functions.GetPlayerByCitizenId(targetCid)
    if not target then return false, 'target not online (offline license edits unsupported)' end

    local licences = target.PlayerData.metadata.licences
        or { driver = false, weapon = false, business = false }

    if licences[licenseId] == value then
        return false, value and 'license already granted' or 'license not currently granted'
    end

    licences[licenseId] = value
    target.Functions.SetMetaData('licences', licences)

    pcall(function()
        TriggerClientEvent('QBCore:Notify', target.PlayerData.source,
            (value and 'License granted: ' or 'License revoked: ') .. licenseId,
            value and 'success' or 'error')
    end)

    return true
end

function Adapter.grantLicense(officerSrc, targetCid, licenseId)
    return setLicense(officerSrc, targetCid, licenseId, true)
end

function Adapter.revokeLicense(officerSrc, targetCid, licenseId)
    return setLicense(officerSrc, targetCid, licenseId, false)
end

-- ----------------------------------------------------------------------------
-- requestAnkletLoc — for now: returns area name if the target has tracker on.
-- Phase 4 will push a map blip to all on-duty cops.
-- ----------------------------------------------------------------------------

-- ----------------------------------------------------------------------------
-- unjailPlayer — remote release (no qb UI for this; chief-tier action).
-- Online: clears metadata.injail + fires prison:client:UnjailPerson event so
-- qb-prison teleports them out cleanly.
-- Offline: direct DB metadata update.
-- ----------------------------------------------------------------------------

function Adapter.unjailPlayer(officerSrc, targetCid)
    init()
    targetCid = trim(targetCid):upper()
    if targetCid == '' then return false, 'target CID required' end

    local target = QBCore.Functions.GetPlayerByCitizenId(targetCid)
    if target then
        local minutes = tonumber(target.PlayerData.metadata.injail) or 0
        if minutes <= 0 then return false, 'target is not currently jailed' end

        target.Functions.SetMetaData('injail', 0)
        pcall(function()
            TriggerClientEvent('prison:client:UnjailPerson', target.PlayerData.source)
        end)
        pcall(function()
            TriggerClientEvent('QBCore:Notify', target.PlayerData.source,
                'You have been released from jail', 'success', 10000)
        end)
        return true, 'online'
    end

    -- Offline: direct DB write
    if not DB or not DB.isHealthy() then
        return false, 'target offline and DB unavailable'
    end
    local row = DB.single('SELECT metadata FROM players WHERE citizenid = ?', { targetCid })
    if not row then return false, 'CID not found in players table' end

    local ok, md = pcall(json.decode, row.metadata or '{}')
    if not ok or type(md) ~= 'table' then md = {} end
    if (tonumber(md.injail) or 0) <= 0 then return false, 'target is not currently jailed' end
    md.injail = 0
    DB.query('UPDATE players SET metadata = ? WHERE citizenid = ?',
        { json.encode(md), targetCid })
    return true, 'offline'
end

function Adapter.requestAnkletLoc(officerSrc, targetCid)
    init()
    targetCid = trim(targetCid):upper()
    if targetCid == '' then return false, 'target CID required' end
    local target = QBCore.Functions.GetPlayerByCitizenId(targetCid)
    if not target                                 then return false, 'target not online' end
    if not target.PlayerData.metadata.tracker     then return false, 'target has no anklet active' end

    local coords = safeCoords(target.PlayerData.source)
    if not coords then return false, 'failed to read target coords' end

    return true, fmtArea(coords)
end

RegisterPoliceAdapter(Adapter)

-- Probe qb-policejob exports once at resource start (deferred so qb-policejob
-- has time to register its exports). Cached for all subsequent calls.
CreateThread(function() Wait(50); detectQbBridge() end)
