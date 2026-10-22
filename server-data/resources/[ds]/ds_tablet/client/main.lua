local isOpen = false

local SETTINGS_KEY = 'ds_tablet:settings'
local defaultSettings = { streamerMode = false, scale = 100, accent = '#7c5cff' }

local function loadSettings()
    local ok, saved = pcall(json.decode, GetResourceKvpString(SETTINGS_KEY) or '{}')
    local settings = {}
    for k, v in pairs(defaultSettings) do settings[k] = v end
    if ok and type(saved) == 'table' then
        for k, v in pairs(saved) do
            if defaultSettings[k] ~= nil and type(v) == type(defaultSettings[k]) then settings[k] = v end
        end
    end
    return settings
end

local function close()
    if not isOpen then return end
    isOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

local function open()
    if isOpen or not LocalPlayer.state.isLoggedIn or IsPauseMenuActive() then return end
    local data = lib.callback.await('ds_tablet:server:getData', false)
    if not data then return end
    data.settings = loadSettings()
    isOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', data = data })
end

local function refresh()
    local data = lib.callback.await('ds_tablet:server:getData', false)
    if data then
        data.settings = loadSettings()
        SendNUIMessage({ action = 'update', data = data })
    end
end

lib.addKeybind({
    name = 'ds_tablet',
    description = 'Spieler-Tablet öffnen',
    defaultKey = Config.Key,
    onPressed = function()
        if isOpen then close() else open() end
    end,
})

RegisterCommand('tablet', function() open() end, false)

---------------------------------------------------------------------------
-- NUI-Callbacks
---------------------------------------------------------------------------

RegisterNUICallback('close', function(_, cb)
    close()
    cb(true)
end)

-- Karte: Position und Wegpunkt an die eingebettete Karte, solange der Reiter offen ist
local karteAn = false
RegisterNUICallback('karte', function(data, cb)
    cb(true)
    if data.an and not karteAn then
        karteAn = true
        CreateThread(function()
            while karteAn and isOpen do
                local c = GetEntityCoords(cache.ped)
                local blip = GetFirstBlipInfoId(8)
                local w = DoesBlipExist(blip) and GetBlipInfoIdCoord(blip) or nil
                SendNUIMessage({ action = 'karte', x = c.x, y = c.y, h = GetEntityHeading(cache.ped), wx = w and w.x, wy = w and w.y })
                Wait(500)
            end
            karteAn = false
        end)
    elseif not data.an then
        karteAn = false
    end
end)

RegisterNUICallback('karteWegpunkt', function(data, cb)
    cb(true)
    local x, y = tonumber(data.x), tonumber(data.y)
    if data.plz and GetResourceState('ds_karte') == 'started' then
        local m = exports.ds_karte:PlzMitte(data.plz)
        if m then x, y = m.x, m.y end
    end
    if x and y then
        SetNewWaypoint(x, y)
        lib.notify({ title = 'Karte', description = 'Wegpunkt gesetzt.', type = 'success' })
    end
end)

RegisterNUICallback('refresh', function(_, cb)
    refresh()
    cb(true)
end)

RegisterNUICallback('payBill', function(data, cb)
    if GetResourceState('ds_billing') ~= 'started' then return cb({ ok = false, error = 'Rechnungssystem nicht aktiv.' }) end
    local ok, err = lib.callback.await('ds_billing:server:pay', false, data.id)
    cb({ ok = ok, error = err })
    if ok then refresh() end
end)

RegisterNUICallback('sendReport', function(data, cb)
    local ok, info = lib.callback.await('ds_tablet:server:sendReport', false, { category = data.category, text = data.text })
    cb({ ok = ok, error = not ok and info or nil, staffOnline = ok and info or nil })
    if ok then refresh() end
end)

RegisterNUICallback('saveSettings', function(data, cb)
    local settings = loadSettings()
    for k, v in pairs(data or {}) do
        if defaultSettings[k] ~= nil and type(v) == type(defaultSettings[k]) then settings[k] = v end
    end
    settings.scale = math.max(70, math.min(130, math.floor(settings.scale)))
    SetResourceKvp(SETTINGS_KEY, json.encode(settings))
    cb(settings)
end)

RegisterNUICallback('openKarriere', function(_, cb)
    close()
    cb(true)
    TriggerEvent('ds_karriere:client:open')
end)

RegisterNUICallback('openHudSettings', function(_, cb)
    close()
    cb(true)
    ExecuteCommand('+hud_menu') -- Keybind-Befehl von qbx_hud
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == cache.resource and isOpen then SetNuiFocus(false, false) end
end)

RegisterNetEvent('qbx_core:client:playerLoggedOut', close)

---------------------------------------------------------------------------
-- Support im Tablet (Spieler)
---------------------------------------------------------------------------

RegisterNUICallback('getReportThread', function(data, cb)
    cb(lib.callback.await('ds_tablet:server:getReportThread', false, data.id) or false)
end)

RegisterNUICallback('replyReport', function(data, cb)
    local ok, err = lib.callback.await('ds_tablet:server:replyReport', false, data.id, data.text)
    cb({ ok = ok, error = err })
end)

---------------------------------------------------------------------------
-- Team: /reports und /reportstats (ox_lib-Menüs, kein Tablet nötig)
---------------------------------------------------------------------------

local openReports

