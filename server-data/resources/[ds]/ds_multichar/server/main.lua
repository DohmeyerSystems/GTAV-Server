-- Logs: Konsole + Discord über ds_logs (falls gestartet)
local function log(category, message, opts)
    if GetResourceState('ds_logs') == 'started' then
        exports.ds_logs:Log(category, message, opts)
    else
        print(('[%s] %s'):format(category, message))
    end
end

---@type table<number, table<string, boolean>> source -> citizenids, die diesem Spieler gehören
local ownedCharacters = {}

---@param src number
---@return string? license2, string? license
local function getLicenses(src)
    return GetPlayerIdentifierByType(src, 'license2'), GetPlayerIdentifierByType(src, 'license')
end

---@param src number
---@return integer
local function getSlots(src)
    local license2, license = getLicenses(src)
    return ServerConfig.SlotOverrides[license2] or ServerConfig.SlotOverrides[license] or ServerConfig.DefaultSlots
end

---@param src number
local function fetchCharacters(src)
    local license2, license = getLicenses(src)
    local rows = MySQL.query.await([[
        SELECT citizenid, cid, charinfo, money, job, metadata
        FROM players WHERE license = ? OR license = ? ORDER BY cid
    ]], { license2 or '', license or '' })

    local owned, list = {}, {}
    for i = 1, #rows do
        local row = rows[i]
        local charinfo = json.decode(row.charinfo) or {}
        local money = json.decode(row.money) or {}
        local job = json.decode(row.job) or {}
        local metadata = json.decode(row.metadata) or {}
        owned[row.citizenid] = true
        list[#list + 1] = {
            citizenid = row.citizenid,
            cid = row.cid,
            firstname = charinfo.firstname,
            lastname = charinfo.lastname,
            birthdate = charinfo.birthdate,
            nationality = charinfo.nationality,
            gender = charinfo.gender,
            cash = money.cash or 0,
            bank = money.bank or 0,
            job = job.label or 'Arbeitslos',
            jobGrade = job.grade and job.grade.name or nil,
            einreiseOffen = metadata.einreise ~= nil and metadata.einreise ~= 'abgeschlossen',
        }
    end
    ownedCharacters[src] = owned
    return list
end

---Bestimmt den Spawnpunkt nach dem Login. ds_einreise hat Vorrang.
---@param src number
---@return vector4
local function resolveSpawn(src)
    if GetResourceState('ds_einreise') == 'started' then
        local einreiseSpawn = exports.ds_einreise:PrepareSpawn(src)
        if einreiseSpawn then return einreiseSpawn end
    end

    local player = exports.qbx_core:GetPlayer(src)
    local pos = player and player.PlayerData.position
    if pos and pos.x then
        return vec4(pos.x, pos.y, pos.z, pos.w or 0.0)
    end
    return Config.DefaultSpawn
end

---Erlaubter Bereich für das Geburtsdatum. Wird serverseitig berechnet,
---weil os.date auf dem FiveM-Client nicht verfügbar ist.
local function birthdateBounds()
    local now = os.date('*t')
    return {
        min = ('%04d-%02d-%02d'):format(now.year - Config.MaxAge, now.month, now.day),
        max = ('%04d-%02d-%02d'):format(now.year - Config.MinAge, now.month, now.day),
    }
end

lib.callback.register('ds_multichar:server:getCharacters', function(src)
    return fetchCharacters(src), getSlots(src), birthdateBounds()
end)

lib.callback.register('ds_multichar:server:getPreview', function(src, citizenid)
    if not (ownedCharacters[src] and ownedCharacters[src][citizenid]) then return end
    local row = MySQL.single.await('SELECT model, skin FROM playerskins WHERE citizenid = ? AND active = 1', { citizenid })
    if not row then return end
    return row.skin, joaat(row.model)
end)

