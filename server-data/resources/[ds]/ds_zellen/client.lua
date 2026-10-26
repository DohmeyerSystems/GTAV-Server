-- Zellen (Client): Einsperren am Gefesselten (ox_target), Restzeit oben im Bild, Ausbruchschutz, /zellen = Team-Menü.

local function notify(msg, kind) lib.notify({ title = 'Zelle', description = msg, type = kind or 'inform', duration = 7000 }) end
local function zellen() return GlobalState.ds_zellen or {} end
local function zelleVon(id)
    for _, z in ipairs(zellen()) do if z.id == id then return z end end
end

local function isCopOnDuty()
    local job = exports.qbx_core:GetPlayerData()?.job
    return job ~= nil and job.type == Config.JobType and job.onduty == true
end

local function serverIdOf(ped) return GetPlayerServerId(NetworkGetPlayerIndexFromPed(ped)) end
local function stateOf(ped) return Player(serverIdOf(ped)).state end

local function teleport(p)
    DoScreenFadeOut(400)
    while not IsScreenFadedOut() do Wait(0) end
    DetachEntity(cache.ped, true, false)
    RequestCollisionAtCoord(p.x, p.y, p.z)
    SetEntityCoords(cache.ped, p.x, p.y, p.z - 0.9, false, false, false, false)
    SetEntityHeading(cache.ped, p.w or 0.0)
    local t = GetGameTimer()
    while not HasCollisionLoadedAroundEntity(cache.ped) and GetGameTimer() - t < 4000 do Wait(0) end
    Wait(300)
    DoScreenFadeIn(500)
end

---------------------------------------------------------------------------
-- Polizei: einsperren / entlassen
---------------------------------------------------------------------------

