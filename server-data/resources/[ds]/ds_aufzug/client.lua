-- Aufzüge (Client): Bedienfeld an der Etage (rufen, einsteigen) und in der Kabine (Etage wählen, Türen, aussteigen).
-- Fahrgäste warten unsichtbar im Schacht unter dem Gebäude und hören sich dort gegenseitig. /aufzug = Team-Menü.

local function notify(msg, kind) lib.notify({ title = 'Aufzug', description = msg, type = kind or 'inform' }) end
local function liste() return GlobalState.ds_aufzuege or {} end
local function suchen(id) for _, a in ipairs(liste()) do if a.id == id then return a end end end

local punkte = {}
local nah = nil      -- { id, i } Etage, an der der Spieler steht
local feld = nil     -- offenes Bedienfeld { id, i, modus = 'halle'|'kabine' }
local drin = nil     -- { id } Fahrgast in einer Kabine
local verwaltenMenue

local function textAus()
    local offen, txt = lib.isTextUIOpen()
    if offen and txt == '[E] Aufzug' then lib.hideTextUI() end
end

local function ui(d) SendNUIMessage(d) end

---------------------------------------------------------------------------
-- Bedienfeld
---------------------------------------------------------------------------

local function feldZu()
    if not feld then return end
    local f = feld
    feld = nil
    SetNuiFocus(false, false)
    SetNuiFocusKeepInput(false)
    ui({ aktion = 'schliessen' })
    if f.modus == 'halle' then lib.callback('ds_aufzug:server:schliessen', false, function() end, f.id) end
end

local function steuerung()
    CreateThread(function()
        while feld do
            for _, c in ipairs({ 1, 2, 24, 25, 37, 44, 140, 141, 142, 257, 263, 106, 199, 200 }) do DisableControlAction(0, c, true) end
            if feld.modus == 'kabine' then
                for _, c in ipairs({ 21, 22, 23, 30, 31, 32, 33, 34, 35, 36 }) do DisableControlAction(0, c, true) end
            elseif IsDisabledControlJustPressed(0, 200) or IsDisabledControlJustPressed(0, 199) then
                feldZu()
            elseif nah == nil or nah.id ~= feld.id or nah.i ~= feld.i then
                feldZu() -- weggegangen
            end
            Wait(0)
        end
    end)
end

local function feldAuf(id, i, modus, daten)
    local a = suchen(id)
    if not a then return end
    feld = { id = id, i = i, modus = modus }
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(true) -- sprechen (Push-to-Talk) bleibt möglich
    ui({ aktion = 'oeffnen', modus = modus, hier = i, aufzug = { name = a.name, etagen = a.etagen }, zugang = daten.zugang,
        verwalten = daten.verwalten, zustand = daten.zustand, takt = { proEtage = Config.ProEtage * 1000, schliessen = Config.TuerSchliessen * 1000 } })
    steuerung()
end

local function halleOeffnen(id, i)
    local d = lib.callback.await('ds_aufzug:server:bedienfeld', false, id, i)
    if not d then return notify('Der Aufzug reagiert nicht.', 'error') end
    textAus()
    feldAuf(id, i, 'halle', d)
end

---------------------------------------------------------------------------
-- Einsteigen / Aussteigen
---------------------------------------------------------------------------

local function verstecken(an)
    SetEntityVisible(cache.ped, not an, false)
    SetEntityCollision(cache.ped, not an, not an)
    FreezeEntityPosition(cache.ped, an)
    SetEntityInvincible(cache.ped, an)
end

local function einsteigen()
    if not feld or feld.modus ~= 'halle' or drin then return end
    local id, i = feld.id, feld.i
    local ok, d = lib.callback.await('ds_aufzug:server:einsteigen', false, id, i)
    if not ok then return notify(d or 'Einsteigen nicht möglich.', 'error') end
    feld.modus = 'kabine'
    local a0 = suchen(id)
    local e0 = a0 and a0.etagen[i]
    drin = { id = id, ein = i, zurueck = e0 and { x = e0.x, y = e0.y, z = e0.z } }
    DoScreenFadeOut(450)
    while not IsScreenFadedOut() do Wait(0) end
    verstecken(true)
    SetEntityCoords(cache.ped, d.schacht.x, d.schacht.y, d.schacht.z, false, false, false, false)
    local a = suchen(id)
    ui({ aktion = 'kabine', zugang = d.zugang, aufzug = a and { name = a.name, etagen = a.etagen } })
