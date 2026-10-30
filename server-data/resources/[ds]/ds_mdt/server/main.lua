local penalById = {}
for _, p in ipairs(Config.PenalCode) do penalById[p.id] = p end

local ZELLE_OFFEN = 'Zelle ausstehend' -- haft_status: Zellenstrafe verhängt, noch nicht eingesperrt

local function log(category, message, opts)
    if GetResourceState('ds_logs') == 'started' then
        exports.ds_logs:Log(category, message, opts)
    else
        print(('[%s] %s'):format(category, message))
    end
end

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_mdt_notizen` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `citizenid` varchar(50) NOT NULL,
            `text` varchar(1000) NOT NULL,
            `autor` varchar(100) NOT NULL,
            `datum` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`), KEY `citizenid` (`citizenid`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_mdt_strafregister` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `citizenid` varchar(50) NOT NULL,
            `name` varchar(100) NOT NULL,
            `delikte` text NOT NULL,
            `bussgeld` int(11) NOT NULL DEFAULT 0,
            `haft` int(11) NOT NULL DEFAULT 0,
            `haft_status` varchar(20) NOT NULL DEFAULT 'keine',
            `notiz` varchar(1000) DEFAULT NULL,
            `beamter` varchar(100) NOT NULL,
            `bericht_id` int(11) DEFAULT NULL,
            `datum` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`), KEY `citizenid` (`citizenid`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_mdt_berichte` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `titel` varchar(150) NOT NULL,
            `inhalt` text NOT NULL,
            `beteiligte` text NOT NULL,
            `autor` varchar(100) NOT NULL,
            `datum` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_mdt_fahndungen` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `typ` varchar(10) NOT NULL,
            `ziel` varchar(50) NOT NULL,
            `ziel_label` varchar(150) NOT NULL,
            `grund` varchar(500) NOT NULL,
            `aktiv` tinyint(1) NOT NULL DEFAULT 1,
            `autor` varchar(100) NOT NULL,
            `erledigt_von` varchar(100) DEFAULT NULL,
            `datum` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`), KEY `ziel_aktiv` (`ziel`, `aktiv`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_mdt_kontrollen` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `plate` varchar(10) NOT NULL,
            `fahrzeug` varchar(100) DEFAULT NULL,
            `halter` varchar(50) DEFAULT NULL,
            `ort` varchar(150) DEFAULT NULL,
            `beamter` varchar(100) NOT NULL,
            `ergebnis` varchar(40) DEFAULT NULL,
            `notiz` varchar(500) DEFAULT NULL,
            `beginn` timestamp NOT NULL DEFAULT current_timestamp(),
            `ende` timestamp NULL DEFAULT NULL,
            PRIMARY KEY (`id`), KEY `plate` (`plate`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
end)

---------------------------------------------------------------------------
-- Hilfsfunktionen
---------------------------------------------------------------------------

local function getPlayer(src) return exports.qbx_core:GetPlayer(src) end

local function isCop(src)
    return GetResourceState('ds_police') == 'started' and exports.ds_police:IsCop(src)
end

local function officerName(src)
    local pd = getPlayer(src).PlayerData
    local callsign = pd.metadata.callsign ~= 'NO CALLSIGN' and pd.metadata.callsign or nil
    return ('%s%s %s'):format(callsign and (callsign .. ' ') or '', pd.charinfo.firstname, pd.charinfo.lastname)
end

local function grade(src)
    local job = getPlayer(src).PlayerData.job
    return job.grade and job.grade.level or 0
end

local function text(value, min, max)
    if type(value) ~= 'string' then return nil end
    value = value:gsub('^%s+', ''):gsub('%s+$', '')
    if #value < min or #value > max then return nil end
    return value
end

local function nameFromCharinfo(charinfo)
    local c = type(charinfo) == 'string' and json.decode(charinfo) or charinfo or {}
    return c.firstname and ('%s %s'):format(c.firstname, c.lastname) or 'Unbekannt'
end

-- Übungspersonen (ds_uebung): Bürger-ID beginnt mit „UEB“, die Daten kommen nicht aus der Datenbank
local function uebung(cid)
    if type(cid) ~= 'string' or cid:sub(1, 3) ~= 'UEB' or GetResourceState('ds_uebung') ~= 'started' then return nil end
    return exports.ds_uebung:Person(cid)
end

local function charinfoRow(cid)
    local u = uebung(cid)
    if u then return { charinfo = json.encode(u.charinfo) } end
    return MySQL.single.await('SELECT charinfo FROM players WHERE citizenid = ?', { cid })
end

local function normPlate(plate)
    return qbx.string.trim(tostring(plate or '')):upper()
end

---Registriert einen Callback, der nur für Polizei im Dienst funktioniert
local function copCallback(name, fn)
    lib.callback.register('ds_mdt:server:' .. name, function(src, ...)
        if not isCop(src) then return nil end
        return fn(src, ...)
    end)
end

---------------------------------------------------------------------------
-- Fahndungen (auch für ds_police)
---------------------------------------------------------------------------

---@param typ 'person'|'fahrzeug'
---@param ziel string Bürger-ID oder Kennzeichen
local function getActiveWarrant(typ, ziel)
    if typ == 'fahrzeug' then ziel = normPlate(ziel) end
    return MySQL.single.await('SELECT id, grund, autor, DATE_FORMAT(datum, "%d.%m.%Y %H:%i") AS datum FROM ds_mdt_fahndungen WHERE typ = ? AND ziel = ? AND aktiv = 1 ORDER BY id DESC LIMIT 1',
        { typ, ziel })
end

exports('GetActiveWarrant', getActiveWarrant)

---Strafregister-Eintrag anlegen (auch für ds_police "Haft vor Ort")
---@param data { citizenid: string, charges: table[], fine: integer, jail: integer, officerSrc?: number, officer?: string, note?: string, reportId?: integer, jailStatus?: string }
local function addRecord(data)
    local name = 'Unbekannt'
    local row = charinfoRow(data.citizenid)
    if row then name = nameFromCharinfo(row.charinfo) end
    return MySQL.insert.await([[
        INSERT INTO ds_mdt_strafregister (citizenid, name, delikte, bussgeld, haft, haft_status, notiz, beamter, bericht_id)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
    ]], {
        data.citizenid, name, json.encode(data.charges or {}), data.fine or 0, data.jail or 0,
        data.jailStatus or ((data.jail or 0) > 0 and 'verbüßt' or 'keine'), data.note,
        data.officer or (data.officerSrc and officerName(data.officerSrc)) or 'System', data.reportId,
    })
end

exports('AddRecord', addRecord)

---------------------------------------------------------------------------
-- Dashboard / Leitstelle
---------------------------------------------------------------------------

copCallback('getDashboard', function(src)
    local pd = getPlayer(src).PlayerData
    local warrants = MySQL.query.await('SELECT id, typ, ziel, ziel_label, grund, DATE_FORMAT(datum, "%d.%m. %H:%i") AS datum FROM ds_mdt_fahndungen WHERE aktiv = 1 ORDER BY id DESC LIMIT 15')
    return {
        title = Config.Title,
        me = {
            source = src,
            name = officerName(src),
            callsign = pd.metadata.callsign ~= 'NO CALLSIGN' and pd.metadata.callsign or '',
            job = pd.job.label,
            grade = pd.job.grade and pd.job.grade.name or '',
        },
        officers = exports.ds_police:GetOfficers(),
        dispatches = exports.ds_police:GetDispatches(),
        warrants = warrants,
        statuses = GetResourceState('ds_police') == 'started' and (exports.ds_police:GetStatuses() or {}) or {},
        penalCode = Config.PenalCode,
        maxJail = exports.ds_police:GetMaxJail(),
        zelleMax = Config.ZelleMax,
        klassen = StrafkatalogKlassen,
    }
end)

-- Zum Dienst melden / abmelden über das MDT (auch außer Dienst erreichbar, nur Polizei-Jobs)
lib.callback.register('ds_mdt:server:dienst', function(src, an)
    local p = getPlayer(src)
    if not p or p.PlayerData.job.type ~= 'leo' or GetResourceState('ds_police') ~= 'started' then return false end
    return exports.ds_police:SetDienst(src, an == true)
end)

copCallback('setStatus', function(src, status)
    return exports.ds_police:SetStatus(src, status)
end)

copCallback('setCallsign', function(src, callsign)
    callsign = text(callsign, 1, 10)
    if not callsign then return false end
    exports.qbx_core:SetMetadata(src, 'callsign', callsign:upper())
    return true
end)

copCallback('assignDispatch', function(src, id)
    local d = exports.ds_police:AssignDispatch(src, id)
    if d then exports.ds_police:SetStatus(src, 3) end
    return d ~= nil
end)

---------------------------------------------------------------------------
-- Personen
---------------------------------------------------------------------------

copCallback('searchPersons', function(_, query)
    query = text(query, 2, 50)
    if not query then return {} end
    local like = ('%%%s%%'):format(query:gsub('[%%_]', ''))
    local rows = MySQL.query.await([[
        SELECT citizenid, charinfo FROM players
        WHERE citizenid = ?
           OR CONCAT(JSON_VALUE(charinfo, '$.firstname'), ' ', JSON_VALUE(charinfo, '$.lastname')) LIKE ?
           OR JSON_VALUE(charinfo, '$.phone') = ?
        ORDER BY JSON_VALUE(charinfo, '$.lastname') LIMIT 25
    ]], { query:upper(), like, query })
    local list = {}
    for _, r in ipairs(rows) do
        local c = json.decode(r.charinfo) or {}
        list[#list + 1] = {
            citizenid = r.citizenid,
            name = nameFromCharinfo(c),
            birthdate = c.birthdate,
            warrant = getActiveWarrant('person', r.citizenid) ~= nil,
        }
    end
    if GetResourceState('ds_uebung') == 'started' then
        for _, u in ipairs(exports.ds_uebung:Suche(query) or {}) do
            list[#list + 1] = { citizenid = u.citizenid, name = u.name .. ' (Übung)', birthdate = u.birthdate, warrant = getActiveWarrant('person', u.citizenid) ~= nil }
        end
    end
    return list
end)

copCallback('getPerson', function(_, citizenid)
    if type(citizenid) ~= 'string' then return nil end
    local u = uebung(citizenid)
    if u then
        local c = u.charinfo
        return {
            citizenid = citizenid, name = nameFromCharinfo(c) .. ' (Übung)', birthdate = c.birthdate, gender = c.gender == 1 and 'Weiblich' or 'Männlich',
            nationality = c.nationality, phone = c.phone, job = u.job or 'Arbeitslos', licences = u.licences or {}, online = true,
            warrant = getActiveWarrant('person', citizenid), vehicles = u.fahrzeuge or {}, bills = {},
            records = MySQL.query.await('SELECT id, delikte, bussgeld, haft, haft_status, notiz, beamter, DATE_FORMAT(datum, "%d.%m.%Y %H:%i") AS datum FROM ds_mdt_strafregister WHERE citizenid = ? ORDER BY id DESC LIMIT 50', { citizenid }),
            notes = MySQL.query.await('SELECT id, text, autor, DATE_FORMAT(datum, "%d.%m.%Y %H:%i") AS datum FROM ds_mdt_notizen WHERE citizenid = ? ORDER BY id DESC LIMIT 50', { citizenid }),
        }
    end
    local row = MySQL.single.await('SELECT citizenid, charinfo, job, metadata FROM players WHERE citizenid = ?', { citizenid })
    if not row then return nil end
    local c = json.decode(row.charinfo) or {}
    local job = json.decode(row.job) or {}
    local metadata = json.decode(row.metadata) or {}

    local vehicles = {}
    for _, v in ipairs(MySQL.query.await('SELECT vehicle, plate, state FROM player_vehicles WHERE citizenid = ?', { citizenid })) do
        local info = exports.qbx_core:GetVehiclesByName()[v.vehicle]
        vehicles[#vehicles + 1] = {
            plate = v.plate,
            label = info and ((info.brand ~= '' and (info.brand .. ' ') or '') .. info.name) or v.vehicle,
            impounded = v.state == 2,
        }
    end

    local bills = {}
    if GetResourceState('ds_billing') == 'started' then
        for _, b in ipairs(exports.ds_billing:GetOpenBills(citizenid) or {}) do
            bills[#bills + 1] = { id = b.id, typ = b.typ, job = b.job_label, betrag = b.betrag, grund = b.grund }
        end
    end

    return {
        citizenid = row.citizenid,
        name = nameFromCharinfo(c),
        birthdate = c.birthdate,
        gender = c.gender == 1 and 'Weiblich' or 'Männlich',
        nationality = c.nationality,
        phone = c.phone,
        job = job.label or 'Arbeitslos',
        licences = metadata.licences or {},
        klassen = GetResourceState('ds_dokumente') == 'started' and exports.ds_dokumente:KlassenText(metadata) or nil,
        online = exports.qbx_core:GetPlayerByCitizenId(citizenid) ~= nil,
        warrant = getActiveWarrant('person', citizenid),
        vehicles = vehicles,
        bills = bills,
        konto = GetResourceState('ds_bank') == 'started' and exports.ds_bank:KontoInfo(citizenid) or nil,
        records = MySQL.query.await('SELECT id, delikte, bussgeld, haft, haft_status, notiz, beamter, DATE_FORMAT(datum, "%d.%m.%Y %H:%i") AS datum FROM ds_mdt_strafregister WHERE citizenid = ? ORDER BY id DESC LIMIT 50', { citizenid }),
        notes = MySQL.query.await('SELECT id, text, autor, DATE_FORMAT(datum, "%d.%m.%Y %H:%i") AS datum FROM ds_mdt_notizen WHERE citizenid = ? ORDER BY id DESC LIMIT 50', { citizenid }),
    }
end)

-- Bankkonto einfrieren/freigeben (ds_bank): keine Ein- und Ausgänge, mit Grund und Protokoll
copCallback('kontoEinfrieren', function(src, citizenid, an, grund)
    if grade(src) < Config.Permissions.kontoEinfrieren then return false, 'Dafür fehlt dir der Rang.' end
    if GetResourceState('ds_bank') ~= 'started' or type(citizenid) ~= 'string' then return false, 'Bank nicht erreichbar.' end
    grund = text(grund, 3, 160)
    if an and not grund then return false, 'Bitte einen Grund angeben (mindestens 3 Zeichen).' end
    local ok, msg = exports.ds_bank:Einfrieren(citizenid, an == true, grund, officerName(src))
    if ok then
        MySQL.insert.await('INSERT INTO ds_mdt_notizen (citizenid, text, autor) VALUES (?, ?, ?)',
            { citizenid, an and ('Bankkonto eingefroren: %s'):format(grund) or 'Bankkonto freigegeben.', officerName(src) })
    end
    return ok, msg
end)

copCallback('addNote', function(src, citizenid, note)
    note = text(note, 2, 1000)
    if type(citizenid) ~= 'string' or not note then return false end
    MySQL.insert.await('INSERT INTO ds_mdt_notizen (citizenid, text, autor) VALUES (?, ?, ?)', { citizenid, note, officerName(src) })
    return true
end)

copCallback('deleteNote', function(src, id)
    if grade(src) < Config.Permissions.deleteNote then return false end
    return MySQL.update.await('DELETE FROM ds_mdt_notizen WHERE id = ?', { tonumber(id) }) > 0
end)

---------------------------------------------------------------------------
-- Fahrzeuge
---------------------------------------------------------------------------

copCallback('searchVehicle', function(_, plate)
    plate = text(plate, 1, 10)
    if not plate then return nil end
    plate = normPlate(plate)
    local owner = GetResourceState('ds_zulassung') == 'started' and exports.ds_zulassung:GetVehicleOwner(plate) or nil
    if not owner and GetResourceState('ds_uebung') == 'started' then owner = exports.ds_uebung:Fahrzeug(plate) end
    local history = MySQL.query.await([[
        SELECT h.preis, DATE_FORMAT(h.datum, "%d.%m.%Y") AS datum, pv.charinfo AS von_info, pn.charinfo AS an_info
        FROM ds_halterwechsel h
        LEFT JOIN players pv ON pv.citizenid = h.von
        LEFT JOIN players pn ON pn.citizenid = h.an
        WHERE UPPER(TRIM(h.plate)) = ? ORDER BY h.id DESC LIMIT 10
    ]], { plate })
    local list = {}
    for _, h in ipairs(history or {}) do
        list[#list + 1] = { datum = h.datum, von = nameFromCharinfo(h.von_info), an = nameFromCharinfo(h.an_info) }
    end
    local kontrollen = MySQL.query.await([[
        SELECT beamter, ort, ergebnis, notiz, DATE_FORMAT(beginn, "%d.%m.%Y %H:%i") AS datum FROM ds_mdt_kontrollen
        WHERE plate = ? ORDER BY id DESC LIMIT 15
    ]], { plate })
    return { plate = plate, owner = owner, warrant = getActiveWarrant('fahrzeug', plate), history = list, kontrollen = kontrollen or {} }
end)

---------------------------------------------------------------------------
-- Verkehrskontrollen (ds_streife): Protokoll je Kennzeichen, erscheint in der Fahrzeugabfrage
---------------------------------------------------------------------------

---@return integer id
exports('KontrolleStart', function(src, plate, fahrzeug, ort)
    plate = normPlate(plate)
    local owner = GetResourceState('ds_zulassung') == 'started' and exports.ds_zulassung:GetVehicleOwner(plate) or nil
    return MySQL.insert.await('INSERT INTO ds_mdt_kontrollen (plate, fahrzeug, halter, ort, beamter) VALUES (?, ?, ?, ?, ?)',
        { plate:sub(1, 10), tostring(fahrzeug or ''):sub(1, 100), owner and owner.citizenid or nil, tostring(ort or ''):sub(1, 150), officerName(src) })
end)

exports('KontrolleEnde', function(id, ergebnis, notiz)
    return MySQL.update.await('UPDATE ds_mdt_kontrollen SET ergebnis = ?, notiz = ?, ende = NOW() WHERE id = ? AND ende IS NULL',
        { tostring(ergebnis or 'Ohne Beanstandung'):sub(1, 40), notiz and tostring(notiz):sub(1, 500) or nil, tonumber(id) or 0 }) > 0
end)

---------------------------------------------------------------------------
-- Fahndungen
---------------------------------------------------------------------------

copCallback('getWarrants', function(_, onlyActive)
    return MySQL.query.await(([[
        SELECT id, typ, ziel, ziel_label, grund, aktiv, autor, erledigt_von, DATE_FORMAT(datum, "%%d.%%m.%%Y %%H:%%i") AS datum
        FROM ds_mdt_fahndungen %s ORDER BY aktiv DESC, id DESC LIMIT 100
    ]]):format(onlyActive and 'WHERE aktiv = 1' or ''))
end)

copCallback('createWarrant', function(src, typ, ziel, grund)
    grund = text(grund, 3, 500)
    if (typ ~= 'person' and typ ~= 'fahrzeug') or type(ziel) ~= 'string' or not grund then return false, 'Ungültige Angaben.' end

    local label
    if typ == 'person' then
        local row = charinfoRow(ziel)
        if not row then return false, 'Person nicht gefunden.' end
        label = nameFromCharinfo(row.charinfo)
    else
        ziel = normPlate(ziel)
        if #ziel < 1 or #ziel > 8 then return false, 'Ungültiges Kennzeichen.' end
        local owner = GetResourceState('ds_zulassung') == 'started' and exports.ds_zulassung:GetVehicleOwner(ziel) or nil
        label = owner and ('%s (%s)'):format(ziel, owner.vehicle) or ziel
    end
    if getActiveWarrant(typ, ziel) then return false, 'Es gibt bereits eine aktive Fahndung.' end

    local id = MySQL.insert.await('INSERT INTO ds_mdt_fahndungen (typ, ziel, ziel_label, grund, autor) VALUES (?, ?, ?, ?, ?)',
        { typ, ziel, label, grund, officerName(src) })
    exports.ds_police:AddDispatch({
        type = 'fahndung', title = ('Neue Fahndung #%d'):format(id),
        text = ('%s: %s'):format(label, grund), caller = officerName(src), street = '',
        coords = GetEntityCoords(GetPlayerPed(src)),
    })
    log('team', ('Fahndung #%d ausgeschrieben: %s'):format(id, label), { source = src, fields = { { name = 'Grund', value = grund } } })
    return true
end)

copCallback('closeWarrant', function(src, id)
    if grade(src) < Config.Permissions.closeWarrant then return false end
    local ok = MySQL.update.await('UPDATE ds_mdt_fahndungen SET aktiv = 0, erledigt_von = ? WHERE id = ? AND aktiv = 1', { officerName(src), tonumber(id) }) > 0
    if ok then log('team', ('Fahndung #%d erledigt'):format(tonumber(id)), { source = src }) end
    return ok
end)

---------------------------------------------------------------------------
-- Berichte
---------------------------------------------------------------------------

copCallback('getReports', function(_, query)
    query = type(query) == 'string' and query:sub(1, 50) or ''
    local like = ('%%%s%%'):format(query:gsub('[%%_]', ''))
    return MySQL.query.await([[
        SELECT id, titel, autor, beteiligte, DATE_FORMAT(datum, "%d.%m.%Y %H:%i") AS datum FROM ds_mdt_berichte
        WHERE titel LIKE ? OR beteiligte LIKE ? OR CAST(id AS CHAR) = ? ORDER BY id DESC LIMIT 50
    ]], { like, like, query })
end)

copCallback('getReport', function(_, id)
    return MySQL.single.await('SELECT id, titel, inhalt, beteiligte, autor, DATE_FORMAT(datum, "%d.%m.%Y %H:%i") AS datum FROM ds_mdt_berichte WHERE id = ?', { tonumber(id) })
end)

copCallback('createReport', function(src, data)
    if type(data) ~= 'table' then return false end
    local titel = text(data.titel, 3, 150)
    local inhalt = text(data.inhalt, 10, 10000)
    if not titel or not inhalt then return false, 'Titel (3–150) und Inhalt (mind. 10 Zeichen) angeben.' end

    local involved = {}
    for _, cid in ipairs(type(data.beteiligte) == 'table' and data.beteiligte or {}) do
        local row = type(cid) == 'string' and charinfoRow(cid)
        if row then involved[#involved + 1] = { citizenid = cid, name = nameFromCharinfo(row.charinfo) } end
        if #involved >= 20 then break end
    end

    local id = MySQL.insert.await('INSERT INTO ds_mdt_berichte (titel, inhalt, beteiligte, autor) VALUES (?, ?, ?, ?)',
        { titel, inhalt, json.encode(involved), officerName(src) })
    log('team', ('Einsatzbericht #%d: %s'):format(id, titel), { source = src })
    return true, id
end)

---------------------------------------------------------------------------
-- Strafen verhängen
---------------------------------------------------------------------------

copCallback('applyCharges', function(src, data)
    if type(data) ~= 'table' or type(data.citizenid) ~= 'string' or type(data.charges) ~= 'table' then return false, 'Ungültige Angaben.' end
    local target = charinfoRow(data.citizenid)
    if not target then return false, 'Person nicht gefunden.' end

    -- Beträge NUR aus dem serverseitigen Strafkatalog
    local charges, fine, jail, felony, fs, ws = {}, 0, 0, false, false, false
    for _, id in ipairs(data.charges) do
        local p = penalById[id]
        if p then
            charges[#charges + 1] = { id = p.id, label = p.label, fine = p.fine, jail = p.jail, klasse = p.klasse }
            fine = fine + p.fine
            jail = jail + p.jail
            if p.klasse == 'F' then felony = true end
            if p.fs then fs = true end
            if p.ws then ws = true end
        end
    end
    if #charges == 0 then return false, 'Keine Delikte ausgewählt.' end
    -- Haftort: mit Verbrechen (Felony) Staatsgefängnis, sonst Zelle im Revier (gedeckelt)
    local zelle = jail > 0 and not felony
    jail = math.min(jail, zelle and Config.ZelleMax or exports.ds_police:GetMaxJail())

    local note = text(data.note, 1, 1000)
    local reportId = tonumber(data.reportId)
    local name = nameFromCharinfo(target.charinfo)
    local labels = {}
    for _, c in ipairs(charges) do labels[#labels + 1] = c.id end

    -- Haft: Person muss online und in der Nähe sein, sonst "ausstehend"
    local jailStatus = 'keine'
    local istUebung = uebung(data.citizenid) ~= nil
    if istUebung then
        -- Übungsperson: kein Bescheid, keine Haft; der Eintrag dokumentiert nur die Übung
        jailStatus = jail > 0 and 'Übung' or 'keine'
        zelle = false
    elseif zelle then
        -- Zellenstrafe: Beamter sperrt die Person im Revier per Ziel-Auge „In Zelle sperren“ ein (übernimmt diesen Eintrag)
        jailStatus = ZELLE_OFFEN
    elseif jail > 0 then
        jailStatus = 'ausstehend'
        local targetPlayer = exports.qbx_core:GetPlayerByCitizenId(data.citizenid)
        if data.jailNow and targetPlayer then
            local tsrc = targetPlayer.PlayerData.source
            if #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(GetPlayerPed(tsrc))) <= Config.JailDistance then
                if exports.ds_police:Jail(src, tsrc, jail, table.concat(labels, ', ')) then jailStatus = 'verbüßt' end
            end
        end
    end

    local recordId = addRecord({
        citizenid = data.citizenid, charges = charges, fine = fine, jail = jail,
        officerSrc = src, note = note, reportId = reportId, jailStatus = jailStatus,
    })

    if fine > 0 and not istUebung and GetResourceState('ds_billing') == 'started' then
        local officer = getPlayer(src).PlayerData
        exports.ds_billing:CreateBill({
            recipient = data.citizenid, recipientName = name,
            issuer = officer.citizenid, issuerName = officerName(src),
            job = officer.job.name, jobLabel = officer.job.label,
            typ = 'bussgeld', amount = fine,
            reason = ('Strafregister #%d: %s'):format(recordId, table.concat(labels, ', ')),
        })
    end

    log('team', ('Strafe verhängt: %s – $%d, %d Min. Haft (%s)'):format(name, fine, jail, jailStatus), {
        source = src, fields = { { name = 'Delikte', value = table.concat(labels, ', ') } },
    })
    return true, { fine = fine, jail = jail, jailStatus = jailStatus, recordId = recordId, ort = zelle and 'zelle' or (jail > 0 and 'gefaengnis' or nil), fs = fs, ws = ws }
end)

---Offene Zellenstrafe einer Person (für ds_zellen: Minuten und Grund vorausfüllen, Eintrag übernehmen)
---@return { id: integer, haft: integer, grund: string }?
exports('OffeneZellenstrafe', function(citizenid)
    local r = MySQL.single.await('SELECT id, haft, delikte FROM ds_mdt_strafregister WHERE citizenid = ? AND haft_status = ? ORDER BY id DESC LIMIT 1', { citizenid, ZELLE_OFFEN })
    if not r then return nil end
    local ok, d = pcall(json.decode, r.delikte or '[]')
    local teile = {}
    for _, c in ipairs(ok and d or {}) do teile[#teile + 1] = c.id end
    return { id = r.id, haft = r.haft, grund = ('Strafregister #%d: %s'):format(r.id, table.concat(teile, ', ')):sub(1, 200) }
end)

exports('ZellenstrafeVerbuesst', function(id, citizenid)
    return MySQL.update.await('UPDATE ds_mdt_strafregister SET haft_status = ? WHERE id = ? AND citizenid = ? AND haft_status = ?', { 'verbüßt', id, citizenid, ZELLE_OFFEN }) > 0
end)