lib.callback.register('ds_multichar:server:loadCharacter', function(src, citizenid)
    if exports.qbx_core:GetPlayer(src) then return end -- schon eingeloggt
    if not (ownedCharacters[src] and ownedCharacters[src][citizenid]) then return end
    -- derselbe Charakter nie zweimal gleichzeitig (z. B. Testclient mit derselben Lizenz)
    if exports.qbx_core:GetPlayerByCitizenId(citizenid) then
        lib.notify(src, { description = 'Dieser Charakter ist bereits eingeloggt – bitte einen anderen wählen.', type = 'error' })
        return
    end

    if not exports.qbx_core:Login(src, citizenid) then return end
    log('charakter', 'Charakter geladen', { source = src })
    return resolveSpawn(src)
end)

lib.callback.register('ds_multichar:server:createCharacter', function(src, data)
    if exports.qbx_core:GetPlayer(src) then return false, 'Bereits eingeloggt' end

    local characters = fetchCharacters(src)
    if #characters >= getSlots(src) then
        return false, 'Keine freien Charakter-Slots'
    end

    local charinfo, err = ValidateCharacter(data)
    if not charinfo then return false, err end

    local nextCid = 1
    for i = 1, #characters do
        nextCid = math.max(nextCid, (characters[i].cid or 0) + 1)
    end
    charinfo.cid = nextCid

    if not exports.qbx_core:Login(src, nil, { charinfo = charinfo }) then
        return false, 'Charakter konnte nicht erstellt werden'
    end

    local player = exports.qbx_core:GetPlayer(src)
    log('charakter', 'Neuer Charakter erstellt', {
        source = src,
        fields = {
            { name = 'Geburtsdatum', value = charinfo.birthdate, inline = true },
            { name = 'Nationalität', value = charinfo.nationality, inline = true },
        },
    })

    -- Andere Resources (z. B. ds_einreise) reagieren hierauf, BEVOR der Spawnpunkt bestimmt wird
    TriggerEvent('ds_multichar:server:characterCreated', src, player.PlayerData.citizenid)

    return true, resolveSpawn(src)
end)

---------------------------------------------------------------------------
-- Archiv: Vor dem Löschen werden alle Zeilen des Charakters (Tabellen aus
-- qbx_core config.characterDataTables) in Schattentabellen ds_archiv_<tabelle> kopiert.
-- /charwiederherstellen spielt sie 1:1 zurück.
---------------------------------------------------------------------------

local characterTables = {
    { 'players', 'citizenid' }, { 'playerskins', 'citizenid' }, { 'player_outfits', 'citizenid' },
    { 'player_vehicles', 'citizenid' }, { 'player_groups', 'citizenid' }, { 'bank_accounts_new', 'id' },
    { 'player_mails', 'citizenid' }, { 'properties', 'owner' },
    { 'npwd_phone_contacts', 'identifier' }, { 'npwd_notes', 'identifier' }, { 'npwd_phone_gallery', 'identifier' },
    { 'npwd_twitter_profiles', 'identifier' }, { 'npwd_match_profiles', 'identifier' }, { 'npwd_marketplace_listings', 'identifier' },
    { 'ds_handy_kontakte', 'konto' },
}

local function tableExists(name)
    return MySQL.scalar.await('SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?', { name }) > 0
end

---@return integer? archivId
local function archiveCharacter(citizenid, src, reason, kind)
    local row = MySQL.single.await('SELECT license, charinfo FROM players WHERE citizenid = ?', { citizenid })
    if not row then return false end
    local charinfo = json.decode(row.charinfo) or {}
    for _, t in ipairs(characterTables) do
        local name, column = t[1], t[2]
        if tableExists(name) then
            local archive = 'ds_archiv_' .. name
            MySQL.query.await(('CREATE TABLE IF NOT EXISTS `%s` LIKE `%s`'):format(archive, name))
            MySQL.query.await(('DELETE FROM `%s` WHERE `%s` = ?'):format(archive, column), { citizenid })
            MySQL.query.await(('INSERT INTO `%s` SELECT * FROM `%s` WHERE `%s` = ?'):format(archive, name, column), { citizenid })
        end
    end
    return MySQL.insert.await('INSERT INTO ds_charakterarchiv (citizenid, license, name, art, grund, von) VALUES (?, ?, ?, ?, ?, ?)', {
        citizenid, row.license, ('%s %s'):format(charinfo.firstname or '?', charinfo.lastname or '?'), kind, reason,
        (not src or src == 0) and 'Konsole' or GetPlayerName(src),
    })