end

RegisterNetEvent('ds_aufzug:client:aussteigen', function(ziel)
    if not drin then return end
    drin = nil
    if feld then feld.modus = 'halle' end
    feldZu()
    if not IsScreenFadedOut() then DoScreenFadeOut(200) Wait(250) end
    RequestCollisionAtCoord(ziel.x, ziel.y, ziel.z)
    SetEntityCoords(cache.ped, ziel.x, ziel.y, ziel.z - 0.9, false, false, false, false)
    SetEntityHeading(cache.ped, ziel.w or 0.0)
    local t = GetGameTimer()
    while not HasCollisionLoadedAroundEntity(cache.ped) and GetGameTimer() - t < 4000 do Wait(0) end
    verstecken(false)
    PlaySoundFrontend(-1, 'OPENED', 'MP_PROPERTIES_ELEVATOR_DOORS', true)
    DoScreenFadeIn(600)
end)

RegisterNetEvent('ds_aufzug:client:status', function(z)
    if feld and feld.id == z.id then ui({ aktion = 'status', zustand = z }) end
end)

-- Gong und Türen für Umstehende (und beim Ankommen)
RegisterNetEvent('ds_aufzug:client:geraeusch', function(c, art)
    local d = #(GetEntityCoords(cache.ped) - c)
    if art == 'ding' then
        ui({ aktion = 'ding', lautstaerke = math.max(0.05, 1.0 - d / Config.DingRadius) })
        PlaySoundFromCoord(-1, 'OPENED', c.x, c.y, c.z, 'MP_PROPERTIES_ELEVATOR_DOORS', false, 12, false)
    else
        PlaySoundFromCoord(-1, 'CLOSED', c.x, c.y, c.z, 'MP_PROPERTIES_ELEVATOR_DOORS', false, 12, false)
    end
end)

-- Fahrgast: nichts anderes tun, bei Tod/Fesseln an der nächsten Etage raus
CreateThread(function()
    while true do
        if drin then
            if (LocalPlayer.state.dead or LocalPlayer.state.ds_cuffed) and not drin.raus then
                drin.raus = true
                lib.callback('ds_aufzug:server:waehlen', false, function() end, drin.id, drin.ein) -- zurück, wo man eingestiegen ist
            end
            Wait(500)
        else
            Wait(1500)
        end
    end
end)

---------------------------------------------------------------------------
-- Oberfläche → Server
---------------------------------------------------------------------------

local function cb(name, fn) RegisterNUICallback(name, function(d, antwort) antwort(1) CreateThread(function() fn(d or {}) end) end) end

cb('rufen', function()
    if feld and feld.modus == 'halle' then lib.callback.await('ds_aufzug:server:rufen', false, feld.id, feld.i) end
end)
cb('einsteigen', function() einsteigen() end)
cb('waehlen', function(d)
    if not drin then return end
    local ok, msg = lib.callback.await('ds_aufzug:server:waehlen', false, drin.id, tonumber(d.i))
    if not ok then ui({ aktion = 'hinweis', text = msg or 'Nicht möglich.' }) end
end)
cb('tuer', function(d) if drin then lib.callback.await('ds_aufzug:server:tuer', false, drin.id, d.auf == true) end end)
cb('aussteigen', function()
    if not drin then return end
    local ok, msg = lib.callback.await('ds_aufzug:server:aussteigen', false, drin.id)
    if not ok then ui({ aktion = 'hinweis', text = msg or 'Nicht möglich.' }) end
end)
cb('schliessen', function() if feld and feld.modus == 'halle' then feldZu() end end)
cb('verwalten', function()
    if not feld or feld.modus ~= 'halle' then return end
    local id, i = feld.id, feld.i
    feldZu()
    verwaltenMenue(id, i)
end)

---------------------------------------------------------------------------
-- Haltepunkte
---------------------------------------------------------------------------

local function bauen()
    for _, p in ipairs(punkte) do p:remove() end
    punkte = {}
    nah = nil
    textAus()
    for _, a in ipairs(liste()) do
        if #a.etagen > 1 then
            for i, e in ipairs(a.etagen) do
                punkte[#punkte + 1] = lib.points.new({
                    coords = vec3(e.x, e.y, e.z), distance = Config.Reichweite, aid = a.id, i = i,
                    onEnter = function(self)
                        nah = { id = self.aid, i = self.i }
                        if not cache.vehicle and not feld and not drin then lib.showTextUI('[E] Aufzug', { icon = 'elevator' }) end
                    end,
                    onExit = function(self)
                        if nah and nah.id == self.aid and nah.i == self.i then nah = nil textAus() end
                    end,
                })
            end
        end
    end
