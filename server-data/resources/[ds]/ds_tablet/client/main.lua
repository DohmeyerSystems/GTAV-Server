local isOpen = false

local SETTINGS_KEY = 'ds_tablet:settings'
local defaultSettings = { streamerMode = false, scale = 100, accent = '#3b82f6' }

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
-- Team: /reports (ox_lib-Menü, kein Tablet nötig)
---------------------------------------------------------------------------

local function openReports()
    local reports = lib.callback.await('ds_tablet:server:getOpenReports', false)
    if not reports then return end

    local options = {}
    for _, r in ipairs(reports) do
        options[#options + 1] = {
            title = ('#%d · %s · %s'):format(r.id, r.kategorie, r.status),
            description = ('%s%s\n%s'):format(r.spieler, r.source and (' [ID ' .. r.source .. ']') or ' (offline)', r.text),
            metadata = { { label = 'Erstellt', value = r.datum }, { label = 'Bearbeiter', value = r.bearbeiter or '-' } },
            icon = 'life-ring',
            arrow = true,
            onSelect = function()
                local function act(action)
                    local ok = lib.callback.await('ds_tablet:server:updateReport', false, r.id, action)
                    lib.notify({ title = 'Support', description = ok and 'Erledigt.' or 'Nicht möglich (Spieler offline?)', type = ok and 'success' or 'error' })
                    if action ~= 'teleport' then openReports() end
                end
                lib.registerContext({
                    id = 'ds_tablet_report',
                    title = ('Anfrage #%d'):format(r.id),
                    menu = 'ds_tablet_reports',
                    options = {
                        { title = 'Übernehmen', icon = 'hand', onSelect = function() act('uebernehmen') end },
                        { title = 'Zum Spieler teleportieren', icon = 'location-arrow', disabled = not r.source, onSelect = function() act('teleport') end },
                        { title = 'Als erledigt markieren', icon = 'check', onSelect = function() act('erledigt') end },
                    },
                })
                lib.showContext('ds_tablet_report')
            end,
        }
    end
    if #options == 0 then options[1] = { title = 'Keine offenen Anfragen', icon = 'check', disabled = true } end

    lib.registerContext({ id = 'ds_tablet_reports', title = 'Support-Anfragen', options = options })
    lib.showContext('ds_tablet_reports')
end

RegisterNetEvent('ds_tablet:client:openReports', function()
    if GetInvokingResource() then return end
    openReports()
end)