end

---Handy-Daten (NPWD) auflösen, die per Fremdschlüssel am Charakter hängen. Qbox löscht nur die
---Zeilen mit der Bürger-ID – Tweets, Likes, Meldungen und Match-Views anderer Spieler blockieren sonst
---das Löschen (dann wird die ganze Lösch-Transaktion zurückgerollt).
local function releasePhoneData(citizenid)
    if tableExists('npwd_twitter_profiles') then
        local ids = MySQL.query.await('SELECT id FROM npwd_twitter_profiles WHERE identifier = ?', { citizenid }) or {}
        local list = {}
        for _, r in ipairs(ids) do list[#list + 1] = r.id end
        if #list > 0 then
            for _, t in ipairs({ 'npwd_twitter_likes', 'npwd_twitter_reports', 'npwd_twitter_tweets' }) do
                if tableExists(t) then MySQL.query.await(('DELETE FROM `%s` WHERE profile_id IN (?)'):format(t), { list }) end
            end
        end
    end
    if tableExists('npwd_match_views') and tableExists('npwd_match_profiles') then
        MySQL.query.await('DELETE v FROM npwd_match_views v JOIN npwd_match_profiles p ON v.profile = p.id WHERE p.identifier = ?', { citizenid })
        MySQL.query.await('DELETE FROM npwd_match_views WHERE identifier = ?', { citizenid })
    end
end

---Löschen über qbx_core und prüfen, ob es wirklich geklappt hat (qbx löscht im Hintergrund per Transaktion)
---@return boolean
local function deleteAndVerify(citizenid, archiveId)
    releasePhoneData(citizenid)
    exports.qbx_core:DeleteCharacter(citizenid)
    for _ = 1, 24 do
        Wait(250)
        if MySQL.scalar.await('SELECT COUNT(*) FROM players WHERE citizenid = ?', { citizenid }) == 0 then return true end
    end
    -- Fehlgeschlagen: Archiv-Eintrag zurücknehmen, der Charakter existiert ja weiter
    if archiveId then MySQL.update.await('DELETE FROM ds_charakterarchiv WHERE id = ?', { archiveId }) end
    print(('^1[ds_multichar] Löschen von %s fehlgeschlagen – siehe oxmysql-Fehler oben.^7'):format(citizenid))
    return false
end

---@return boolean ok, string message
local function restoreCharacter(citizenid)
    local entry = MySQL.single.await('SELECT id, name FROM ds_charakterarchiv WHERE citizenid = ? AND wiederhergestellt_am IS NULL ORDER BY id DESC LIMIT 1', { citizenid })
    if not entry then return false, 'Kein Archiv-Eintrag zu dieser Bürger-ID.' end
    if MySQL.scalar.await('SELECT COUNT(*) FROM players WHERE citizenid = ?', { citizenid }) > 0 then
        return false, 'Ein Charakter mit dieser Bürger-ID existiert bereits.'
    end
    for _, t in ipairs(characterTables) do
        local name, column = t[1], t[2]
        local archive = 'ds_archiv_' .. name
        if tableExists(archive) and tableExists(name) then
            MySQL.query.await(('INSERT IGNORE INTO `%s` SELECT * FROM `%s` WHERE `%s` = ?'):format(name, archive, column), { citizenid })
            MySQL.query.await(('DELETE FROM `%s` WHERE `%s` = ?'):format(archive, column), { citizenid })
        end
    end
    MySQL.update.await('UPDATE ds_charakterarchiv SET wiederhergestellt_am = NOW() WHERE id = ?', { entry.id })
    return true, ('%s (%s) wiederhergestellt.'):format(entry.name, citizenid)
end

exports('RestoreCharacter', restoreCharacter)

local function normalizeName(value)
    return (tostring(value or ''):lower():gsub('%s+', ' '):gsub('^ ', ''):gsub(' $', ''))
end

lib.callback.register('ds_multichar:server:deleteCharacter', function(src, citizenid, typedName)
    if not Config.AllowDelete then return false, 'Löschen ist deaktiviert.' end
    if exports.qbx_core:GetPlayer(src) then return false, 'Bereits eingeloggt.' end
    if not (ownedCharacters[src] and ownedCharacters[src][citizenid]) then return false, 'Nicht dein Charakter.' end

    local row = MySQL.single.await('SELECT charinfo FROM players WHERE citizenid = ?', { citizenid })
    local charinfo = row and json.decode(row.charinfo) or {}
    local fullName = ('%s %s'):format(charinfo.firstname or '', charinfo.lastname or '')
    if normalizeName(typedName) ~= normalizeName(fullName) then
        return false, 'Der eingegebene Name stimmt nicht überein.'
    end

    local archiveId = archiveCharacter(citizenid, src, 'Vom Spieler gelöscht', 'selbst')
    if not archiveId then return false, 'Archivieren fehlgeschlagen.' end
    if not deleteAndVerify(citizenid, archiveId) then
        log('charakter', ('Löschen von %s (%s) FEHLGESCHLAGEN (Datenbank)'):format(fullName, citizenid), { source = src })
        return false, 'Löschen fehlgeschlagen (Datenbankfehler). Der Charakter ist unverändert – bitte melde das dem Team.'
    end
    ownedCharacters[src][citizenid] = nil
    log('charakter', ('Charakter %s (%s) selbst gelöscht – archiviert'):format(fullName, citizenid), { source = src })
    return true
end)

AddEventHandler('playerDropped', function()
    ownedCharacters[source] = nil
end)

---------------------------------------------------------------------------
-- Character Kill (nur Team): Charakter wird archiviert und dann gelöscht
---------------------------------------------------------------------------

local pendingKills = {} -- source -> { citizenid, expires }


---Charakter archivieren und löschen (auch für ds_admin)
---@param citizenid string
---@param src number Auslöser (0 = Konsole)
---@param reason? string
---@return boolean
function CharacterKill(citizenid, src, reason)
    local row = MySQL.single.await('SELECT citizenid, license, charinfo, money, job, metadata, inventory FROM players WHERE citizenid = ?', { citizenid })
    if not row then return false end
    local charinfo = json.decode(row.charinfo) or {}
    local name = ('%s %s'):format(charinfo.firstname or '?', charinfo.lastname or '?')
    local actor = (not src or src == 0) and 'console' or ('%s (%s)'):format(GetPlayerName(src), GetPlayerIdentifierByType(src, 'license2') or GetPlayerIdentifierByType(src, 'license'))

    local killId = MySQL.insert.await([[
        INSERT INTO ds_charakterkills (citizenid, license, charinfo, money, job, metadata, inventory, killed_by, reason)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
    ]], { row.citizenid, row.license, row.charinfo, row.money, row.job, row.metadata, row.inventory, actor, reason })

    local archiveId = archiveCharacter(citizenid, src, reason, 'ck')
    -- Ist der Spieler online, trennt qbx_core ihn mit einer Meldung
    if not deleteAndVerify(citizenid, archiveId) then
        MySQL.update.await('DELETE FROM ds_charakterkills WHERE id = ?', { killId })
        log('team', ('CHARACTER KILL FEHLGESCHLAGEN: %s (%s) – Datenbankfehler, Charakter unverändert'):format(name, citizenid), { source = src ~= 0 and src or nil })
        return false
    end
    log('team', ('CHARACTER KILL: %s (%s)'):format(name, citizenid), {
        source = src ~= 0 and src or nil, fields = { { name = 'Grund', value = reason or '-' }, { name = 'Archiv', value = 'Tabelle ds_charakterkills' } },
    })
    return true
end

exports('CharacterKill', CharacterKill)

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_charakterarchiv` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `citizenid` varchar(50) NOT NULL,
            `license` varchar(255) DEFAULT NULL,
            `name` varchar(100) DEFAULT NULL,
            `art` varchar(20) NOT NULL,
            `grund` varchar(500) DEFAULT NULL,
            `von` varchar(255) DEFAULT NULL,
            `erstellt_am` timestamp NOT NULL DEFAULT current_timestamp(),
            `wiederhergestellt_am` timestamp NULL DEFAULT NULL,
            PRIMARY KEY (`id`),
            KEY `citizenid` (`citizenid`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        DELETE a FROM ds_charakterarchiv a JOIN players p ON p.citizenid = a.citizenid WHERE a.wiederhergestellt_am IS NULL
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_charakterkills` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `citizenid` varchar(50) NOT NULL,
            `license` varchar(255) NOT NULL,
            `charinfo` text DEFAULT NULL,
            `money` text DEFAULT NULL,
            `job` text DEFAULT NULL,
            `metadata` text DEFAULT NULL,
            `inventory` longtext DEFAULT NULL,
            `killed_by` varchar(255) DEFAULT NULL,
            `reason` varchar(500) DEFAULT NULL,
            `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`),
            KEY `citizenid` (`citizenid`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
end)

