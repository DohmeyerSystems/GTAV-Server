-- Support-System: Anfragen aus dem Tablet, Gesprächsverlauf Spieler <-> Team,
-- interne Notizen, Bearbeitung per /reports, Statistik per /reportstats.

local STATUS_OPEN, STATUS_WORKING, STATUS_DONE = 'offen', 'in Bearbeitung', 'erledigt'
local MAX_TEXT = Config.Report.maxLength

local lastReport = {} -- source -> os.time()
local lastReply = {}  -- source -> os.time() (Spieler-Antworten, Spam-Schutz)

local function log(category, message, opts)
    if GetResourceState('ds_logs') == 'started' then
        exports.ds_logs:Log(category, message, opts)
    else
        print(('[%s] %s'):format(category, message))
    end
end

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_reports` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `citizenid` varchar(50) NOT NULL,
            `spieler` varchar(100) NOT NULL,
            `kategorie` varchar(50) NOT NULL,
            `text` varchar(600) NOT NULL,
            `status` varchar(20) NOT NULL DEFAULT 'offen',
            `bearbeiter` varchar(100) DEFAULT NULL,
            `erstellt_am` timestamp NOT NULL DEFAULT current_timestamp(),
            `erledigt_am` timestamp NULL DEFAULT NULL,
            PRIMARY KEY (`id`),
            KEY `status` (`status`),
            KEY `citizenid` (`citizenid`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    -- Ab Version 1.1: Bearbeiter eindeutig über die License zuordnen (für Statistik/Benachrichtigung)
    MySQL.query.await('ALTER TABLE `ds_reports` ADD COLUMN IF NOT EXISTS `bearbeiter_license` varchar(80) DEFAULT NULL AFTER `bearbeiter`')
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_report_nachrichten` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `report_id` int(11) NOT NULL,
            `autor` varchar(100) NOT NULL,
            `autor_typ` varchar(10) NOT NULL,
            `intern` tinyint(1) NOT NULL DEFAULT 0,
            `text` varchar(600) NOT NULL,
            `erstellt_am` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`),
            KEY `report_id` (`report_id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
end)

---------------------------------------------------------------------------
-- Hilfsfunktionen
---------------------------------------------------------------------------

local function isStaff(src)
    return IsPlayerAceAllowed(src, Config.Report.staffAce)
end

local function getLicense(src)
    return GetPlayerIdentifierByType(src, 'license2') or GetPlayerIdentifierByType(src, 'license')
end

local function findOnlineByLicense(license)
    if not license then return nil end
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id) --[[@as number]]
        if getLicense(src) == license then return src end
    end
end

local function cleanText(value)
    if type(value) ~= 'string' then return nil end
    value = value:gsub('^%s+', ''):gsub('%s+$', '')
    if #value < 2 or #value > MAX_TEXT then return nil end
    return value
end

local function notify(src, title, msg, kind)
    lib.notify(src, { title = title, description = msg, type = kind or 'inform', duration = 12000 })
end

local function notifyStaff(title, msg, kind)
    local count = 0
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id) --[[@as number]]
        if isStaff(src) then
            count = count + 1
            notify(src, title, msg, kind)
        end
    end
    return count
end

local function getReportOwner(row)
    local p = exports.qbx_core:GetPlayerByCitizenId(row.citizenid)
    return p and p.PlayerData.source or nil
end

local function addMessage(reportId, author, authorType, text, internal)
    MySQL.insert.await('INSERT INTO ds_report_nachrichten (report_id, autor, autor_typ, intern, text) VALUES (?, ?, ?, ?, ?)',
        { reportId, author, authorType, internal and 1 or 0, text })
end

---@param reportId integer
---@param includeInternal boolean
local function getMessages(reportId, includeInternal)
    return MySQL.query.await(([[
        SELECT autor, autor_typ, intern, text, DATE_FORMAT(erstellt_am, '%%d.%%m. %%H:%%i') AS datum,
            UNIX_TIMESTAMP(erstellt_am) AS zeit
        FROM ds_report_nachrichten WHERE report_id = ? %s ORDER BY id ASC
    ]]):format(includeInternal and '' or 'AND intern = 0'), { reportId })