local function zellenInDerNaehe()
    local c = GetEntityCoords(cache.ped)
    local l = {}
    for _, z in ipairs(zellen()) do
        local d = #(c - vec3(z.x, z.y, z.z))
        if d <= Config.Einweisung then l[#l + 1] = { z = z, d = d } end
    end
    table.sort(l, function(a, b) return a.d < b.d end)
    return l
end

local function einsperren(entity)
    local nah = zellenInDerNaehe()
    if #nah == 0 then return notify('Keine Zelle in der Nähe.', 'error') end
    local opts = {}
    for _, e in ipairs(nah) do opts[#opts + 1] = { value = e.z.id, label = ('%s (%d Platz/Plätze)'):format(e.z.name, e.z.plaetze or 1) } end
    -- Im MDT verhängte Zellenstrafe: Minuten und Grund stehen fest
    local strafe = lib.callback.await('ds_zellen:server:offen', false, serverIdOf(entity))
    local r = lib.inputDialog(strafe and 'In Zelle sperren (Strafe aus dem MDT)' or 'In Zelle sperren', {
        { type = 'select', label = 'Zelle', options = opts, default = opts[1].value, required = true, icon = 'door-closed' },
        { type = 'number', label = strafe and 'Minuten (laut Strafregister)' or ('Minuten (max. %d, länger: Inhaftieren)'):format(Config.MaxMinuten),
          min = 1, max = Config.MaxMinuten, required = true, icon = 'clock', default = strafe and strafe.haft or nil, disabled = strafe ~= nil },
        { type = 'input', label = 'Grund', required = true, min = 3, max = 200, icon = 'gavel', default = strafe and strafe.grund or nil, disabled = strafe ~= nil },
        { type = 'checkbox', label = 'Gegenstände abnehmen (Illegales → Asservatenkammer)', checked = true },
    })
    if not r then return end
    local ok, info = lib.callback.await('ds_zellen:server:einsperren', false, serverIdOf(entity), r[1], r[2], r[3], r[4] == true)
    if not ok then return notify(info or 'Nicht möglich.', 'error') end
    local text = 'Person eingesperrt.'
    if info and info.effekten and info.effekten > 0 then text = text .. (' %d Gegenstände verwahrt.'):format(info.effekten) end
    if info and info.fach then text = text .. (' Beschlagnahmtes (%d) liegt in Asservatenfach %d.'):format(info.beschlagnahmt, info.fach) end
    notify(text, 'success')
end

local function entlassen(entity)
    if lib.alertDialog({ header = 'Aus der Zelle entlassen?', content = 'Die Person bekommt ihre verwahrten Sachen zurück.', centered = true, cancel = true }) ~= 'confirm' then return end
    local ok = lib.callback.await('ds_zellen:server:entlassen', false, serverIdOf(entity))
    notify(ok and 'Entlassen.' or 'Nicht möglich.', ok and 'success' or 'error')
end

exports.ox_target:addGlobalPlayer({
    { name = 'ds_zellen_rein', icon = 'fa-solid fa-door-closed', label = 'In Zelle sperren', distance = 2.0,
      canInteract = function(e)
          local s = stateOf(e)
          return isCopOnDuty() and s.ds_cuffed == true and not s.ds_zelle and #zellenInDerNaehe() > 0
      end,
      onSelect = function(d) einsperren(d.entity) end },
    { name = 'ds_zellen_raus', icon = 'fa-solid fa-door-open', label = 'Aus der Zelle entlassen', distance = 3.0,
      canInteract = function(e) return isCopOnDuty() and stateOf(e).ds_zelle and true or false end,
      onSelect = function(d) entlassen(d.entity) end },
})

---------------------------------------------------------------------------
-- Häftling: Restzeit, Ausbruchschutz
---------------------------------------------------------------------------

local TEXT_PREFIX = 'Zelle · '
local laeuft = false

local function textAus()
    local offen, txt = lib.isTextUIOpen()
    if offen and txt and txt:sub(1, #TEXT_PREFIX) == TEXT_PREFIX then lib.hideTextUI() end
end

local function haftLoop()
    if laeuft then return end
    laeuft = true
    CreateThread(function()
        local zuletzt
        while LocalPlayer.state.ds_zelle do
            local h = LocalPlayer.state.ds_zelle
            local rest = math.max(0, (h.ende or 0) - GetCloudTimeAsInt())
            local txt = ('%s%02d:%02d'):format(TEXT_PREFIX, rest // 60, rest % 60)
            if txt ~= zuletzt then
                lib.showTextUI(txt, { position = 'top-center', icon = 'lock' })
                zuletzt = txt
            end
            local z = zelleVon(h.zelle)
            if z and not IsScreenFadingOut() and IsScreenFadedIn()
                and #(GetEntityCoords(cache.ped) - vec3(z.x, z.y, z.z)) > (z.radius or Config.Radius) then
                notify('Du kommst hier nicht raus.', 'error')
                teleport(z)
            end
            Wait(500)
        end
        textAus()
        laeuft = false
    end)
end

AddStateBagChangeHandler('ds_zelle', ('player:%s'):format(cache.serverId), function(_, _, value)
    if value then SetTimeout(0, haftLoop) end
end)

RegisterNetEvent('ds_zellen:client:rein', function(p)
    if GetInvokingResource() then return end
    teleport(p)
end)

RegisterNetEvent('ds_zellen:client:raus', function(aus)
    if GetInvokingResource() then return end
    textAus()
    if aus then teleport(aus) end
end)

CreateThread(function()
    while not LocalPlayer.state.isLoggedIn do Wait(1000) end
    if LocalPlayer.state.ds_zelle then haftLoop() end
end)

---------------------------------------------------------------------------
-- Team-Menü (/zellen)
---------------------------------------------------------------------------

local zeigen = nil -- markierte Zelle, solange das Menü offen ist
CreateThread(function()
    while true do
        if zeigen and lib.getOpenContextMenu() then
            local z = zeigen
            local r = (z.radius or Config.Radius) * 2
            DrawMarker(1, z.x, z.y, z.z - 0.95, 0, 0, 0, 0, 0, 0, r, r, 0.6, 239, 68, 68, 70, false, false, 2, false, nil, nil, false)
            DrawMarker(28, z.x, z.y, z.z, 0, 0, 0, 0, 0, 0, 0.3, 0.3, 0.3, 239, 68, 68, 170, false, false, 2, false, nil, nil, false)
            if z.aus then
                DrawMarker(28, z.aus.x, z.aus.y, z.aus.z, 0, 0, 0, 0, 0, 0, 0.3, 0.3, 0.3, 34, 197, 94, 170, false, false, 2, false, nil, nil, false)
                DrawLine(z.x, z.y, z.z, z.aus.x, z.aus.y, z.aus.z, 34, 197, 94, 200)
            end
            Wait(0)
        else
            zeigen = nil
            Wait(300)
        end
    end
end)

local function fmt(sek) return ('%d:%02d'):format(sek // 60, sek % 60) end

local adminMenue, zelleMenue, belegungMenue

local function aktion(name, id, d, weiter)
    local ok, msg, extra = lib.callback.await('ds_zellen:server:admin', false, name, id, d)
    notify(msg or (ok and 'Gespeichert.' or 'Nicht möglich.'), ok and 'success' or 'error')
    Wait(300) -- GlobalState braucht einen Moment
    if weiter then weiter(ok, extra) end
end

zelleMenue = function(id)
    local z = zelleVon(id)
    if not z then return adminMenue() end
    zeigen = z
    local dist = #(GetEntityCoords(cache.ped) - vec3(z.x, z.y, z.z))
    lib.registerContext({ id = 'ds_zellen_zelle', title = z.name, menu = 'ds_zellen_admin', options = {
        { title = ('%.0f m entfernt · %d Platz/Plätze · %.1f m Bewegungsraum'):format(dist, z.plaetze or 1, z.radius or Config.Radius),
          description = ('Ausgang: %s · Tür: %s'):format(z.aus and 'gesetzt' or 'fehlt', z.tuer and ('#' .. z.tuer) or 'keine'), icon = 'circle-info', disabled = true },
        { title = 'Platz hierher verschieben', description = 'Mitten in die Zelle stellen (rot markiert).', icon = 'crosshairs', onSelect = function()
            aktion('platz', id, nil, function() zelleMenue(id) end)
        end },
        { title = 'Ausgang hier setzen', description = 'Vor die Zellentür stellen, Blick vom Gitter weg (grün). Dorthin kommen Entlassene.', icon = 'door-open', onSelect = function()
            aktion('ausgang', id, nil, function() zelleMenue(id) end)
        end },
        { title = 'Tür verknüpfen (nächste ox_doorlock-Tür)', description = 'Wird beim Einsperren verriegelt. Tür vorher mit /doorlock anlegen, dann davor stellen.', icon = 'lock', onSelect = function()
            aktion('tuer', id, nil, function() zelleMenue(id) end)
        end },
        { title = 'Tür lösen', icon = 'lock-open', disabled = not z.tuer, onSelect = function()
            aktion('tuerWeg', id, nil, function() zelleMenue(id) end)
        end },
        { title = 'Größe und Plätze', icon = 'up-right-and-down-left-from-center', onSelect = function()
            local r = lib.inputDialog('Größe ' .. z.name, {
                { type = 'number', label = 'Bewegungsraum (Meter vom Platz)', default = z.radius or Config.Radius, min = 1, max = 8, precision = 1, step = 0.5 },
                { type = 'number', label = 'Plätze (Personen gleichzeitig)', default = z.plaetze or 1, min = 1, max = 8 },
            })
            if not r then return zelleMenue(id) end
            aktion('groesse', id, { radius = r[1], plaetze = r[2] }, function() zelleMenue(id) end)
        end },
        { title = 'Umbenennen', icon = 'pen', onSelect = function()
            local r = lib.inputDialog('Zelle umbenennen', { { type = 'input', label = 'Name', default = z.name, required = true, max = 40 } })
            if not r then return zelleMenue(id) end
            aktion('umbenennen', id, { name = r[1] }, function() zelleMenue(id) end)
        end },
        { title = 'Hinteleportieren', icon = 'person-walking-arrow-right', onSelect = function()
            SetEntityCoords(cache.ped, z.x, z.y, z.z - 0.9, false, false, false, false)
            zelleMenue(id)
        end },
        { title = 'Zelle löschen', icon = 'trash', iconColor = '#ef4444', onSelect = function()
            if lib.alertDialog({ header = 'Zelle löschen?', content = ('„%s“ wird gelöscht.'):format(z.name), centered = true, cancel = true }) ~= 'confirm' then return zelleMenue(id) end
            aktion('loeschen', id, nil, function() adminMenue() end)
        end },
    } })
    lib.showContext('ds_zellen_zelle')
end

belegungMenue = function()
    local liste = lib.callback.await('ds_zellen:server:belegung', false) or {}
    local opts = {}
    if #liste == 0 then opts[1] = { title = 'Niemand sitzt ein.', icon = 'circle-check', disabled = true } end
    for _, h in ipairs(liste) do
        opts[#opts + 1] = {
            title = ('%s · %s'):format(h.name, h.zelle),
            description = ('%s · noch %s%s · %s (%s)%s'):format(h.src and 'online' or 'ausgeloggt', fmt(h.rest), h.src and '' or ' (läuft erst beim Einloggen)', h.grund, h.beamter, h.fach and (' · Asservatenfach ' .. h.fach) or ''),
            icon = h.src and 'user-lock' or 'user-clock',
            onSelect = function()
                if lib.alertDialog({ header = 'Freilassen?', content = h.src and ('%s wird sofort entlassen und bekommt die Sachen zurück.'):format(h.name)
                    or ('%s ist ausgeloggt und wird beim nächsten Einloggen entlassen.'):format(h.name), centered = true, cancel = true }) ~= 'confirm' then return belegungMenue() end
                local ok
                if h.src then ok = lib.callback.await('ds_zellen:server:entlassen', false, h.src)
                else ok = lib.callback.await('ds_zellen:server:freilassenOffline', false, h.id) end
                notify(ok and 'Freigelassen.' or 'Nicht möglich.', ok and 'success' or 'error')
                belegungMenue()
            end,
        }
    end
    lib.registerContext({ id = 'ds_zellen_belegung', title = 'Belegung', menu = 'ds_zellen_admin', options = opts })
    lib.showContext('ds_zellen_belegung')
end

adminMenue = function()
    zeigen = nil
    local c = GetEntityCoords(cache.ped)
    local l = {}
    for _, z in ipairs(zellen()) do l[#l + 1] = { z = z, d = #(c - vec3(z.x, z.y, z.z)) } end
    table.sort(l, function(a, b) return a.d < b.d end)
    local opts = {
        { title = 'Neue Zelle hier', description = 'Mitten in die Zelle stellen. Danach Ausgang (vor der Tür) und ggf. Tür verknüpfen.', icon = 'plus', onSelect = function()
            local r = lib.inputDialog('Neue Zelle', {
                { type = 'input', label = 'Name', placeholder = 'z. B. MRPD Zelle 1', required = true, max = 40 },
                { type = 'number', label = 'Bewegungsraum (Meter vom Platz)', default = Config.Radius, min = 1, max = 8, precision = 1, step = 0.5 },
                { type = 'number', label = 'Plätze (Personen gleichzeitig)', default = 1, min = 1, max = 8 },
            })
            if not r then return adminMenue() end
            aktion('neu', nil, { name = r[1], radius = r[2], plaetze = r[3] }, function(ok, id)
                if ok and id then zelleMenue(id) else adminMenue() end
            end)
        end },
        { title = 'Belegung', description = 'Wer sitzt wo, Restzeit, freilassen', icon = 'users', arrow = true, onSelect = belegungMenue },
    }
    for _, e in ipairs(l) do
        opts[#opts + 1] = { title = e.z.name, description = ('%.0f m entfernt%s'):format(e.d, e.z.aus and '' or ' · Ausgang fehlt'),
            icon = 'door-closed', iconColor = not e.z.aus and '#f59e0b' or nil, arrow = true, onSelect = function() zelleMenue(e.z.id) end }
    end
    lib.registerContext({ id = 'ds_zellen_admin', title = 'Zellen', options = opts })
    lib.showContext('ds_zellen_admin')
end

RegisterNetEvent('ds_zellen:client:admin', function() adminMenue() end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    textAus()
end)