local function ckReply(src, msg, kind)
    if src == 0 then print(msg) return end
    lib.notify(src, { title = 'Character Kill', description = msg, type = kind or 'inform', duration = 15000 })
end

lib.addCommand('charakterkill', {
    help = 'Charakter endgültig töten (archivieren + löschen). Erst ohne "ja" aufrufen, dann mit "ja" bestätigen.',
    params = {
        { name = 'citizenid', type = 'string', help = 'Bürger-ID, z. B. ABC12345' },
        { name = 'bestaetigung', type = 'string', help = 'ja', optional = true },
        { name = 'grund', type = 'longString', help = 'Grund / Verweis auf Antrag', optional = true },
    },
    restricted = 'group.admin',
}, function(src, args)
    local citizenid = args.citizenid:upper()
    local row = MySQL.single.await('SELECT citizenid, license, charinfo, money, job, metadata, inventory FROM players WHERE citizenid = ?', { citizenid })
    if not row then return ckReply(src, ('Kein Charakter mit Bürger-ID %s gefunden.'):format(citizenid), 'error') end

    local charinfo = json.decode(row.charinfo) or {}
    local name = ('%s %s'):format(charinfo.firstname or '?', charinfo.lastname or '?')

    local pending = pendingKills[src]
    if args.bestaetigung ~= 'ja' or not pending or pending.citizenid ~= citizenid or pending.expires < os.time() then
        pendingKills[src] = { citizenid = citizenid, expires = os.time() + 60 }
        return ckReply(src, ('%s (%s) wirklich töten? Innerhalb von 60 Sekunden bestätigen mit:\n/charakterkill %s ja <Grund>'):format(name, citizenid, citizenid), 'warning')
    end
    pendingKills[src] = nil
    CharacterKill(citizenid, src, args.grund)
    ckReply(src, ('%s (%s) wurde getötet und archiviert.'):format(name, citizenid), 'success')
end)

