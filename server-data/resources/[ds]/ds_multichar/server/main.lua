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
    lib.print.info(('%s hat Charakter %s geladen'):format(GetPlayerName(src), citizenid))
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
    lib.print.info(('%s hat Charakter %s %s (%s) erstellt'):format(
        GetPlayerName(src), charinfo.firstname, charinfo.lastname, player.PlayerData.citizenid))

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
    lib.print.info(('%s hat Charakter %s gelöscht'):format(GetPlayerName(src), citizenid))
    return true
end)

AddEventHandler('playerDropped', function()
    ownedCharacters[source] = nil
end)
