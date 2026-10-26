-- Aufzüge (Client): [E] an einer Etage → Etagenliste → Abblenden, Fahrgeräusch, Ankunft. /aufzug = Team-Menü.

local function notify(msg, kind) lib.notify({ title = 'Aufzug', description = msg, type = kind or 'inform' }) end
local function liste() return GlobalState.ds_aufzuege or {} end

local punkte = {}
local nah = nil -- { a, e } Etage, an der der Spieler gerade steht
local faehrt = false

local function textAus()
    local offen, txt = lib.isTextUIOpen()
    if offen and txt == '[E] Aufzug' then lib.hideTextUI() end
end

---------------------------------------------------------------------------
-- Fahren
---------------------------------------------------------------------------

local function fahren(a, von, nach)
    if faehrt then return end
    local ok, ziel = lib.callback.await('ds_aufzug:server:fahren', false, a, von, nach)
    if not ok then return notify(ziel or 'Der Aufzug reagiert nicht.', 'error') end
    faehrt = true
    textAus()
    PlaySoundFrontend(-1, 'CLOSED', 'MP_PROPERTIES_ELEVATOR_DOORS', true)
    DoScreenFadeOut(500)
    while not IsScreenFadedOut() do Wait(0) end
    FreezeEntityPosition(cache.ped, true)
    RequestCollisionAtCoord(ziel.x, ziel.y, ziel.z)
    SetEntityCoords(cache.ped, ziel.x, ziel.y, ziel.z - 0.9, false, false, false, false)
    SetEntityHeading(cache.ped, ziel.w or 0.0)
    local t = GetGameTimer()
    while not HasCollisionLoadedAroundEntity(cache.ped) and GetGameTimer() - t < 5000 do Wait(0) end
    Wait(math.max(0, Config.Fahrzeit - (GetGameTimer() - t)))
    FreezeEntityPosition(cache.ped, false)
    PlaySoundFrontend(-1, 'OPENED', 'MP_PROPERTIES_ELEVATOR_DOORS', true)
    DoScreenFadeIn(600)
    faehrt = false
end

local function etagenMenue(a, von)
    local auf = liste()[a]
    if not auf then return end
    local darf = lib.callback.await('ds_aufzug:server:zugang', false, a) or {}
    local opts = {}
    for i = #auf.etagen, 1, -1 do -- oben zuerst, wie an einer echten Tafel
        local e = auf.etagen[i]
        local hier = i == von
        opts[#opts + 1] = {
            title = e.name, icon = hier and 'location-dot' or (darf[i] and 'circle-chevron-right' or 'lock'),
            description = hier and 'Du bist hier' or (not darf[i] and 'Nur mit Berechtigung' or nil),
            disabled = hier or not darf[i],
            onSelect = function() fahren(a, von, i) end,
        }
    end
    lib.registerContext({ id = 'ds_aufzug_etagen', title = auf.name, options = opts })
    lib.showContext('ds_aufzug_etagen')
end

---------------------------------------------------------------------------
-- Haltepunkte
---------------------------------------------------------------------------

local function bauen()
    for _, p in ipairs(punkte) do p:remove() end
    punkte = {}
    nah = nil
    textAus()
    for a, auf in ipairs(liste()) do
        if #auf.etagen > 1 then
            for e, etage in ipairs(auf.etagen) do
                punkte[#punkte + 1] = lib.points.new({
                    coords = vec3(etage.x, etage.y, etage.z), distance = Config.Reichweite, a = a, e = e,
                    onEnter = function(self)
                        nah = { a = self.a, e = self.e }
                        if not cache.vehicle then lib.showTextUI('[E] Aufzug', { icon = 'elevator' }) end
                    end,
                    onExit = function(self)
                        if nah and nah.a == self.a and nah.e == self.e then nah = nil; textAus() end
                    end,
                })
            end
        end
    end
end

lib.addKeybind({
    name = 'ds_aufzug', description = 'Aufzug benutzen', defaultKey = 'E',
    onPressed = function()
        if not nah or faehrt or cache.vehicle or lib.getOpenContextMenu() then return end
        etagenMenue(nah.a, nah.e)
    end,
})

CreateThread(function()
    while not LocalPlayer.state.isLoggedIn do Wait(1000) end
    bauen()
end)
AddStateBagChangeHandler('ds_aufzuege', 'global', function() SetTimeout(200, bauen) end)

---------------------------------------------------------------------------
-- Team-Menü (/aufzug)
---------------------------------------------------------------------------

