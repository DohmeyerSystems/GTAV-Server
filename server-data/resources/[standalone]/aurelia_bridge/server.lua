-- Aurelia-Life x SystemBOT – FiveM Bridge
-- Abgesicherte HTTP-Schnittstelle unter http://<server>:<port>/aurelia_bridge/
-- Nutzt die vorhandenen Systeme: Qbox-Tabelle `bans` (wie ds_admin), ds_whitelist, ds_admin-Ankündigungen, ds_logs.

local PERMANENT = 2147483647 -- wie ds_admin: höchster Wert der Spalte bans.expire
local TOKEN = GetConvar('aurelia_bridge_token', Config.Token)

local function started(resource) return GetResourceState(resource) == 'started' end

local function log(message, fields)
    if started('ds_logs') then
        exports.ds_logs:Log(Config.LogCategory, ('[Discord] %s'):format(message), { fields = fields })
    else
        print(('[aurelia_bridge] %s'):format(message))
    end
end

local function serverId(value)
    local n = tonumber(value)
    if not n then return nil end
    local src = tostring(math.floor(n))
    return GetPlayerName(src) and src or nil
end

local function banText(reason, expire)
    if expire >= PERMANENT then return ('Du wurdest dauerhaft gebannt.\nGrund: %s'):format(reason) end
    return ('Du wurdest gebannt bis %s.\nGrund: %s'):format(os.date('%d.%m.%Y %H:%M', expire), reason)
end