end

---Wer eine Aktion ausführt: Teammitglied im Spiel (src) oder externes System (z. B. Discord-Bot, ohne src)
---@alias ReportActor { src?: number, name: string, license?: string }

---@param src number
---@return ReportActor
local function actorFromSource(src)
    return { src = src, name = GetPlayerName(src), license = getLicense(src) }
end

---Log mit Quelle; bei externen Akteuren steht der Name im Text
local function logAs(actor, category, message, opts)
    opts = opts or {}
    if actor.src then
        opts.source = actor.src
    else
        message = ('%s – %s'):format(message, actor.name)
    end
    log(category, message, opts)
end

-- Server-Events für andere Resources (z. B. aurelia_bridge → Discord):
--   ds_tablet:server:reportCreated (id)
--   ds_tablet:server:reportUpdated (id, was)   was = 'spieler' | 'uebernehmen' | 'antworten' | 'notiz' | 'erledigt'
local function emitUpdated(id, what)
    TriggerEvent('ds_tablet:server:reportUpdated', id, what)
end

---Wird von main.lua für das Tablet genutzt
function GetPlayerReports(citizenid)
    return MySQL.query.await([[
        SELECT r.id, r.kategorie, r.text, r.status, r.bearbeiter, DATE_FORMAT(r.erstellt_am, '%d.%m.%Y %H:%i') AS datum,
            (SELECT COUNT(*) FROM ds_report_nachrichten n WHERE n.report_id = r.id AND n.intern = 0) AS nachrichten,
            (SELECT n.autor_typ FROM ds_report_nachrichten n WHERE n.report_id = r.id AND n.intern = 0 ORDER BY n.id DESC LIMIT 1) AS letzter
        FROM ds_reports r WHERE r.citizenid = ? ORDER BY r.id DESC LIMIT 10
    ]], { citizenid })
end

---------------------------------------------------------------------------
-- Spieler (Tablet)
---------------------------------------------------------------------------

lib.callback.register('ds_tablet:server:sendReport', function(src, data)
    local player = exports.qbx_core:GetPlayer(src)
    if not player or type(data) ~= 'table' then return false, 'Ungültige Anfrage.' end

    local now = os.time()
    if lastReport[src] and now - lastReport[src] < Config.Report.cooldown then
        return false, ('Bitte warte noch %d Sekunden.'):format(Config.Report.cooldown - (now - lastReport[src]))
    end

    local category
    for _, c in ipairs(Config.Report.categories) do
        if c == data.category then category = c break end
    end
    if not category then return false, 'Bitte eine Kategorie wählen.' end

    local text = cleanText(data.text)
    if not text or #text < 5 then return false, ('Bitte 5–%d Zeichen schreiben.'):format(MAX_TEXT) end

    lastReport[src] = now
    local c = player.PlayerData.charinfo
    local label = ('%s %s / %s'):format(c.firstname, c.lastname, GetPlayerName(src))
    local id = MySQL.insert.await('INSERT INTO ds_reports (citizenid, spieler, kategorie, text) VALUES (?, ?, ?, ?)',
        { player.PlayerData.citizenid, label, category, text })

    local staffOnline = notifyStaff(('Support #%d – %s'):format(id, category),
        ('[%d] %s: %s\n/reports zum Bearbeiten'):format(src, label, text:sub(1, 150)), 'warning')
    log('support', ('Neue Anfrage #%d (%s)'):format(id, category), { source = src, fields = { { name = 'Text', value = text } } })
    TriggerEvent('ds_tablet:server:reportCreated', id)
    return true, staffOnline
end)