end

lib.addKeybind({
    name = 'ds_aufzug', description = 'Aufzug: Bedienfeld, rufen, einsteigen', defaultKey = 'E',
    onPressed = function()
        if drin or cache.vehicle or lib.getOpenContextMenu() then return end
        if feld then return end -- im Bedienfeld fängt die Oberfläche E selbst ab (rufen bzw. einsteigen)
        if nah then halleOeffnen(nah.id, nah.i) end
    end,
})

CreateThread(function()
    while not LocalPlayer.state.isLoggedIn do Wait(1000) end
    bauen()
end)
AddStateBagChangeHandler('ds_aufzuege', 'global', function() SetTimeout(200, bauen) end)

---------------------------------------------------------------------------
-- Verwaltung einer Etage (Team und Inhaber teilen sich die Einträge)
---------------------------------------------------------------------------

local function zugangText(e)
    local t = {}
    for job, rang in pairs(e.jobs or {}) do t[#t + 1] = rang > 0 and ('%s ab Rang %d'):format(job, rang) or job end
    table.sort(t)
    if e.dienst and #t > 0 then t[#t] = t[#t] .. ' (im Dienst)' end
    if e.karte then t[#t + 1] = 'Schlüsselkarte' end
    if e.besitz then t[#t + 1] = e.oeffentlich and (e.besitz.name .. ': für alle offen') or (e.besitz.name .. ': Mitglieder') end
    if e.personen and #e.personen > 0 then t[#t + 1] = ('%d freigegebene Person(en)'):format(#e.personen) end
    return #t > 0 and table.concat(t, ', ') or 'alle'
end

---Einträge für Karte, Öffnung und Personen. ausfuehren(aktion, daten) speichert und zeigt das Menü neu.
local function etagenOptionen(e, naehe, ausfuehren)
    local o = {}
    o[#o + 1] = { title = e.karte and 'Schlüsselkarte nötig: an' or 'Schlüsselkarte nötig: aus', description = 'Mit passender Karte darf man immer hin (zusätzlich zu Job, Firma, Schlüssel).',
        icon = 'id-card', iconColor = e.karte and '#ff7a45' or nil, onSelect = function() ausfuehren('karte', { an = not e.karte }) end }
    if e.karte then
        o[#o + 1] = { title = 'Karten ausstellen', description = 'Kommen in dein Inventar, weitergeben wie einen Schlüssel.', icon = 'plus', onSelect = function()
            local r = lib.inputDialog('Karten ausstellen', { { type = 'number', label = 'Anzahl', default = 1, min = 1, max = Config.KartenProEtage } })
            if r then ausfuehren('karteAusstellen', { anzahl = r[1] }) else ausfuehren() end
        end }
        o[#o + 1] = { title = 'Alle Karten sperren', description = 'Verlorene Karte? Alle bisherigen Karten gehen nicht mehr.', icon = 'ban', iconColor = '#ef4444', onSelect = function()
            if lib.alertDialog({ header = 'Alle Karten sperren?', content = 'Danach neue Karten ausstellen.', centered = true, cancel = true }) == 'confirm' then ausfuehren('kartenSperren') else ausfuehren() end
        end }
    end
    if e.besitz then
        o[#o + 1] = { title = e.oeffentlich and 'Für alle offen: an' or 'Für alle offen: aus', description = 'An: jeder darf hin (z. B. Öffnungszeiten). Aus: nur Mitglieder, Karten, Freigaben.',
            icon = e.oeffentlich and 'door-open' or 'door-closed', onSelect = function() ausfuehren('oeffentlich', { an = not e.oeffentlich }) end }
    end
    o[#o + 1] = { title = 'Person freigeben', description = 'Jemand in deiner Nähe darf ohne Karte hin.', icon = 'user-plus', disabled = #naehe == 0, onSelect = function()
        local werte = {}
        for _, p in ipairs(naehe) do werte[#werte + 1] = { value = p.id, label = p.name } end
        local r = lib.inputDialog('Person freigeben', { { type = 'select', label = 'Person', options = werte, required = true } })
        if r then ausfuehren('personHinzu', { spieler = r[1] }) else ausfuehren() end
    end }
    for _, p in ipairs(e.personen or {}) do
        o[#o + 1] = { title = p.name, description = 'Freigegeben · antippen zum Entfernen', icon = 'user-check', onSelect = function()
            if lib.alertDialog({ header = 'Freigabe entfernen?', content = p.name .. ' darf dann nicht mehr hin.', centered = true, cancel = true }) == 'confirm' then
                ausfuehren('personEntfernen', { cid = p.cid })
            else ausfuehren() end
        end }
    end
    return o
end

verwaltenMenue = function(id, i)
    local ok, e, naehe = lib.callback.await('ds_aufzug:server:inhaber', false, id, i, 'info')
    if not ok then return notify(e or 'Keine Berechtigung.', 'error') end
    local function ausfuehren(aktion, d)
        if aktion then
            local ok2, msg = lib.callback.await('ds_aufzug:server:inhaber', false, id, i, aktion, d)
            notify(msg or (ok2 and 'Gespeichert.' or 'Nicht möglich.'), ok2 and 'success' or 'error')
        end
        verwaltenMenue(id, i)
    end
    local opts = { { title = ('%s · %s'):format(e.besitz.name, e.name), description = 'Zugang: ' .. zugangText(e), icon = 'circle-info', disabled = true } }
    for _, x in ipairs(etagenOptionen(e, naehe or {}, ausfuehren)) do opts[#opts + 1] = x end
    lib.registerContext({ id = 'ds_aufzug_inhaber', title = 'Etage verwalten', options = opts })
    lib.showContext('ds_aufzug_inhaber')
end

---------------------------------------------------------------------------
-- Team-Menü (/aufzug)
---------------------------------------------------------------------------

local zeigen = nil -- markierte Etage, solange das Menü offen ist
CreateThread(function()
    while true do
        if zeigen and lib.getOpenContextMenu() then
            local p = zeigen
            DrawMarker(28, p.x, p.y, p.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.35, 0.35, 0.35, 255, 122, 69, 160, false, false, 2, false, nil, nil, false)
            local r = math.rad(p.w or 0.0)
            DrawLine(p.x, p.y, p.z, p.x - math.sin(r) * 1.2, p.y + math.cos(r) * 1.2, p.z, 255, 122, 69, 255)
            Wait(0)
        else
            zeigen = nil
            Wait(300)
        end
    end
end)

local adminMenue, aufzugMenue, etageMenue

local function aktion(name, id, d, weiter)
    local ok, msg, extra = lib.callback.await('ds_aufzug:server:admin', false, name, id, d)
    notify(msg or (ok and 'Gespeichert.' or 'Nicht möglich.'), ok and 'success' or 'error')
    Wait(300) -- GlobalState braucht einen Moment
    if weiter then weiter(ok, extra) end
end

etageMenue = function(id, i)
    local a = suchen(id)
    local e = a and a.etagen[i]
    if not e then return aufzugMenue(id) end
    local info, naehe = lib.callback.await('ds_aufzug:server:adminEtage', false, id, i)
    if not info then return aufzugMenue(id) end
    zeigen = e
    local dist = #(GetEntityCoords(cache.ped) - vec3(e.x, e.y, e.z))
    local weiter = function() etageMenue(id, i) end
    local opts = {
        { title = ('Etage %d von %d · Anzeige „%s“ · %.0f m entfernt'):format(i, #a.etagen, e.kurz or '?', dist), description = 'Zugang: ' .. zugangText(info), icon = 'circle-info', disabled = true },
        { title = 'Haltepunkt hierher verschieben', description = 'Vor die Aufzugstür stellen, Blick vom Aufzug weg.', icon = 'crosshairs', onSelect = function()
            aktion('verschieben', id, { i = i }, weiter)
        end },
        { title = 'Umbenennen / Anzeige', icon = 'pen', onSelect = function()
            local r = lib.inputDialog('Etage umbenennen', {
                { type = 'input', label = 'Name', default = e.name, required = true, max = 40 },
                { type = 'input', label = 'Anzeige (max. 3 Zeichen)', description = 'z. B. EG, 2, -1, D – leer = automatisch', default = e.kurz, max = 3 },
            })
            if not r then return weiter() end
            aktion('umbenennen', id, { i = i, name = r[1], kurz = r[2] }, weiter)
        end },
        { title = 'Zugang nach Job', description = 'Leer = keine Job-Beschränkung', icon = 'lock', onSelect = function()
            local jobs = {}
            for job, rang in pairs(info.jobs or {}) do jobs[#jobs + 1] = rang > 0 and ('%s:%d'):format(job, rang) or job end
            local r = lib.inputDialog('Zugang ' .. e.name, {
                { type = 'input', label = 'Jobs (mit Mindestrang)', description = 'z. B. police, ambulance:2', default = table.concat(jobs, ', ') },
                { type = 'checkbox', label = 'Nur im Dienst', checked = info.dienst == true },
            })
            if not r then return weiter() end
            aktion('zugang', id, { i = i, jobs = r[1], dienst = r[2] == true }, weiter)
        end },
        { title = info.besitz and ('Gehört: %s'):format(info.besitz.name) or 'Gehört niemandem', description = 'Firma oder Immobilie: deren Inhaber verwalten Zugang und Karten selbst am Bedienfeld.',
            icon = 'building', onSelect = function()
                local r = lib.inputDialog('Inhaber der Etage', {
                    { type = 'select', label = 'Art', options = { { value = 'keiner', label = 'Niemand' }, { value = 'firma', label = 'Firma (ID aus /firmenadmin)' }, { value = 'immo', label = 'Immobilie (ID aus /immo)' } },
                        default = info.besitz and info.besitz.art or 'keiner', required = true },
                    { type = 'number', label = 'ID', default = info.besitz and info.besitz.id or nil },
                })
                if not r then return weiter() end
                aktion('besitz', id, { i = i, art = r[1], id = r[2] }, weiter)
            end },
    }
    for _, x in ipairs(etagenOptionen(info, naehe or {}, function(n, d)
        if not n then return weiter() end
        d = d or {}
        d.i = i
        aktion(n, id, d, weiter)
    end)) do opts[#opts + 1] = x end
    opts[#opts + 1] = { title = 'Eine Etage höher', icon = 'arrow-up', disabled = i >= #a.etagen, onSelect = function()
        aktion('sortieren', id, { i = i, richtung = 1 }, function() etageMenue(id, i + 1) end)
    end }
    opts[#opts + 1] = { title = 'Eine Etage tiefer', icon = 'arrow-down', disabled = i <= 1, onSelect = function()
        aktion('sortieren', id, { i = i, richtung = -1 }, function() etageMenue(id, i - 1) end)
    end }
    opts[#opts + 1] = { title = 'Hinteleportieren', icon = 'person-walking-arrow-right', onSelect = function()
        SetEntityCoords(cache.ped, e.x, e.y, e.z - 0.9, false, false, false, false)
        SetEntityHeading(cache.ped, e.w or 0.0)
        weiter()
    end }
    opts[#opts + 1] = { title = 'Etage löschen', icon = 'trash', iconColor = '#ef4444', onSelect = function()
        if lib.alertDialog({ header = 'Etage löschen?', content = ('„%s“ wird aus „%s“ entfernt.'):format(e.name, a.name), centered = true, cancel = true }) ~= 'confirm' then return weiter() end
        aktion('etageLoeschen', id, { i = i }, function() aufzugMenue(id) end)
    end }
    lib.registerContext({ id = 'ds_aufzug_etage', title = ('%s · %s'):format(a.name, e.name), menu = 'ds_aufzug_aufzug', options = opts })
    lib.showContext('ds_aufzug_etage')
end

aufzugMenue = function(id)
    local a = suchen(id)
    if not a then return adminMenue() end
    zeigen = nil
    local hierPos = GetEntityCoords(cache.ped)
    local opts = {
        { title = 'Etage hier hinzufügen', description = 'Vor die Aufzugstür dieser Etage stellen, Blick vom Aufzug weg.', icon = 'plus', onSelect = function()
            local r = lib.inputDialog('Neue Etage in ' .. a.name, {
                { type = 'input', label = 'Name', placeholder = 'z. B. 2. OG, Dach, Tiefgarage', required = true, max = 40 },
                { type = 'input', label = 'Anzeige (max. 3 Zeichen)', description = 'leer = automatisch', max = 3 },
                { type = 'number', label = 'Position (1 = unterste)', default = #a.etagen + 1, min = 1, max = #a.etagen + 1 },
            })
            if not r then return aufzugMenue(id) end
            aktion('etage', id, { etage = r[1], kurz = r[2], position = r[3] }, function() aufzugMenue(id) end)
        end },
    }
    for i = #a.etagen, 1, -1 do
        local e = a.etagen[i]
        opts[#opts + 1] = { title = ('%s · %s'):format(e.kurz or i, e.name), description = ('%.0f m%s'):format(#(hierPos - vec3(e.x, e.y, e.z)), e.gesperrt and ' · mit Zugangsbeschränkung' or ''),
            icon = e.gesperrt and 'lock' or 'layer-group', arrow = true, onSelect = function() etageMenue(id, i) end }
    end
    opts[#opts + 1] = { title = 'Aufzug umbenennen', icon = 'pen', onSelect = function()
        local r = lib.inputDialog('Aufzug umbenennen', { { type = 'input', label = 'Name', default = a.name, required = true, max = 40 } })
        if not r then return aufzugMenue(id) end
        aktion('umbenennen', id, { name = r[1] }, function() aufzugMenue(id) end)
    end }
    opts[#opts + 1] = { title = 'Aufzug löschen', icon = 'trash', iconColor = '#ef4444', onSelect = function()
        if lib.alertDialog({ header = 'Aufzug löschen?', content = ('„%s“ mit allen %d Etagen wird gelöscht.'):format(a.name, #a.etagen), centered = true, cancel = true }) ~= 'confirm' then return aufzugMenue(id) end
        local ok = lib.callback.await('ds_aufzug:server:aufzugLoeschen', false, id)
        notify(ok and 'Aufzug gelöscht.' or 'Nicht möglich.', ok and 'success' or 'error')
        Wait(300)
        adminMenue()
    end }
    if #a.etagen < 2 then
        table.insert(opts, 1, { title = 'Noch nur eine Etage', description = 'Spieler sehen den Aufzug erst ab zwei Etagen.', icon = 'triangle-exclamation', disabled = true })
    end
    lib.registerContext({ id = 'ds_aufzug_aufzug', title = a.name, menu = 'ds_aufzug_admin', options = opts })
    lib.showContext('ds_aufzug_aufzug')
end

adminMenue = function()
    zeigen = nil
    local hierPos = GetEntityCoords(cache.ped)
    local eintraege = {}
    for _, a in ipairs(liste()) do
        local naechste = math.huge
        for _, e in ipairs(a.etagen) do naechste = math.min(naechste, #(hierPos - vec3(e.x, e.y, e.z))) end
        eintraege[#eintraege + 1] = { a = a, dist = naechste }
    end
    table.sort(eintraege, function(x, y) return x.dist < y.dist end)
    local opts = {
        { title = 'Neuer Aufzug hier', description = 'Vor die Aufzugstür der ersten Etage stellen, Blick vom Aufzug weg.', icon = 'plus', onSelect = function()
            local r = lib.inputDialog('Neuer Aufzug', {
                { type = 'input', label = 'Name des Aufzugs', placeholder = 'z. B. Rathaus Nord', required = true, max = 40 },
                { type = 'input', label = 'Name dieser Etage', default = 'Erdgeschoss', required = true, max = 40 },
            })
            if not r then return adminMenue() end
            aktion('neu', nil, { name = r[1], etage = r[2] }, function(ok, id)
                if ok and id then aufzugMenue(id) else adminMenue() end
            end)
        end },
    }
    for _, x in ipairs(eintraege) do
        opts[#opts + 1] = { title = x.a.name, description = ('%d Etagen · %.0f m entfernt'):format(#x.a.etagen, x.dist),
            icon = 'elevator', arrow = true, onSelect = function() aufzugMenue(x.a.id) end }
    end
    lib.registerContext({ id = 'ds_aufzug_admin', title = 'Aufzüge', options = opts })
    lib.showContext('ds_aufzug_admin')
end

RegisterNetEvent('ds_aufzug:client:admin', function() adminMenue() end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    textAus()
    if feld then SetNuiFocus(false, false) end
    if drin then
        -- Resource-Neustart während der Fahrt: zurück an den Haltepunkt, an dem man zuletzt stand
        verstecken(false)
        local z = drin.zurueck
        if z then SetEntityCoords(cache.ped, z.x, z.y, z.z - 0.9, false, false, false, false) end
        DoScreenFadeIn(0)
    end
end)