local function playerList()
    local list = {}
    for _, src in ipairs(GetPlayers()) do
        local identifiers = {}
        for _, id in ipairs(GetPlayerIdentifiers(src)) do
            if not id:find('^ip:') then identifiers[#identifiers + 1] = id end
        end
        local entry = { id = tonumber(src), name = GetPlayerName(src), ping = GetPlayerPing(src), identifiers = identifiers }
        if started('qbx_core') then
            local player = exports.qbx_core:GetPlayer(tonumber(src))
            if player then
                local c = player.PlayerData.charinfo
                entry.character = ('%s %s'):format(c.firstname, c.lastname)
                entry.job = player.PlayerData.job and player.PlayerData.job.label
            end
        end
        list[#list + 1] = entry
    end
    return list
end

-- Spieler kicken, deren Identifier zu einem der Werte passt
local function dropMatching(values, message)
    local wanted = {}
    for _, v in ipairs(values) do if v then wanted[v] = true end end
    local dropped = {}
    for _, src in ipairs(GetPlayers()) do
        for _, id in ipairs(GetPlayerIdentifiers(src)) do
            if wanted[id] then
                dropped[#dropped + 1] = GetPlayerName(src)
                DropPlayer(src, message)
                break
            end
        end
    end
    return dropped
end

-- Ordnet einen Identifier der passenden Spalte der bans-Tabelle zu (so prüft qbx_core beim Verbinden)
local function banColumn(identifier)
    local kind = identifier:match('^(%w+):')
    if kind == 'license' or kind == 'license2' then return 'license' end
    if kind == 'discord' then return 'discord' end
    if kind == 'ip' then return 'ip' end
    return nil
end

---------------------------------------------------------------------------
-- Endpunkte
---------------------------------------------------------------------------

local routes = {}

routes['GET /players'] = function()
    return 200, { players = playerList(), max = GetConvarInt('sv_maxclients', 48) }
end

routes['POST /kick'] = function(body)
    local src = serverId(body.id)
    if not src then return 404, { error = 'Spieler mit dieser ID ist nicht online.' } end
    local name = GetPlayerName(src)
    DropPlayer(src, ('Du wurdest vom Team gekickt.\nGrund: %s'):format(body.reason or '-'))
    log(('%s gekickt von %s'):format(name, body.by or '?'), { { name = 'Grund', value = body.reason or '-' } })
    return 200, { ok = true, name = name }
end

routes['POST /ban'] = function(body)
    local row = { name = body.name, license = nil, discord = nil, ip = nil }

    if body.id then
        local src = serverId(body.id)
        if not src then return 404, { error = 'Spieler mit dieser ID ist nicht online.' } end
        row.name = GetPlayerName(src)
        -- wie ds_admin: Account-License (license2 bevorzugt), Discord und IP
        row.license = GetPlayerIdentifierByType(src, 'license2') or GetPlayerIdentifierByType(src, 'license')
        row.discord = GetPlayerIdentifierByType(src, 'discord')
        row.ip = GetPlayerIdentifierByType(src, 'ip')
    end

    for _, identifier in ipairs(type(body.identifiers) == 'table' and body.identifiers or {}) do
        identifier = tostring(identifier):lower()
        local column = banColumn(identifier)
        if not column then
            return 400, { error = ('%s wird von Qbox beim Verbinden nicht geprüft. Erlaubt: license:, license2:, discord:'):format(identifier) }
        end
        row[column] = row[column] or identifier
    end

    if not row.license and not row.discord and not row.ip then
        return 400, { error = 'Keine License, Discord-ID oder IP zum Bannen.' }
    end

    local hours = tonumber(body.hours) or 0
    local expire = hours <= 0 and PERMANENT or math.min(PERMANENT, os.time() + math.floor(hours * 3600))
    local reason = tostring(body.reason or '-'):sub(1, 250)
    local by = tostring(body.by or 'Discord'):sub(1, 255)
    row.name = tostring(row.name or row.discord or row.license):sub(1, 50)

    local banId = MySQL.insert.await('INSERT INTO bans (name, license, discord, ip, reason, expire, bannedby) VALUES (?, ?, ?, ?, ?, ?, ?)', {
        row.name, row.license, row.discord, row.ip, reason, expire, by,
    })

    local message = banText(reason, expire)
    local dropped = dropMatching({ row.license, row.discord, row.ip }, message)

    log(('%s gebannt von %s (%s)'):format(row.name, by, expire >= PERMANENT and 'permanent' or os.date('%d.%m.%Y %H:%M', expire)), {
        { name = 'Grund', value = reason },
        { name = 'Kennungen', value = table.concat({ row.license or '-', row.discord or '-' }, '\n') },
    })

    return 200, {
        ok = true,
        dropped = dropped,
        ban = { id = banId, name = row.name, license = row.license, discord = row.discord, reason = reason, expire = expire, permanent = expire >= PERMANENT },
    }
end

routes['POST /unban'] = function(body)
    local id = tonumber(body.banId)
    local ban = id and MySQL.single.await('SELECT id, name, license, discord, reason FROM bans WHERE id = ?', { id })
    if not ban then return 404, { error = 'Bann nicht gefunden.' } end
    MySQL.update.await('DELETE FROM bans WHERE id = ?', { id })
    log(('Entbannt: %s (Bann #%d) von %s'):format(ban.name or '?', id, body.by or '?'), { { name = 'Alter Grund', value = ban.reason or '-' } })
    return 200, { ok = true, ban = ban }
end

routes['GET /bans'] = function()
    local bans = MySQL.query.await(
        'SELECT id, name, license, discord, reason, expire, bannedby FROM bans WHERE expire > ? ORDER BY id DESC LIMIT 25', { os.time() }
    ) or {}
    for _, b in ipairs(bans) do b.permanent = b.expire >= PERMANENT end
    local total = MySQL.scalar.await('SELECT COUNT(*) FROM bans WHERE expire > ?', { os.time() }) or #bans
    return 200, { bans = bans, total = total }
end

routes['POST /whitelist'] = function(body)
    if not started('ds_whitelist') then return 503, { error = 'ds_whitelist läuft nicht.' } end
    local identifier = tostring(body.identifier or ''):lower()
    local action = body.action
    if action == 'check' then
        local found = MySQL.scalar.await('SELECT 1 FROM ds_whitelist WHERE identifier = ?', { identifier })
        return 200, { ok = true, whitelisted = found ~= nil }
    end
    local ok
    if action == 'add' then
        ok = exports.ds_whitelist:Add(0, identifier, body.note)
    elseif action == 'remove' then
        ok = exports.ds_whitelist:Remove(0, identifier)
    else
        return 400, { error = 'Unbekannte Aktion (add, remove, check).' }
    end
    if not ok then return 400, { error = 'Ungültige Kennung.' } end
    return 200, { ok = true }
end

routes['POST /announce'] = function(body)
    local message = tostring(body.message or ''):gsub('[%c]', ' '):sub(1, 400)
    if message == '' then return 400, { error = 'Leere Nachricht.' } end
    if Config.AnnounceEvent and started('ds_admin') then
        TriggerClientEvent(Config.AnnounceEvent, -1, message)
    else
        TriggerClientEvent('chat:addMessage', -1, { color = { 201, 162, 39 }, multiline = true, args = { Config.AnnounceChatPrefix, message } })
    end
    log(('Ankündigung von %s: %s'):format(body.by or '?', message))
    return 200, { ok = true, players = #GetPlayers() }
end

---------------------------------------------------------------------------
-- Support-Tickets aus dem Spieler-Tablet (ds_tablet ≥ 1.2.0)
-- Nur über die Schnittstelle von ds_tablet: Exports GetReportsSince / GetReportDetail / ReportActionAs
-- und die Server-Events reportCreated / reportUpdated. Kein direkter Zugriff auf dessen Tabellen.
---------------------------------------------------------------------------

local dirty = {}          -- Ticket-ID -> true, seit der letzten Abfrage geändert
local dirtyCount = 0
local fullRefresh = true  -- nach (Neu-)Start der Bridge einmal alle beobachteten Tickets liefern

AddEventHandler('ds_tablet:server:reportUpdated', function(id)
    id = tonumber(id)
    if not id or dirty[id] then return end
    dirty[id] = true
    dirtyCount = dirtyCount + 1
    if dirtyCount > 500 then dirty, dirtyCount, fullRefresh = {}, 0, true end
end)

-- Exports-Proxys gibt es in FiveM immer – daher die Version aus dem fxmanifest prüfen.
-- Gibt (true) oder (false, Fehlertext mit Anleitung) zurück.
local function tabletReady()
    local state = GetResourceState('ds_tablet')
    if state ~= 'started' then
        return false, ('ds_tablet läuft nicht (Status: %s). In der Server-Konsole: ensure ds_tablet'):format(state)
    end
    local version = GetResourceMetadata('ds_tablet', 'version', 0) or '?'
    local major, minor = version:match('^(%d+)%.(%d+)')
    major, minor = tonumber(major) or 0, tonumber(minor) or 0
    if major > 1 or (major == 1 and minor >= 2) then return true end
    return false, ('ds_tablet meldet Version %s, benötigt wird 1.2.0. Ist das Update eingespielt (server-data/resources/[ds]/ds_tablet/fxmanifest.lua)? '
        .. 'FiveM liest die fxmanifest erst nach "refresh" neu ein – in der Server-Konsole: refresh, dann restart ds_tablet'):format(version)
end

-- Diagnose für /konfig-pruefen im Discord
routes['GET /health'] = function()
    local function info(res)
        return { state = GetResourceState(res), version = GetResourceMetadata(res, 'version', 0) }
    end
    local ready, why = tabletReady()
    return 200, {
        bridge = GetResourceMetadata(GetCurrentResourceName(), 'version', 0),
        resources = {
            ds_tablet = info('ds_tablet'), ds_whitelist = info('ds_whitelist'), ds_admin = info('ds_admin'),
            ds_logs = info('ds_logs'), qbx_core = info('qbx_core'), oxmysql = info('oxmysql'),
        },
        ticketsReady = ready, ticketsProblem = why,
        players = #GetPlayers(),
    }
end

-- Detail aus ds_tablet in das Format des Bots bringen
local function botTicket(detail)
    if not detail then return nil end
    local messages = {}
    local all = detail.messages or {}
    for i = #all, math.max(1, #all - 7), -1 do messages[#messages + 1] = all[i] end -- neueste zuerst, max. 8
    local owner = detail.source
    return {
        id = detail.id, citizenid = detail.citizenid, spieler = detail.spieler, kategorie = detail.kategorie,
        text = detail.text, status = detail.status, bearbeiter = detail.bearbeiter, erstellt = detail.erstellt,
        online = owner ~= nil, serverId = owner,
        discord = owner and GetPlayerIdentifierByType(owner, 'discord') or nil,
        messageCount = #all, messages = messages,
    }
end

-- body: { afterId = letzte bekannte ID (nil = nur aktuelle höchste ID liefern), watch = { IDs offener Tickets } }
routes['POST /tickets/sync'] = function(body)
    local ready, why = tabletReady()
    if not ready then return 503, { error = why } end
    local afterId = tonumber(body.afterId)
    local list, maxId = exports.ds_tablet:GetReportsSince(afterId or math.maxinteger)
    local result = { maxId = maxId or 0, new = {}, updates = {} }
    if afterId then
        for _, detail in ipairs(list or {}) do result.new[#result.new + 1] = botTicket(detail) end
    end

    local refreshAll = fullRefresh
    fullRefresh = false
    for _, raw in ipairs(type(body.watch) == 'table' and body.watch or {}) do
        local id = tonumber(raw)
        if id and (refreshAll or dirty[id]) and #result.updates < 50 then
            if dirty[id] then dirty[id] = nil; dirtyCount = dirtyCount - 1 end -- vor dem Laden löschen: Änderungen währenddessen gehen nicht verloren
            local ticket = botTicket(exports.ds_tablet:GetReportDetail(id))
            if ticket then result.updates[#result.updates + 1] = ticket end
        end
    end
    return 200, result
end

-- body: { id, action = 'uebernehmen'|'antworten'|'notiz'|'erledigt', text, by = Anzeigename, byId = Discord-ID }
routes['POST /tickets/action'] = function(body)
    local ready, why = tabletReady()
    if not ready then return 503, { error = why } end
    local allowed = { uebernehmen = true, antworten = true, notiz = true, erledigt = true }
    if not allowed[body.action] then return 400, { error = 'Unbekannte Aktion.' } end
    local actor = {
        name = ('%s (Discord)'):format(tostring(body.by or 'Team'):sub(1, 80)),
        license = body.byId and ('discord:%s'):format((tostring(body.byId):gsub('%D', ''))) or nil,
    }
    local ok, err = exports.ds_tablet:ReportActionAs(actor, body.id, body.action, body.text)
    if not ok then return 400, { error = err or 'Aktion fehlgeschlagen.' } end
    local ticket = botTicket(exports.ds_tablet:GetReportDetail(body.id))
    return 200, { ok = true, ticket = ticket, playerNotified = ticket and ticket.online or false }
end

---------------------------------------------------------------------------
-- HTTP-Handler
---------------------------------------------------------------------------

local function header(req, name)
    for key, value in pairs(req.headers or {}) do
        if key:lower() == name then return value end
    end
    return nil
end

local function ipAllowed(address)
    if not Config.AllowedIPs or #Config.AllowedIPs == 0 then return true end
    local ip = (address or ''):match('^%[?([^%]]+)%]?:%d+$') or address
    for _, allowed in ipairs(Config.AllowedIPs) do
        if ip == allowed then return true end
    end
    return false
end

local function send(res, status, body)
    res.writeHead(status, { ['Content-Type'] = 'application/json' })
    res.send(json.encode(body))
end

SetHttpHandler(function(req, res)
    if not ipAllowed(req.address) then
        return send(res, 403, { error = 'IP nicht erlaubt.' })
    end
    if TOKEN == 'HIER_DEIN_GEHEIMES_TOKEN' or #TOKEN < 16 or header(req, 'x-aurelia-token') ~= TOKEN then
        return send(res, 401, { error = 'Ungültiges Token.' })
    end

    local handler = routes[('%s %s'):format(req.method, req.path)]
    if not handler then
        return send(res, 404, { error = 'Unbekannter Endpunkt.' })
    end

    local function run(raw)
        local body = {}
        if raw and raw ~= '' then
            local ok, decoded = pcall(json.decode, raw)
            if not ok or type(decoded) ~= 'table' then
                return send(res, 400, { error = 'Ungültiges JSON.' })
            end
            body = decoded
        end
        -- Datenbank-Aufrufe (await) brauchen einen eigenen Thread
        CreateThread(function()
            local ok, status, result = pcall(handler, body)
            if not ok then
                print(('^1[aurelia_bridge] Fehler: %s^0'):format(status))
                return send(res, 500, { error = 'Interner Fehler (siehe Server-Konsole).' })
            end
            send(res, status, result)
        end)
    end

    if req.method == 'POST' then
        req.setDataHandler(run)
    else
        run(nil)
    end
end)

if TOKEN == 'HIER_DEIN_GEHEIMES_TOKEN' or #TOKEN < 16 then
    print('^1[aurelia_bridge] WARNUNG: Kein Token gesetzt (config.lua oder "set aurelia_bridge_token" in secrets.cfg). Die API ist gesperrt.^0')
else
    print('[aurelia_bridge] bereit.')
end