lib.callback.register('ds_tablet:server:getReportThread', function(src, id)
    local player = exports.qbx_core:GetPlayer(src)
    id = tonumber(id)
    if not player or not id then return nil end
    local row = MySQL.single.await('SELECT id, citizenid, kategorie, text, status, bearbeiter FROM ds_reports WHERE id = ?', { id })
    if not row or row.citizenid ~= player.PlayerData.citizenid then return nil end
    row.citizenid = nil
    row.messages = getMessages(id, false)
    return row
end)

lib.callback.register('ds_tablet:server:replyReport', function(src, id, text)
    local player = exports.qbx_core:GetPlayer(src)
    id = tonumber(id)
    text = cleanText(text)
    if not player or not id then return false, 'Ungültige Anfrage.' end
    if not text then return false, ('Bitte 2–%d Zeichen schreiben.'):format(MAX_TEXT) end

    local now = os.time()
    if lastReply[src] and now - lastReply[src] < 10 then return false, 'Bitte kurz warten.' end

    local row = MySQL.single.await('SELECT citizenid, status, bearbeiter_license FROM ds_reports WHERE id = ?', { id })
    if not row or row.citizenid ~= player.PlayerData.citizenid then return false, 'Anfrage nicht gefunden.' end
    if row.status == STATUS_DONE then return false, 'Die Anfrage ist bereits abgeschlossen.' end

    lastReply[src] = now
    local c = player.PlayerData.charinfo
    addMessage(id, ('%s %s'):format(c.firstname, c.lastname), 'spieler', text, false)

    local msg = ('[%d] antwortet auf #%d: %s'):format(src, id, text:sub(1, 150))
    local handler = findOnlineByLicense(row.bearbeiter_license)
    if handler then
        notify(handler, ('Support #%d'):format(id), msg, 'warning')
    else
        notifyStaff(('Support #%d'):format(id), msg, 'warning')
    end
    emitUpdated(id, 'spieler')
    return true
end)

---------------------------------------------------------------------------
-- Team
---------------------------------------------------------------------------

lib.callback.register('ds_tablet:server:getOpenReports', function(src)
    if not isStaff(src) then return nil end
    local rows = MySQL.query.await([[
        SELECT r.id, r.citizenid, r.spieler, r.kategorie, r.text, r.status, r.bearbeiter, DATE_FORMAT(r.erstellt_am, '%d.%m. %H:%i') AS datum,
            (SELECT COUNT(*) FROM ds_report_nachrichten n WHERE n.report_id = r.id) AS nachrichten
        FROM ds_reports r WHERE r.status <> 'erledigt' ORDER BY r.id ASC LIMIT 50
    ]])
    for _, row in ipairs(rows) do row.source = getReportOwner(row) end
    return rows
end)

lib.callback.register('ds_tablet:server:getReportDetail', function(src, id)
    if not isStaff(src) then return nil end
    id = tonumber(id)
    local row = id and MySQL.single.await('SELECT id, citizenid, spieler, kategorie, text, status, bearbeiter, DATE_FORMAT(erstellt_am, \'%d.%m. %H:%i\') AS datum FROM ds_reports WHERE id = ?', { id })
    if not row then return nil end
    row.source = getReportOwner(row)
    row.messages = getMessages(id, true)
    return row
end)

local actions = {}

-- Alle Aktionen: actions[name](actor, id, row, text) -> boolean
-- teleport/holen brauchen ein Teammitglied im Spiel (actor.src).

function actions.uebernehmen(actor, id, row)
    MySQL.update.await('UPDATE ds_reports SET status = ?, bearbeiter = ?, bearbeiter_license = ? WHERE id = ?',
        { STATUS_WORKING, actor.name, actor.license, id })
    local owner = getReportOwner(row)
    if owner then notify(owner, 'Support', ('%s kümmert sich um deine Anfrage #%d.'):format(actor.name, id)) end
    logAs(actor, 'support', ('Anfrage #%d übernommen'):format(id))
    return true
end