local function staffAction(id, action, text)
    local ok = lib.callback.await('ds_tablet:server:updateReport', false, id, action, text)
    lib.notify({ title = 'Support', description = ok and 'Erledigt.' or 'Nicht möglich (Spieler offline oder Anfrage geschlossen?)', type = ok and 'success' or 'error' })
    return ok
end

local function askText(title, label)
    local input = lib.inputDialog(title, {
        { type = 'textarea', label = label, required = true, min = 2, max = Config.Report.maxLength, autosize = true },
    })
    return input and input[1]
end

local function openReportDetail(id)
    local r = lib.callback.await('ds_tablet:server:getReportDetail', false, id)
    if not r then return openReports() end

    local options = {
        {
            title = ('%s · %s'):format(r.kategorie, r.status),
            description = ('%s%s · %s\n\n%s'):format(r.spieler, r.source and (' [ID ' .. r.source .. ']') or ' (offline)', r.datum, r.text),
            icon = 'circle-info',
            readOnly = true,
        },
    }

    for _, m in ipairs(r.messages or {}) do
        local internal = m.intern == 1 or m.intern == true
        options[#options + 1] = {
            title = ('%s%s · %s'):format(internal and '🔒 Notiz – ' or '', m.autor, m.datum),
            description = m.text,
            icon = m.autor_typ == 'team' and (internal and 'note-sticky' or 'headset') or 'user',
            iconColor = internal and '#f59e0b' or (m.autor_typ == 'team' and '#3b82f6' or nil),
            readOnly = true,
        }
    end

    local actions = {
        { title = 'Übernehmen', icon = 'hand', action = 'uebernehmen' },
        { title = 'Antworten (Spieler sieht es)', icon = 'reply', action = 'antworten', ask = 'Antwort an den Spieler' },
        { title = 'Interne Notiz (nur Team)', icon = 'note-sticky', action = 'notiz', ask = 'Interne Notiz' },
        { title = 'Zum Spieler teleportieren', icon = 'location-arrow', action = 'teleport', needsOnline = true },
        { title = 'Spieler zu mir holen', icon = 'person-walking-arrow-loop-left', action = 'holen', needsOnline = true },
        { title = 'Als erledigt markieren', icon = 'check', action = 'erledigt' },
    }
    for _, a in ipairs(actions) do
        options[#options + 1] = {
            title = a.title,
            icon = a.icon,
            disabled = (a.needsOnline and not r.source) or (r.status == 'erledigt' and not a.needsOnline),
            onSelect = function()
                local text
                if a.ask then
                    text = askText(('#%d – %s'):format(id, a.title), a.ask)
                    if not text then return openReportDetail(id) end
                end
                staffAction(id, a.action, text)
                if a.action == 'erledigt' then openReports() elseif not a.needsOnline then openReportDetail(id) end
            end,
        }
    end

    lib.registerContext({ id = 'ds_tablet_report', title = ('Anfrage #%d'):format(id), menu = 'ds_tablet_reports', options = options })
    lib.showContext('ds_tablet_report')
end

openReports = function()
    local reports = lib.callback.await('ds_tablet:server:getOpenReports', false)
    if not reports then return end

    local options = {}
    for _, r in ipairs(reports) do
        options[#options + 1] = {
            title = ('#%d · %s · %s'):format(r.id, r.kategorie, r.status),
            description = ('%s%s\n%s'):format(r.spieler, r.source and (' [ID ' .. r.source .. ']') or ' (offline)', r.text),
            metadata = {
                { label = 'Erstellt', value = r.datum },
                { label = 'Bearbeiter', value = r.bearbeiter or '-' },
                { label = 'Nachrichten', value = r.nachrichten or 0 },
            },
            icon = r.status == 'offen' and 'circle-exclamation' or 'life-ring',
            iconColor = r.status == 'offen' and '#ef4444' or '#f59e0b',
            arrow = true,
            onSelect = function() openReportDetail(r.id) end,
        }
    end
    if #options == 0 then options[1] = { title = 'Keine offenen Anfragen', icon = 'check', disabled = true } end

    lib.registerContext({ id = 'ds_tablet_reports', title = ('Support-Anfragen (%d offen)'):format(#reports), options = options })
    lib.showContext('ds_tablet_reports')
end

RegisterNetEvent('ds_tablet:client:openReports', function()
    if GetInvokingResource() then return end
    openReports()
end)

RegisterNetEvent('ds_tablet:client:showStats', function(rows, open)
    if GetInvokingResource() then return end
    local options = { { title = ('Aktuell offen: %d'):format(open or 0), icon = 'inbox', readOnly = true } }
    for i, r in ipairs(rows or {}) do
        options[#options + 1] = {
            title = ('%d. %s'):format(i, r.bearbeiter),
            description = ('7 Tage: %d · 30 Tage: %d · gesamt: %d'):format(r.tage7 or 0, r.tage30 or 0, r.gesamt or 0),
            metadata = { { label = 'Ø Bearbeitungszeit', value = r.minuten and (r.minuten .. ' min') or '-' } },
            icon = 'chart-simple',
            readOnly = true,
        }
    end
    lib.registerContext({ id = 'ds_tablet_stats', title = 'Support-Statistik (erledigte Anfragen)', options = options })
    lib.showContext('ds_tablet_stats')
end)
