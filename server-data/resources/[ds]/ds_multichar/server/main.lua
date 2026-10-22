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

lib.callback.register('ds_multichar:server:deleteCharacter', function(src, citizenid)
    if not Config.AllowDelete then return false end
    if exports.qbx_core:GetPlayer(src) then return false end
    if not (ownedCharacters[src] and ownedCharacters[src][citizenid]) then return false end

    exports.qbx_core:DeleteCharacter(citizenid)
    ownedCharacters[src][citizenid] = nil
    log('charakter', ('Charakter %s selbst gelöscht'):format(citizenid), { source = src })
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

    MySQL.insert.await([[
        INSERT INTO ds_charakterkills (citizenid, license, charinfo, money, job, metadata, inventory, killed_by, reason)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
    ]], { row.citizenid, row.license, row.charinfo, row.money, row.job, row.metadata, row.inventory, actor, reason })

    -- Ist der Spieler online, trennt qbx_core ihn mit einer Meldung
    exports.qbx_core:DeleteCharacter(citizenid)
    log('team', ('CHARACTER KILL: %s (%s)'):format(name, citizenid), {
        source = src ~= 0 and src or nil, fields = { { name = 'Grund', value = reason or '-' }, { name = 'Archiv', value = 'Tabelle ds_charakterkills' } },
    })
    return true
end

exports('CharacterKill', CharacterKill)

MySQL.ready(function()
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