function actions.antworten(actor, id, row, text)
    text = cleanText(text)
    if not text then return false end
    addMessage(id, actor.name, 'team', text, false)
    if row.status == STATUS_OPEN then
        MySQL.update.await('UPDATE ds_reports SET status = ?, bearbeiter = ?, bearbeiter_license = ? WHERE id = ?',
            { STATUS_WORKING, actor.name, actor.license, id })
    end
    local owner = getReportOwner(row)
    if owner then notify(owner, ('Support #%d – Antwort'):format(id), ('%s: %s\nVerlauf im Tablet (F6)'):format(actor.name, text:sub(1, 200)), 'success') end
    logAs(actor, 'support', ('Antwort auf #%d'):format(id), { fields = { { name = 'Text', value = text } } })
    return true
end

function actions.notiz(actor, id, _, text)
    text = cleanText(text)
    if not text then return false end
    addMessage(id, actor.name, 'team', text, true)
    return true
end

function actions.erledigt(actor, id, row)
    MySQL.update.await('UPDATE ds_reports SET status = ?, bearbeiter = ?, bearbeiter_license = ?, erledigt_am = NOW() WHERE id = ?',
        { STATUS_DONE, actor.name, actor.license, id })
    local owner = getReportOwner(row)
    if owner then notify(owner, 'Support', ('Deine Anfrage #%d wurde abgeschlossen.'):format(id), 'success') end
    logAs(actor, 'support', ('Anfrage #%d abgeschlossen'):format(id))
    return true
end

local NEEDS_INGAME = { teleport = true, holen = true }

function actions.teleport(actor, _, row)
    local src = actor.src
    local owner = src and getReportOwner(row)
    if not owner then return false end
    local coords = GetEntityCoords(GetPlayerPed(owner))
    exports.qbx_core:SetPlayerBucket(src, GetPlayerRoutingBucket(owner))
    SetEntityCoords(GetPlayerPed(src), coords.x, coords.y, coords.z, false, false, false, false)
    log('team', ('Teleport zum Spieler (Support #%d)'):format(row.id), { source = src, target = owner })
    return true
end

function actions.holen(actor, _, row)
    local src = actor.src
    local owner = src and getReportOwner(row)
    if not owner then return false end
    local coords = GetEntityCoords(GetPlayerPed(src))
    exports.qbx_core:SetPlayerBucket(owner, GetPlayerRoutingBucket(src))
    SetEntityCoords(GetPlayerPed(owner), coords.x + 1.0, coords.y, coords.z, false, false, false, false)
    log('team', ('Spieler geholt (Support #%d)'):format(row.id), { source = src, target = owner })
    return true
end

lib.callback.register('ds_tablet:server:updateReport', function(src, id, action, text)
    if not isStaff(src) then return false end
    id = tonumber(id)
    local fn = actions[action]
    if not id or not fn then return false end

    local row = MySQL.single.await('SELECT id, citizenid, status FROM ds_reports WHERE id = ?', { id })
    if not row then return false end
    if row.status == STATUS_DONE and action ~= 'teleport' and action ~= 'holen' then return false end
    local ok = fn(actorFromSource(src), id, row, text)
    if ok and not NEEDS_INGAME[action] then emitUpdated(id, action) end
    return ok
end)

lib.addCommand('reports', {
    help = 'Offene Support-Anfragen anzeigen (Team)',
    restricted = 'group.support',
}, function(src)
    if src == 0 then return end
    TriggerClientEvent('ds_tablet:client:openReports', src)
end)

