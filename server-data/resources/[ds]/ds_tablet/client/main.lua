-- Tablet (iPad): Sperrbildschirm, Home mit Apps/Ordnern/Widgets, Spieler-Apps und Job-Apps je nach Job.
-- Einstellungen und Home-Layout liegen je Charakter im Client (KVP).
local isOpen = false
local prop = nil
local ANIM = { dict = 'amb@code_human_in_bus_passenger_idles@female@tablet@base', clip = 'base' }

local standard = { hintergrund = 1, helligkeit = 100, groesse = 100, streamer = false, dunkel = true, home = false }

local function kvpKey()
    local cid = (exports.qbx_core:GetPlayerData() or {}).citizenid
    return ('ds_tablet:%s'):format(cid or 'x')
end

local function einstellungen()
    local ok, gespeichert = pcall(json.decode, GetResourceKvpString(kvpKey()) or '{}')
    local e = {}
    for k, v in pairs(standard) do e[k] = v end
    if ok and type(gespeichert) == 'table' then
        for k, v in pairs(gespeichert) do if standard[k] ~= nil then e[k] = v end end
    end
    return e
end

local function speichern(e) SetResourceKvp(kvpKey(), json.encode(e)) end

local function animStart()
    if cache.vehicle then return end
    lib.requestAnimDict(ANIM.dict)
    lib.requestModel(`prop_cs_tablet`)
    prop = CreateObject(`prop_cs_tablet`, 0.0, 0.0, 0.0, true, true, false)
    AttachEntityToEntity(prop, cache.ped, GetPedBoneIndex(cache.ped, 28422), -0.05, 0.0, 0.0, 0.0, 0.0, 0.0, true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(`prop_cs_tablet`)
    TaskPlayAnim(cache.ped, ANIM.dict, ANIM.clip, 3.0, 3.0, -1, 49, 0, false, false, false)
end

local function animStop()
    if prop and DoesEntityExist(prop) then DeleteEntity(prop) end
    prop = nil
    StopAnimTask(cache.ped, ANIM.dict, ANIM.clip, 2.0)
end

---Welche Job-Apps hat der Spieler gerade? (Job, Firma, Gang, Teamrecht)
local function jobApps(daten)
    local pd = exports.qbx_core:GetPlayerData() or {}
    local job, gang = pd.job or {}, pd.gang or {}
    local l = {}
    for _, a in ipairs(Config.JobApps) do
        local ja = false
        if a.jobs then ja = a.jobs[job.name] == true
        elseif a.jobTypen then ja = a.jobTypen[job.type] == true
        elseif a.art == 'firma' then
            local ok, m = pcall(function() return exports.ds_firmen:Meine() end)
            ja = ok and m ~= nil and m.firmen ~= nil and #m.firmen > 0
        elseif a.art == 'crew' then ja = GetResourceState('ds_gangs') == 'started' and gang.name ~= nil and gang.name ~= 'none'
        elseif a.art == 'admin' then ja = daten and daten.admin == true end
        if ja then l[#l + 1] = { key = a.key, name = a.name, art = a.art, icon = a.icon } end
    end
    return l
end

local function close()
    if not isOpen then return end
    isOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    animStop()
end

local function open(app, opts)
    if isOpen and app then return SendNUIMessage({ action = 'app', app = app, opts = opts }) end
    if isOpen or not LocalPlayer.state.isLoggedIn or IsPauseMenuActive() or LocalPlayer.state.dead then return end
    local data = lib.callback.await('ds_tablet:server:getData', false)
    if not data then return end
    data.settings = einstellungen()
    data.jobApps = jobApps(data)
    data.zeit = { h = GetClockHours(), m = GetClockMinutes(), tag = GetClockDayOfMonth(), monat = GetClockMonth(), wochentag = GetClockDayOfWeek() }
    isOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', data = data, app = app, opts = opts })
    animStart()
    CreateThread(function()
        while isOpen do
            if LocalPlayer.state.dead or LocalPlayer.state.ds_cuffed then close() break end
            SendNUIMessage({ action = 'zeit', zeit = { h = GetClockHours(), m = GetClockMinutes() } })
            Wait(2000)
        end
    end)
end

local function refresh()
    local data = lib.callback.await('ds_tablet:server:getData', false)
    if data then
        data.settings = einstellungen()
        data.jobApps = jobApps(data)
        SendNUIMessage({ action = 'update', data = data })
    end
end

lib.addKeybind({
    name = 'ds_tablet',
    description = 'Tablet öffnen',
    defaultKey = Config.Key,
    onPressed = function()
        if isOpen then close() else open() end
    end,
})

RegisterCommand('tablet', function() open() end, false)
exports('Oeffnen', function(app, opts) open(app, opts) end)
exports('Schliessen', function() close() end)

---Dienst-App des eigenen Jobs öffnen (/diensttablet, ds_diensttablet:Oeffnen)
exports('OeffneDienst', function()
    for _, a in ipairs(jobApps()) do
        if a.art == 'dienst' then return open('job_' .. a.key) end
    end
    lib.notify({ title = 'Tablet', description = 'Dein Job hat keine Dienst-App.', type = 'error' })
end)

---------------------------------------------------------------------------
-- NUI-Callbacks
---------------------------------------------------------------------------

RegisterNUICallback('close', function(_, cb)
    close()
    cb(true)
end)

RegisterNUICallback('einstellungen', function(data, cb)
    local e = einstellungen()
    for k, v in pairs(type(data) == 'table' and data or {}) do
        if standard[k] ~= nil and (type(v) == type(standard[k]) or (k == 'home' and type(v) == 'table')) then e[k] = v end
    end
    e.groesse = math.max(70, math.min(130, math.floor(tonumber(e.groesse) or 100)))
    e.helligkeit = math.max(25, math.min(100, math.floor(tonumber(e.helligkeit) or 100)))
    speichern(e)
    cb(e)
end)

-- Job-Apps: bis zur eigenen Tablet-Oberfläche öffnen sie die bisherige Oberfläche der jeweiligen Resource
local EXTERN = {
    werkstatt = function() exports.ds_mechaniker:Oeffnen() end,
    mdt = function() exports.ds_mdt:Oeffnen({ revier = true }) end,
    crew = function() exports.ds_gangs:tablet() end,
    admin = function() ExecuteCommand('admintablet') end,
    karriere = function() TriggerEvent('ds_karriere:client:open') end,
    hud = function() ExecuteCommand('+hud_menu') end,
}
RegisterNUICallback('extern', function(data, cb)
    cb(true)
    local f = EXTERN[data and data.art]
    if not f then return end
    close()
    SetTimeout(150, function() pcall(f) end)
end)

-- Wetter für das Widget (Renewed-Weathersync: GlobalState)
RegisterNUICallback('wetter', function(_, cb)
    local w = GlobalState.weather or {}
    cb({ wetter = w.weather or 'CLEAR', vorhersage = GlobalState.ds_wettervorhersage or {}, h = GetClockHours(), monat = GetClockMonth() })
end)

-- Karte: Position und Wegpunkt an die eingebettete Karte, solange die App offen ist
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

AddEventHandler('onResourceStop', function(resource)
    if resource == cache.resource and isOpen then SetNuiFocus(false, false) animStop() end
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
