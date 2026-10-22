local lastReport = {} -- source -> os.time()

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
end)

local function isStaff(src)
    return IsPlayerAceAllowed(src, Config.Report.staffAce)
end

---@return integer police, integer ems
local function countOnDuty()
    local police, ems = 0, 0
    for _, id in ipairs(GetPlayers()) do
        local player = exports.qbx_core:GetPlayer(tonumber(id))
        local job = player and player.PlayerData.job
        if job and job.onduty then
            if job.type == Config.PoliceJobType then police = police + 1
            elseif job.type == Config.EmsJobType then ems = ems + 1 end
        end
    end
    return police, ems
end

lib.callback.register('ds_tablet:server:getData', function(src)
    local player = exports.qbx_core:GetPlayer(src)
    if not player then return nil end
    local pd = player.PlayerData
    local c = pd.charinfo
    local police, ems = countOnDuty()

    local bills = {}
    if GetResourceState('ds_billing') == 'started' then
        for _, b in ipairs(exports.ds_billing:GetOpenBills(pd.citizenid) or {}) do
            bills[#bills + 1] = { id = b.id, typ = b.typ, job = b.job_label, aussteller = b.aussteller_name, betrag = b.betrag, grund = b.grund }
        end
    end

    local reports = MySQL.query.await([[
        SELECT id, kategorie, text, status, bearbeiter, DATE_FORMAT(erstellt_am, '%d.%m.%Y %H:%i') AS datum
        FROM ds_reports WHERE citizenid = ? ORDER BY id DESC LIMIT 10
    ]], { pd.citizenid })

    return {
        server = {
            name = Config.ServerName,
            discord = Config.DiscordLink,
            rules = Config.RulesLink,
            online = #GetPlayers(),
            maxPlayers = GetConvarInt('sv_maxclients', 48),
            police = police,
            ems = ems,
            serverId = src,
        },
        character = {
            name = ('%s %s'):format(c.firstname, c.lastname),
            birthdate = c.birthdate,
            nationality = c.nationality,
            gender = c.gender == 1 and 'Weiblich' or 'Männlich',
            citizenid = pd.citizenid,
            phone = c.phone,
            account = c.account,
            job = { label = pd.job.label, grade = pd.job.grade and pd.job.grade.name, onduty = pd.job.onduty },
            gang = pd.gang and pd.gang.name ~= 'none' and { label = pd.gang.label, grade = pd.gang.grade and pd.gang.grade.name } or nil,
            cash = pd.money.cash or 0,
            bank = pd.money.bank or 0,
            licences = pd.metadata.licences or {},
        },
        bills = bills,
        reports = reports,
        reportCategories = Config.Report.categories,
        keybinds = Config.Keybinds,
    }
end)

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

    local text = type(data.text) == 'string' and data.text:gsub('^%s+', ''):gsub('%s+$', '') or ''
    if #text < 5 or #text > Config.Report.maxLength then
        return false, ('Bitte 5–%d Zeichen schreiben.'):format(Config.Report.maxLength)
    end

    lastReport[src] = now
    local c = player.PlayerData.charinfo
    local label = ('%s %s / %s'):format(c.firstname, c.lastname, GetPlayerName(src))
    local id = MySQL.insert.await('INSERT INTO ds_reports (citizenid, spieler, kategorie, text) VALUES (?, ?, ?, ?)',
        { player.PlayerData.citizenid, label, category, text })

    local staffOnline = 0
    for _, sid in ipairs(GetPlayers()) do
        local target = tonumber(sid) --[[@as number]]
        if isStaff(target) then
            staffOnline = staffOnline + 1
            lib.notify(target, {
                title = ('Support #%d – %s'):format(id, category),
                description = ('[%d] %s: %s\n/reports zum Bearbeiten'):format(src, label, text:sub(1, 150)),
                type = 'warning',
                duration = 15000,
            })
        end
    end
    lib.print.info(('Support #%d von [%d] %s (%s): %s'):format(id, src, label, category, text))
    return true, staffOnline
end)

---------------------------------------------------------------------------
-- Team: /reports
---------------------------------------------------------------------------

lib.callback.register('ds_tablet:server:getOpenReports', function(src)
    if not isStaff(src) then return nil end
    local rows = MySQL.query.await([[
        SELECT id, citizenid, spieler, kategorie, text, status, bearbeiter, DATE_FORMAT(erstellt_am, '%d.%m. %H:%i') AS datum
        FROM ds_reports WHERE status <> 'erledigt' ORDER BY id ASC LIMIT 50
    ]])
    for _, row in ipairs(rows) do
        local p = exports.qbx_core:GetPlayerByCitizenId(row.citizenid)
        row.source = p and p.PlayerData.source or nil
    end
    return rows
end)

lib.callback.register('ds_tablet:server:updateReport', function(src, id, action)
    if not isStaff(src) then return false end
    id = tonumber(id)
    if not id then return false end
    local name = GetPlayerName(src)

    local row = MySQL.single.await('SELECT citizenid, status FROM ds_reports WHERE id = ?', { id })
    if not row or row.status == 'erledigt' then return false end
    local target = exports.qbx_core:GetPlayerByCitizenId(row.citizenid)
    local targetSrc = target and target.PlayerData.source

    if action == 'uebernehmen' then
        MySQL.update.await("UPDATE ds_reports SET status = 'in Bearbeitung', bearbeiter = ? WHERE id = ?", { name, id })
        if targetSrc then
            lib.notify(targetSrc, { title = 'Support', description = ('%s kümmert sich um deine Anfrage #%d.'):format(name, id), type = 'inform', duration = 10000 })
        end
        return true
    elseif action == 'erledigt' then
        MySQL.update.await("UPDATE ds_reports SET status = 'erledigt', bearbeiter = ?, erledigt_am = NOW() WHERE id = ?", { name, id })
        if targetSrc then
            lib.notify(targetSrc, { title = 'Support', description = ('Deine Anfrage #%d wurde abgeschlossen.'):format(id), type = 'success', duration = 10000 })
        end
        return true
    elseif action == 'teleport' then
        if not targetSrc then return false end
        local coords = GetEntityCoords(GetPlayerPed(targetSrc))
        SetEntityCoords(GetPlayerPed(src), coords.x, coords.y, coords.z, false, false, false, false)
        local bucket = GetPlayerRoutingBucket(targetSrc)
        if GetPlayerRoutingBucket(src) ~= bucket then exports.qbx_core:SetPlayerBucket(src, bucket) end
        return true
    end
    return false
end)

lib.addCommand('reports', {
    help = 'Offene Support-Anfragen anzeigen (Team)',
    restricted = 'group.support',
}, function(src)
    if src == 0 then return end
    TriggerClientEvent('ds_tablet:client:openReports', src)
end)

AddEventHandler('playerDropped', function()
    lastReport[source] = nil
end)