local zeigen = nil -- markierte Etage, solange das Menü offen ist
CreateThread(function()
    while true do
        if zeigen and lib.getOpenContextMenu() then
            local p = zeigen
            DrawMarker(28, p.x, p.y, p.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.35, 0.35, 0.35, 59, 130, 246, 160, false, false, 2, false, nil, nil, false)
            local r = math.rad(p.w or 0.0)
            DrawLine(p.x, p.y, p.z, p.x - math.sin(r) * 1.2, p.y + math.cos(r) * 1.2, p.z, 59, 130, 246, 255)
            Wait(0)
        else
            zeigen = nil
            Wait(300)
        end
    end
end)

local adminMenue, aufzugMenue, etageMenue

local function aktion(name, a, d, weiter)
    local ok, msg, extra = lib.callback.await('ds_aufzug:server:admin', false, name, a, d)
    notify(msg or (ok and 'Gespeichert.' or 'Nicht möglich.'), ok and 'success' or 'error')
    -- GlobalState braucht einen Moment, bis die Änderung hier ankommt
    Wait(300)
    if weiter then weiter(ok, extra) end
end

local function zugangText(e)
    if not e.jobs or not next(e.jobs) then return 'alle' end
    local t = {}
    for job, rang in pairs(e.jobs) do t[#t + 1] = rang > 0 and ('%s ab Rang %d'):format(job, rang) or job end
    table.sort(t)
    return table.concat(t, ', ') .. (e.dienst and ' (im Dienst)' or '')
end

etageMenue = function(a, i)
    local auf = liste()[a]
    local e = auf and auf.etagen[i]
    if not e then return aufzugMenue(a) end
    zeigen = e
    local dist = #(GetEntityCoords(cache.ped) - vec3(e.x, e.y, e.z))
    lib.registerContext({ id = 'ds_aufzug_etage', title = ('%s · %s'):format(auf.name, e.name), menu = 'ds_aufzug_aufzug', options = {
        { title = ('Etage %d von %d · %.0f m entfernt'):format(i, #auf.etagen, dist), description = 'Zugang: ' .. zugangText(e), icon = 'circle-info', disabled = true },
        { title = 'Haltepunkt hierher verschieben', description = 'Vor die Aufzugstür stellen, Blick vom Aufzug weg.', icon = 'crosshairs', onSelect = function()
            aktion('verschieben', a, { i = i }, function() etageMenue(a, i) end)
        end },
        { title = 'Umbenennen', icon = 'pen', onSelect = function()
            local r = lib.inputDialog('Etage umbenennen', { { type = 'input', label = 'Name', default = e.name, required = true, max = 40 } })
            if not r then return etageMenue(a, i) end
            aktion('umbenennen', a, { i = i, name = r[1] }, function() etageMenue(a, i) end)
        end },
        { title = 'Zugang', description = 'Leer = alle dürfen hin', icon = 'lock', onSelect = function()
            local jobs = {}
            for job, rang in pairs(e.jobs or {}) do jobs[#jobs + 1] = rang > 0 and ('%s:%d'):format(job, rang) or job end
            local r = lib.inputDialog('Zugang ' .. e.name, {
                { type = 'input', label = 'Jobs (mit Mindestrang)', description = 'z. B. police, ambulance:2', default = table.concat(jobs, ', ') },
                { type = 'checkbox', label = 'Nur im Dienst', checked = e.dienst == true },
            })
            if not r then return etageMenue(a, i) end
            aktion('zugang', a, { i = i, jobs = r[1], dienst = r[2] == true }, function() etageMenue(a, i) end)
        end },
        { title = 'Eine Etage höher', icon = 'arrow-up', disabled = i >= #auf.etagen, onSelect = function()
            aktion('sortieren', a, { i = i, richtung = 1 }, function() etageMenue(a, i + 1) end)
        end },
        { title = 'Eine Etage tiefer', icon = 'arrow-down', disabled = i <= 1, onSelect = function()
            aktion('sortieren', a, { i = i, richtung = -1 }, function() etageMenue(a, i - 1) end)
        end },
        { title = 'Hinteleportieren', icon = 'person-walking-arrow-right', onSelect = function()
            SetEntityCoords(cache.ped, e.x, e.y, e.z - 0.9, false, false, false, false)
            SetEntityHeading(cache.ped, e.w or 0.0)
            etageMenue(a, i)
        end },
        { title = 'Etage löschen', icon = 'trash', iconColor = '#ef4444', onSelect = function()
            if lib.alertDialog({ header = 'Etage löschen?', content = ('„%s“ wird aus „%s“ entfernt.'):format(e.name, auf.name), centered = true, cancel = true }) ~= 'confirm' then return etageMenue(a, i) end
            aktion('etageLoeschen', a, { i = i }, function() aufzugMenue(a) end)
        end },
    } })
    lib.showContext('ds_aufzug_etage')
end

aufzugMenue = function(a)
    local auf = liste()[a]
    if not auf then return adminMenue() end
    zeigen = nil
    local hierPos = GetEntityCoords(cache.ped)
    local opts = {
        { title = 'Etage hier hinzufügen', description = 'Vor die Aufzugstür dieser Etage stellen, Blick vom Aufzug weg.', icon = 'plus', onSelect = function()
            local r = lib.inputDialog('Neue Etage in ' .. auf.name, {
                { type = 'input', label = 'Name', placeholder = 'z. B. 2. OG, Dach, Tiefgarage', required = true, max = 40 },
                { type = 'number', label = 'Position (1 = unterste)', default = #auf.etagen + 1, min = 1, max = #auf.etagen + 1 },
            })
            if not r then return aufzugMenue(a) end
            aktion('etage', a, { etage = r[1], position = r[2] }, function() aufzugMenue(a) end)
        end },
    }
    for i = #auf.etagen, 1, -1 do
        local e = auf.etagen[i]
        opts[#opts + 1] = { title = ('%d · %s'):format(i, e.name), description = ('%.0f m · Zugang: %s'):format(#(hierPos - vec3(e.x, e.y, e.z)), zugangText(e)),
            icon = e.jobs and 'lock' or 'layer-group', arrow = true, onSelect = function() etageMenue(a, i) end }
    end
    opts[#opts + 1] = { title = 'Aufzug umbenennen', icon = 'pen', onSelect = function()
        local r = lib.inputDialog('Aufzug umbenennen', { { type = 'input', label = 'Name', default = auf.name, required = true, max = 40 } })
        if not r then return aufzugMenue(a) end
        aktion('umbenennen', a, { name = r[1] }, function() aufzugMenue(a) end)
    end }
    opts[#opts + 1] = { title = 'Aufzug löschen', icon = 'trash', iconColor = '#ef4444', onSelect = function()
        if lib.alertDialog({ header = 'Aufzug löschen?', content = ('„%s“ mit allen %d Etagen wird gelöscht.'):format(auf.name, #auf.etagen), centered = true, cancel = true }) ~= 'confirm' then return aufzugMenue(a) end
        local ok = lib.callback.await('ds_aufzug:server:aufzugLoeschen', false, a)
        notify(ok and 'Aufzug gelöscht.' or 'Nicht möglich.', ok and 'success' or 'error')
        Wait(300)
        adminMenue()
    end }
    if #auf.etagen < 2 then
        table.insert(opts, 1, { title = 'Noch nur eine Etage', description = 'Spieler sehen den Aufzug erst ab zwei Etagen.', icon = 'triangle-exclamation', disabled = true })
    end
    lib.registerContext({ id = 'ds_aufzug_aufzug', title = auf.name, menu = 'ds_aufzug_admin', options = opts })
    lib.showContext('ds_aufzug_aufzug')
end

adminMenue = function()
    zeigen = nil
    local hierPos = GetEntityCoords(cache.ped)
    local eintraege = {}
    for a, auf in ipairs(liste()) do
        local naechste = math.huge
        for _, e in ipairs(auf.etagen) do naechste = math.min(naechste, #(hierPos - vec3(e.x, e.y, e.z))) end
        eintraege[#eintraege + 1] = { a = a, auf = auf, dist = naechste }
    end
    table.sort(eintraege, function(x, y) return x.dist < y.dist end)
    local opts = {
        { title = 'Neuer Aufzug hier', description = 'Vor die Aufzugstür der ersten Etage stellen, Blick vom Aufzug weg.', icon = 'plus', onSelect = function()
            local r = lib.inputDialog('Neuer Aufzug', {
                { type = 'input', label = 'Name des Aufzugs', placeholder = 'z. B. Rathaus Nord', required = true, max = 40 },
                { type = 'input', label = 'Name dieser Etage', default = 'Erdgeschoss', required = true, max = 40 },
            })
            if not r then return adminMenue() end
            aktion('neu', nil, { name = r[1], etage = r[2] }, function(ok, a)
                if ok and a then aufzugMenue(a) else adminMenue() end
            end)
        end },
    }
    for _, x in ipairs(eintraege) do
        opts[#opts + 1] = { title = x.auf.name, description = ('%d Etagen · %.0f m entfernt'):format(#x.auf.etagen, x.dist),
            icon = 'elevator', arrow = true, onSelect = function() aufzugMenue(x.a) end }
    end
    lib.registerContext({ id = 'ds_aufzug_admin', title = 'Aufzüge', options = opts })
    lib.showContext('ds_aufzug_admin')
end

RegisterNetEvent('ds_aufzug:client:admin', function() adminMenue() end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    textAus()
    if faehrt then FreezeEntityPosition(cache.ped, false); DoScreenFadeIn(0) end
end)
