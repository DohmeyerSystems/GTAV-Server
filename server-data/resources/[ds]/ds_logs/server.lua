local queue = {}
local recent = {} -- letzte Einträge für das Admin-Tablet (neueste zuerst)
local RECENT_MAX = 500
local blockedUntil = 0 -- GetGameTimer(), bis wann Discord uns ausbremst (HTTP 429)
local sending = false

local function truncate(text, max)
    text = tostring(text or '')
    if #text <= max then return text end
    return text:sub(1, max - 3) .. '...'
end

---Kurzbeschreibung eines Spielers für das Team: Charakter, Account, IDs
---@param src number
---@return string
local function playerInfo(src)
    src = tonumber(src)
    if not src or src == 0 then return 'Konsole' end
    local name = GetPlayerName(src)
    if not name then return ('[%d] (offline)'):format(src) end

    local lines = { ('**%s** [ID %d]'):format(name, src) }
    local player = GetResourceState('qbx_core') == 'started' and exports.qbx_core:GetPlayer(src)
    if player then
        local c = player.PlayerData.charinfo
        lines[#lines + 1] = ('Charakter: %s %s (%s)'):format(c.firstname, c.lastname, player.PlayerData.citizenid)
    end
    local discord = GetPlayerIdentifierByType(src, 'discord')
    if discord then lines[#lines + 1] = ('Discord: <@%s>'):format(discord:gsub('^discord:', '')) end
    local license = GetPlayerIdentifierByType(src, 'license2') or GetPlayerIdentifierByType(src, 'license')
    if license then lines[#lines + 1] = ('`%s`'):format(license) end
    return table.concat(lines, '\n')
end

exports('PlayerInfo', playerInfo)

local function flush()
    if sending or #queue == 0 or GetGameTimer() < blockedUntil then return end
    local webhook = GetConvar(Config.WebhookConvar, '')
    if webhook == '' then
        queue = {}
        return
    end

    local batch = {}
    for i = 1, math.min(10, #queue) do batch[i] = table.remove(queue, 1) end

    sending = true
    PerformHttpRequest(webhook, function(status, body)
        sending = false
        if status == 429 then
            -- Zurück in die Warteschlange und Discords Wartezeit einhalten
            for i = #batch, 1, -1 do table.insert(queue, 1, batch[i]) end
            local ok, data = pcall(json.decode, body or '')
            local retry = ok and type(data) == 'table' and tonumber(data.retry_after) or 5
            blockedUntil = GetGameTimer() + math.ceil(retry * 1000) + 250
        elseif status < 200 or status >= 300 then
            print(('^1[ds_logs] Discord-Webhook antwortet mit HTTP %s – Webhook-URL in secrets.cfg prüfen^7'):format(status))
        end
    end, 'POST', json.encode({
        username = Config.Username,
        embeds = batch,
        allowed_mentions = { parse = {} }, -- niemals @everyone/@here o. Ä. auslösen
    }), { ['Content-Type'] = 'application/json' })
end

CreateThread(function()
    while true do
        Wait(Config.FlushInterval)
        flush()
    end
end)

---Log-Eintrag schreiben.
---@param category string z. B. 'charakter', 'medizin' (siehe Config.Categories)
---@param message string Kurzer Text, was passiert ist
---@param opts? { source?: number, target?: number, fields?: { name: string, value: any, inline?: boolean }[] }
local function log(category, message, opts)
    opts = opts or {}
    local cat = Config.Categories[category] or { label = category, color = 9807270 }

    print(('[%s] %s'):format(cat.label, message))
    table.insert(recent, 1, {
        time = os.date('%d.%m. %H:%M:%S'), category = category, label = cat.label, message = message,
        source = opts.source and opts.source ~= 0 and GetPlayerName(opts.source) or nil,
        target = opts.target and GetPlayerName(opts.target) or nil,
        sourceLicense = opts.source and opts.source ~= 0 and GetPlayerIdentifierByType(opts.source, 'license') or nil,
        targetLicense = opts.target and GetPlayerIdentifierByType(opts.target, 'license') or nil,
    })
    if #recent > RECENT_MAX then table.remove(recent) end
    if Config.ConsoleOnly[category] or GetConvar(Config.WebhookConvar, '') == '' then return end

    local fields = {}
    if opts.source then fields[#fields + 1] = { name = 'Spieler', value = playerInfo(opts.source), inline = true } end
    if opts.target then fields[#fields + 1] = { name = 'Betroffen', value = playerInfo(opts.target), inline = true } end
    for _, f in ipairs(opts.fields or {}) do
        if #fields >= 25 then break end
        fields[#fields + 1] = { name = truncate(f.name, 256), value = truncate(f.value ~= nil and f.value or '-', 1024), inline = f.inline == true }
    end
    for _, f in ipairs(fields) do f.value = truncate(f.value, 1024) end

    queue[#queue + 1] = {
        title = cat.label,
        description = truncate(message, 4000),
        color = cat.color,
        fields = fields,
        timestamp = os.date('!%Y-%m-%dT%H:%M:%SZ'),
        footer = { text = GetConvar('ds:servername', GetConvar('sv_projectName', 'FiveM')) },
    }

    -- Schutz gegen Speicherüberlauf, falls Discord lange nicht erreichbar ist
    if #queue > 500 then table.remove(queue, 1) end
end

exports('Log', log)

---Letzte Log-Einträge (für ds_admin)
---@param license? string nur Einträge, an denen dieser Account beteiligt war
exports('GetRecent', function(limit, category, license)
    local list = {}
    for _, entry in ipairs(recent) do
        if (not category or category == '' or entry.category == category)
            and (not license or entry.sourceLicense == license or entry.targetLicense == license) then
            list[#list + 1] = entry
            if #list >= (limit or 100) then break end
        end
    end
    return list, Config.Categories
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    flush() -- letzte Einträge noch versuchen
end)

CreateThread(function()
    if GetConvar(Config.WebhookConvar, '') == '' then
        print('^3[ds_logs] Kein Discord-Webhook gesetzt (set ds_logs:webhook "..." in secrets.cfg) – logge nur in die Konsole.^7')
    end
end)