lib.addCommand('reportstats', {
    help = 'Support-Statistik pro Teammitglied',
    restricted = 'group.support',
}, function(src)
    local rows = MySQL.query.await([[
        SELECT MAX(bearbeiter) AS bearbeiter,
            CAST(SUM(erledigt_am >= NOW() - INTERVAL 7 DAY) AS UNSIGNED) AS tage7,
            CAST(SUM(erledigt_am >= NOW() - INTERVAL 30 DAY) AS UNSIGNED) AS tage30,
            COUNT(*) AS gesamt,
            CAST(ROUND(AVG(TIMESTAMPDIFF(MINUTE, erstellt_am, erledigt_am))) AS SIGNED) AS minuten
        FROM ds_reports WHERE status = 'erledigt' AND bearbeiter IS NOT NULL
        GROUP BY COALESCE(bearbeiter_license, bearbeiter) ORDER BY tage30 DESC, gesamt DESC LIMIT 25
    ]])
    local open = MySQL.scalar.await("SELECT COUNT(*) FROM ds_reports WHERE status <> 'erledigt'")
    if src == 0 then
        print(('Offene Anfragen: %d'):format(open))
        for _, r in ipairs(rows) do
            print(('%-24s 7T: %3d  30T: %3d  gesamt: %4d  Ø %s min'):format(r.bearbeiter, r.tage7 or 0, r.tage30 or 0, r.gesamt, r.minuten or '-'))
        end
        return
    end
    TriggerClientEvent('ds_tablet:client:showStats', src, rows, open)
end)

AddEventHandler('playerDropped', function()
    lastReport[source] = nil
    lastReply[source] = nil
end)

---------------------------------------------------------------------------
-- Für ds_admin: Tickets komplett im Admin-Tablet bearbeiten
---------------------------------------------------------------------------