lib.addCommand('chararchiv', {
    help = 'Archivierte (gelöschte) Charaktere anzeigen',
    params = { { name = 'suche', type = 'string', help = 'Name oder Bürger-ID', optional = true } },
    restricted = 'group.admin',
}, function(src, args)
    local like = '%' .. (args.suche or '') .. '%'
    local rows = MySQL.query.await([[
        SELECT citizenid, name, art, von, DATE_FORMAT(erstellt_am, '%d.%m.%Y %H:%i') AS datum
        FROM ds_charakterarchiv WHERE wiederhergestellt_am IS NULL AND (name LIKE ? OR citizenid LIKE ?)
        ORDER BY id DESC LIMIT 10
    ]], { like, like }) or {}
    local lines = {}
    for _, r in ipairs(rows) do
        lines[#lines + 1] = ('%s – %s (%s, %s, von %s)'):format(r.citizenid, r.name, r.art == 'ck' and 'Character Kill' or 'selbst gelöscht', r.datum, r.von)
    end
    ckReply(src, #lines > 0 and table.concat(lines, '\n') or 'Keine Einträge.')
end)

lib.addCommand('charwiederherstellen', {
    help = 'Gelöschten Charakter aus dem Archiv wiederherstellen',
    params = { { name = 'citizenid', type = 'string', help = 'Bürger-ID' } },
    restricted = 'group.admin',
}, function(src, args)
    local ok, msg = restoreCharacter(args.citizenid:upper())
    ckReply(src, msg, ok and 'success' or 'error')
    if ok then log('team', ('Charakter wiederhergestellt: %s'):format(msg), { source = src ~= 0 and src or nil }) end
end)
