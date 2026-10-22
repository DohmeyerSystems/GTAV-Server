-- Logs: Konsole + Discord über ds_logs (falls gestartet)
local function log(category, message, opts)
    if GetResourceState('ds_logs') == 'started' then
        exports.ds_logs:Log(category, message, opts)
    else
        print(('[%s] %s'):format(category, message))
    end
end

local cache = {} -- identifier -> true

local function loadCache()
    local rows = MySQL.query.await('SELECT identifier FROM ds_whitelist')
    cache = {}
    for i = 1, #rows do
        cache[rows[i].identifier] = true
    end
    lib.print.info(('%d Whitelist-Einträge geladen'):format(#rows))
end

---@param src number|string
---@return string[]
local function getRelevantIdentifiers(src)
    local list = {}
    for _, idType in ipairs(Config.IdentifierTypes) do
        local id = GetPlayerIdentifierByType(src, idType)
        if id then list[#list + 1] = id end
    end
    return list
end

---@param src number|string
---@return boolean
local function isWhitelisted(src)
    for _, id in ipairs(getRelevantIdentifiers(src)) do
        if cache[id] then return true end
    end
    return false
end

exports('IsWhitelisted', isWhitelisted)

---Normalisiert Eingaben wie "discord:123", "license:abc" oder "fivem:123".
---@param input string?
---@return string?
local function normalizeIdentifier(input)
    if type(input) ~= 'string' then return end
    input = input:lower():gsub('%s+', '')
    local idType, value = input:match('^(%w+):([%w]+)$')
    if not idType then return end
    for _, allowed in ipairs(Config.IdentifierTypes) do
        if idType == allowed then return ('%s:%s'):format(idType, value) end
    end
end

AddEventHandler('playerConnecting', function(_, _, deferrals)
    if not Config.Enabled then return end -- zur Laufzeit schaltbar über ds_admin
    local src = source

    deferrals.defer()
    Wait(0)
    deferrals.update(Config.Messages.checking)

    if IsPlayerAceAllowed(src, Config.BypassAce) or isWhitelisted(src) then
        deferrals.done()
        return
    end

    local ids = getRelevantIdentifiers(src)
    if #ids == 0 then
        deferrals.done(Config.Messages.noIdentifier)
        return
    end

    -- Discord bevorzugt anzeigen, sonst die erste gefundene Kennung
    local shown = GetPlayerIdentifierByType(src, 'discord') or ids[1]
    deferrals.done(Config.Messages.denied:format(shown))
    log('whitelist', ('Verbindung abgelehnt: %s'):format(GetPlayerName(src)), { fields = { { name = 'Kennungen', value = table.concat(ids, '\n') } } })
end)

local function reply(src, msg, kind)
    if src == 0 then
        print(msg)
    else
        lib.notify(src, { title = 'Whitelist', description = msg, type = kind or 'inform' })
    end
end

local function actorName(src)
    if src == 0 then return 'console' end
    return GetPlayerIdentifierByType(src, 'license2') or GetPlayerIdentifierByType(src, 'license') or GetPlayerName(src)
end

local actions = {
    add = function(src, identifier, note)
        MySQL.insert.await('INSERT INTO ds_whitelist (identifier, added_by, note) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE note = VALUES(note)',
            { identifier, actorName(src), note })
        cache[identifier] = true
        reply(src, ('%s hinzugefügt'):format(identifier), 'success')
        log('whitelist', ('%s freigeschaltet'):format(identifier), { source = src, fields = { { name = 'Notiz', value = note or '-' } } })
    end,
    remove = function(src, identifier)
        local affected = MySQL.update.await('DELETE FROM ds_whitelist WHERE identifier = ?', { identifier })
        cache[identifier] = nil
        if affected > 0 then log('whitelist', ('%s von der Whitelist entfernt'):format(identifier), { source = src }) end
        reply(src, affected > 0 and ('%s entfernt'):format(identifier) or ('%s war nicht eingetragen'):format(identifier),
            affected > 0 and 'success' or 'error')
    end,
    check = function(src, identifier)
        reply(src, ('%s ist %s'):format(identifier, cache[identifier] and 'auf der Whitelist' or 'NICHT auf der Whitelist'))
    end,
}

lib.addCommand('whitelist', {
    help = 'Whitelist verwalten: add|remove|check <discord:ID|license:...> [Notiz]',
    params = {
        { name = 'aktion', type = 'string', help = 'add | remove | check' },
        { name = 'kennung', type = 'string', help = 'z. B. discord:123456789012345678' },
        { name = 'notiz', type = 'longString', help = 'optional, z. B. Bewerbungs-Nr.', optional = true },
    },
    restricted = Config.AdminGroups,
}, function(src, args)
    local action = actions[args.aktion and args.aktion:lower()]
    if not action then
        return reply(src, 'Unbekannte Aktion. Erlaubt: add, remove, check', 'error')
    end
    local identifier = normalizeIdentifier(args.kennung)
    if not identifier then
        return reply(src, ('Ungültige Kennung. Format: <typ>:<wert>, erlaubte Typen: %s'):format(table.concat(Config.IdentifierTypes, ', ')), 'error')
    end
    action(src, identifier, args.notiz)
end)

MySQL.ready(function()
    -- Tabelle bei Bedarf anlegen (identisch zu sql/custom/ds_whitelist.sql)
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_whitelist` (
            `identifier` varchar(80) NOT NULL,
            `added_by` varchar(80) DEFAULT NULL,
            `note` varchar(255) DEFAULT NULL,
            `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`identifier`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    loadCache()
end)

-- Für ds_admin
exports('IsEnabled', function() return Config.Enabled end)
exports('SetEnabled', function(value) Config.Enabled = value == true end)
exports('GetEntries', function()
    return MySQL.query.await('SELECT identifier, added_by, note, DATE_FORMAT(created_at, "%d.%m.%Y") AS datum FROM ds_whitelist ORDER BY created_at DESC LIMIT 500')
end)
exports('Add', function(src, identifier, note)
    identifier = normalizeIdentifier(identifier)
    if not identifier then return false end
    actions.add(src, identifier, note)
    return true
end)
exports('Remove', function(src, identifier)
    identifier = normalizeIdentifier(identifier)
    if not identifier then return false end
    actions.remove(src, identifier)
    return true
end)