---@param filter? { status?: string, query?: string, citizenid?: string }
exports('GetReports', function(filter)
    filter = type(filter) == 'table' and filter or {}
    local where, params = {}, {}
    if filter.status == 'offen' then
        where[#where + 1] = 'r.status = ?' params[#params + 1] = STATUS_OPEN
    elseif filter.status == 'bearbeitung' then
        where[#where + 1] = 'r.status = ?' params[#params + 1] = STATUS_WORKING
    elseif filter.status == 'erledigt' then
        where[#where + 1] = 'r.status = ?' params[#params + 1] = STATUS_DONE
    elseif filter.status ~= 'alle' then
        where[#where + 1] = 'r.status <> ?' params[#params + 1] = STATUS_DONE
    end
    if type(filter.citizenid) == 'string' then
        where[#where + 1] = 'r.citizenid = ?' params[#params + 1] = filter.citizenid
    end
    if type(filter.query) == 'string' and #filter.query >= 2 then
        local like = '%' .. filter.query:sub(1, 50):gsub('[%%_\\]', '\\%0') .. '%'
        where[#where + 1] = '(r.spieler LIKE ? OR r.text LIKE ? OR r.citizenid = ? OR r.id = ?)'
        params[#params + 1] = like
        params[#params + 1] = like
        params[#params + 1] = filter.query
        params[#params + 1] = tonumber(filter.query) or 0
    end
    local rows = MySQL.query.await(([[
        SELECT r.id, r.citizenid, r.spieler, r.kategorie, r.text, r.status, r.bearbeiter,
            DATE_FORMAT(r.erstellt_am, '%%d.%%m. %%H:%%i') AS datum,
            (SELECT COUNT(*) FROM ds_report_nachrichten n WHERE n.report_id = r.id) AS nachrichten,
            (SELECT n.autor_typ FROM ds_report_nachrichten n WHERE n.report_id = r.id AND n.intern = 0 ORDER BY n.id DESC LIMIT 1) AS letzter
        FROM ds_reports r %s ORDER BY (r.status = 'erledigt') ASC, r.id %s LIMIT 100
    ]]):format(#where > 0 and ('WHERE ' .. table.concat(where, ' AND ')) or '', filter.status == 'erledigt' and 'DESC' or 'ASC'), params) or {}
    for _, row in ipairs(rows) do row.source = getReportOwner(row) end
    return rows
end)

local function getReportDetail(id)
    id = tonumber(id)
    local row = id and MySQL.single.await([[
        SELECT id, citizenid, spieler, kategorie, text, status, bearbeiter,
            DATE_FORMAT(erstellt_am, '%d.%m.%Y %H:%i') AS datum, DATE_FORMAT(erledigt_am, '%d.%m.%Y %H:%i') AS erledigt,
            UNIX_TIMESTAMP(erstellt_am) AS erstellt
        FROM ds_reports WHERE id = ?
    ]], { id })
    if not row then return nil end
    row.source = getReportOwner(row)
    row.messages = getMessages(id, true)
    return row
end
exports('GetReportDetail', getReportDetail)

---@param actor ReportActor
---@return boolean ok, string? fehler
local function runAction(actor, id, action, text)
    id = tonumber(id)
    local fn = actions[action]
    if not id or not fn then return false, 'Unbekannte Aktion.' end
    if NEEDS_INGAME[action] and not actor.src then return false, 'Nur im Spiel möglich.' end
    local row = MySQL.single.await('SELECT id, citizenid, status FROM ds_reports WHERE id = ?', { id })
    if not row then return false, 'Ticket nicht gefunden.' end
    if row.status == STATUS_DONE and action ~= 'teleport' and action ~= 'holen' and action ~= 'notiz' then
        return false, 'Ticket ist bereits erledigt.'
    end
    if (action == 'antworten' or action == 'notiz') and not cleanText(text) then
        return false, ('Bitte 2–%d Zeichen schreiben.'):format(MAX_TEXT)
    end
    local ok = fn(actor, id, row, text)
    if not ok then return false, NEEDS_INGAME[action] and 'Spieler ist nicht online.' or 'Aktion fehlgeschlagen.' end
    if not NEEDS_INGAME[action] then emitUpdated(id, action) end
    return true
end

---Für ds_admin (Teammitglied im Spiel)
---@return boolean ok, string? fehler
exports('ReportAction', function(src, id, action, text)
    return runAction(actorFromSource(src), id, action, text)
end)

---Für externe Systeme ohne Spieler (z. B. Discord-Bot über aurelia_bridge).
---actor.name erscheint als Bearbeiter/Autor, actor.license (z. B. "discord:123…") gruppiert die /reportstats.
---@param actor { name: string, license?: string }
---@return boolean ok, string? fehler
exports('ReportActionAs', function(actor, id, action, text)
    if type(actor) ~= 'table' or type(actor.name) ~= 'string' then return false, 'Ungültiger Akteur.' end
    local name = actor.name:gsub('[%c]', ' '):gsub('^%s+', ''):gsub('%s+$', ''):sub(1, 100)
    if name == '' then return false, 'Ungültiger Akteur.' end
    local license = type(actor.license) == 'string' and actor.license:sub(1, 80) or nil
    return runAction({ name = name, license = license }, id, action, text)
end)

---Neue Tickets seit einer ID (aufsteigend, max. 20) und die aktuell höchste ID
---@return table[] reports, integer maxId
exports('GetReportsSince', function(afterId)
    afterId = tonumber(afterId) or 0
    local rows = MySQL.query.await('SELECT id FROM ds_reports WHERE id > ? ORDER BY id ASC LIMIT 20', { afterId }) or {}
    local list = {}
    for _, r in ipairs(rows) do list[#list + 1] = getReportDetail(r.id) end
    return list, MySQL.scalar.await('SELECT COALESCE(MAX(id), 0) FROM ds_reports') or 0
end)

exports('GetStats', function()
    return MySQL.query.await([[
        SELECT MAX(bearbeiter) AS bearbeiter,
            CAST(SUM(erledigt_am >= NOW() - INTERVAL 7 DAY) AS UNSIGNED) AS tage7,
            CAST(SUM(erledigt_am >= NOW() - INTERVAL 30 DAY) AS UNSIGNED) AS tage30,
            COUNT(*) AS gesamt,
            CAST(ROUND(AVG(TIMESTAMPDIFF(MINUTE, erstellt_am, erledigt_am))) AS SIGNED) AS minuten
        FROM ds_reports WHERE status = 'erledigt' AND bearbeiter IS NOT NULL
        GROUP BY COALESCE(bearbeiter_license, bearbeiter) ORDER BY tage30 DESC, gesamt DESC LIMIT 25
    ]]) or {}
end)
