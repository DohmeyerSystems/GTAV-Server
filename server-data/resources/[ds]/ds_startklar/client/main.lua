-- Startklar (Client): Menü /startklar → Prüfungen, Aufgaben, Rundgang (hinteleportieren, bewerten, richtige Stelle melden)

local function notify(msg, kind) lib.notify({ title = 'Startklar', description = msg, type = kind or 'inform' }) end

local STUFE_ICON = { ok = { 'circle-check', '#22c55e' }, warnung = { 'triangle-exclamation', '#f59e0b' }, fehler = { 'circle-xmark', '#ef4444' } }
local STATUS_ICON = { ok = { 'circle-check', '#22c55e' }, fehler = { 'circle-xmark', '#ef4444' }, uebersprungen = { 'forward', '#94a3b8' } }
local STATUS_TEXT = { ok = 'in Ordnung', fehler = 'Problem', uebersprungen = 'übersprungen' }

local zeigen -- markierter Punkt, solange das Menü offen ist
CreateThread(function()
    while true do
        if zeigen and lib.getOpenContextMenu() then
            local p = zeigen
            DrawMarker(28, p.x, p.y, p.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.3, 0.3, 0.3, 255, 122, 69, 170, false, false, 2, false, nil, nil, false)
            if p.w then
                local r = math.rad(p.w)
                DrawLine(p.x, p.y, p.z, p.x - math.sin(r) * 1.2, p.y + math.cos(r) * 1.2, p.z, 255, 122, 69, 255)
            end
            Wait(0)
        else
            zeigen = nil
            Wait(300)
        end
    end
end)

local function abstand(p) return #(GetEntityCoords(cache.ped) - vec3(p.x, p.y, p.z)) end
local function kurz(pfad) return (pfad:gsub('^Config%.', '')) end

local function teleport(p)
    if cache.vehicle then TaskLeaveVehicle(cache.ped, cache.vehicle, 16) Wait(300) end
    DoScreenFadeOut(200)
    Wait(250)
    FreezeEntityPosition(cache.ped, true)
    SetEntityCoords(cache.ped, p.x, p.y, p.z + 0.3, false, false, false, false)
    RequestCollisionAtCoord(p.x, p.y, p.z)
    local bis = GetGameTimer() + 3000
    while not HasCollisionLoadedAroundEntity(cache.ped) and GetGameTimer() < bis do Wait(50) end
    if p.w then SetEntityHeading(cache.ped, p.w) end
    FreezeEntityPosition(cache.ped, false)
    DoScreenFadeIn(250)
end

local function notizAbfragen(titel, pflicht)
    local r = lib.inputDialog(titel, { { type = 'textarea', label = 'Was stimmt nicht? (kurz)', required = pflicht, max = 300 } })
    if not r then return nil end
    return r[1] or ''
end

local hauptmenue, aufgabeMenue, gruppeMenue, punktMenue, gruppenListe

---------------------------------------------------------------------------
-- Rundgang
---------------------------------------------------------------------------

local function naechsterOffen(g, abId)
    local ab = abId == nil
    for _, p in ipairs(g.punkte) do
        if ab and not p.stand then return p end
        if p.id == abId then ab = true end
    end
    for _, p in ipairs(g.punkte) do if not p.stand and p.id ~= abId then return p end end
end

local function bewerten(g, p, status, notiz, hier)
    local ok = lib.callback.await('ds_startklar:server:punkt', false, p.id, status, notiz, hier)
    if not ok then return notify('Nicht gespeichert.', 'error') end
    p.stand = status ~= 'offen' and { status = status, notiz = notiz } or nil
    return true
end

punktMenue = function(g, p, zurueck)
    zeigen = p
    local s = p.stand
    local orte = p.orte or (g.res and (g.res == 'ds_medical' or g.res == 'ds_vehicleshop' or g.res == 'ds_interaktion') and not g.id:find('^gs:'))
    local opts = {
        { title = ('%s · %.0f m entfernt'):format(s and STATUS_TEXT[s.status] or 'noch nicht geprüft', abstand(p)),
            description = ('%.2f, %.2f, %.2f%s%s'):format(p.x, p.y, p.z, p.w and (' · Blick %.0f°'):format(p.w) or '', s and s.notiz and s.notiz ~= '' and ('\nNotiz: ' .. s.notiz) or ''),
            icon = s and STATUS_ICON[s.status][1] or 'location-dot', iconColor = s and STATUS_ICON[s.status][2] or nil, disabled = true },
        { title = 'Hinteleportieren', icon = 'person-walking-arrow-right', onSelect = function() teleport(p) punktMenue(g, p, zurueck) end },
        { title = 'In Ordnung – weiter zum nächsten', icon = 'circle-check', iconColor = '#22c55e', onSelect = function()
            if not bewerten(g, p, 'ok', '') then return end
            local n = naechsterOffen(g, p.id)
            if not n then notify('Alle Punkte dieser Gruppe sind geprüft.', 'success') return gruppeMenue(g.id, zurueck) end
            teleport(n)
            punktMenue(g, n, zurueck)
        end },
        { title = 'Problem: die richtige Stelle ist hier', description = 'Stell dich (bzw. das Fahrzeug) genau dorthin, wo der Punkt hingehört, Blick in die richtige Richtung. Deine Position kommt in den Bericht.',
            icon = 'crosshairs', iconColor = '#ef4444', onSelect = function()
                local n = notizAbfragen('Problem: richtige Stelle hier', false)
                if n == nil then return punktMenue(g, p, zurueck) end
                if bewerten(g, p, 'fehler', n, true) then notify('Gemeldet mit deiner Position.', 'success') end
                punktMenue(g, p, zurueck)
            end },
        { title = 'Problem (nur Beschreibung)', icon = 'comment', iconColor = '#ef4444', onSelect = function()
            local n = notizAbfragen('Problem', true)
            if n == nil then return punktMenue(g, p, zurueck) end
            if bewerten(g, p, 'fehler', n, false) then notify('Gemeldet.', 'success') end
            punktMenue(g, p, zurueck)
        end },
        { title = 'Überspringen (gehört nicht dazu, unwichtig)', icon = 'forward', onSelect = function()
            if bewerten(g, p, 'uebersprungen', '') then
                local n = naechsterOffen(g, p.id)
                if n then teleport(n) return punktMenue(g, n, zurueck) end
            end
            gruppeMenue(g.id, zurueck)
        end },
    }
    if s then opts[#opts + 1] = { title = 'Bewertung zurücksetzen', icon = 'rotate-left', onSelect = function() bewerten(g, p, 'offen') punktMenue(g, p, zurueck) end } end
    if orte then opts[#opts + 1] = { title = 'Selbst verschieben mit /orte', description = 'Dieser Punkt lässt sich ingame verschieben (Orte-Werkzeug).', icon = 'up-down-left-right', onSelect = function() ExecuteCommand('orte') end } end
    if g.befehl then opts[#opts + 1] = { title = ('Werkzeug öffnen: /%s'):format(g.befehl), icon = 'screwdriver-wrench', onSelect = function() ExecuteCommand(g.befehl) end } end
    lib.registerContext({ id = 'ds_startklar_punkt', title = kurz(p.pfad), menu = 'ds_startklar_gruppe', onBack = function() gruppeMenue(g.id, zurueck) end, options = opts })
    lib.showContext('ds_startklar_punkt')
end

gruppeMenue = function(id, zurueck)
    local g = lib.callback.await('ds_startklar:server:gruppe', false, id)
    if not g then return notify(('Keine Punkte für %s (Resource läuft nicht oder noch nichts gesetzt).'):format(id), 'error') end
    local offen, fehler = 0, 0
    for _, p in ipairs(g.punkte) do
        if not p.stand then offen = offen + 1 elseif p.stand.status == 'fehler' then fehler = fehler + 1 end
    end
    local opts = {
        { title = offen > 0 and ('Rundgang starten: nächster offener Punkt (%d offen)'):format(offen) or 'Alle Punkte geprüft',
            description = 'Teleportiert zum Punkt. Nach „In Ordnung“ geht es automatisch zum nächsten.', icon = 'route', iconColor = '#ff7a45', disabled = offen == 0,
            onSelect = function()
                local n = naechsterOffen(g)
                if n then teleport(n) punktMenue(g, n, zurueck) end
            end },
    }
    if g.befehl then opts[#opts + 1] = { title = ('Werkzeug öffnen: /%s'):format(g.befehl), icon = 'screwdriver-wrench', onSelect = function() ExecuteCommand(g.befehl) end } end
    for _, p in ipairs(g.punkte) do
        local s = p.stand
        opts[#opts + 1] = { title = kurz(p.pfad), description = ('%s · %.0f m'):format(s and STATUS_TEXT[s.status] or 'offen', abstand(p)),
            icon = s and STATUS_ICON[s.status][1] or 'circle', iconColor = s and STATUS_ICON[s.status][2] or nil, arrow = true,
            onSelect = function() punktMenue(g, p, zurueck) end }
    end
    lib.registerContext({ id = 'ds_startklar_gruppe', title = ('%s · %d Punkte, %d Problem'):format(g.titel, #g.punkte, fehler), menu = zurueck, options = opts })
    lib.showContext('ds_startklar_gruppe')
end

gruppenListe = function(d)
    local opts = {}
    local ids = {}
    for id in pairs(d.gruppen) do ids[#ids + 1] = id end
    table.sort(ids, function(a, b) return (d.titel[a] or a) < (d.titel[b] or b) end)
    for _, id in ipairs(ids) do
        local z = d.gruppen[id]
        opts[#opts + 1] = { title = d.titel[id] or id, description = ('%d Punkte · %d in Ordnung · %d Problem'):format(z.n, z.ok, z.fehler),
            icon = z.ok + z.fehler >= z.n and 'circle-check' or 'map-pin', iconColor = z.fehler > 0 and '#ef4444' or (z.ok >= z.n and '#22c55e' or nil), arrow = true,
            onSelect = function() gruppeMenue(id, 'ds_startklar_gruppen') end }
    end
    lib.registerContext({ id = 'ds_startklar_gruppen', title = 'Rundgang: alle Punkte', menu = 'ds_startklar', options = opts })
    lib.showContext('ds_startklar_gruppen')
end

---------------------------------------------------------------------------
-- Aufgaben
---------------------------------------------------------------------------

local function aufgabeSetzen(a, status, notiz)
    local ok = lib.callback.await('ds_startklar:server:aufgabe', false, a.id, status, notiz)
    notify(ok and ('%s: %s'):format(a.id, STATUS_TEXT[status] or 'offen') or 'Nicht gespeichert.', ok and 'success' or 'error')
end

aufgabeMenue = function(a, d)
    local s = d.aufgaben[a.id]
    local opts = {
        { title = a.titel, description = a.text, icon = 'circle-info', disabled = true },
    }
    if s then
        opts[#opts + 1] = { title = ('Stand: %s'):format(STATUS_TEXT[s.status]), description = ('%s%s'):format(s.tester or '', s.notiz ~= '' and (' · ' .. s.notiz) or ''),
            icon = STATUS_ICON[s.status][1], iconColor = STATUS_ICON[s.status][2], disabled = true }
    end
    if a.auto then
        local r = lib.callback.await('ds_startklar:server:pruefen', false, a.auto)
        if r then
            opts[#opts + 1] = { title = ('Automatisch: %s'):format(r.stufe == 'ok' and 'in Ordnung' or r.stufe == 'warnung' and 'Warnung' or 'Fehler'),
                description = table.concat(r.zeilen, '\n'), icon = STUFE_ICON[r.stufe][1], iconColor = STUFE_ICON[r.stufe][2], disabled = true }
        end
    end
    for _, gid in ipairs(a.rundgang or {}) do
        local z = d.gruppen[gid]
        opts[#opts + 1] = { title = ('Rundgang: %s'):format(d.titel[gid] or gid), description = z and ('%d Punkte · %d in Ordnung · %d Problem'):format(z.n, z.ok, z.fehler) or 'noch keine Punkte',
            icon = 'route', iconColor = '#ff7a45', arrow = true, disabled = not z, onSelect = function() gruppeMenue(gid, 'ds_startklar_aufgabe') end }
    end
    if a.befehl then opts[#opts + 1] = { title = ('Werkzeug öffnen: /%s'):format(a.befehl), icon = 'screwdriver-wrench', onSelect = function() ExecuteCommand(a.befehl) end } end
    opts[#opts + 1] = { title = 'Erledigt / in Ordnung', icon = 'circle-check', iconColor = '#22c55e', onSelect = function() aufgabeSetzen(a, 'ok', '') hauptmenue(a.block) end }
    opts[#opts + 1] = { title = 'Problem melden', icon = 'circle-xmark', iconColor = '#ef4444', onSelect = function()
        local n = notizAbfragen(('%s: Problem'):format(a.id), true)
        if n then aufgabeSetzen(a, 'fehler', n) end
        hauptmenue(a.block)
    end }
    opts[#opts + 1] = { title = 'Später / übersprungen', icon = 'forward', onSelect = function() aufgabeSetzen(a, 'uebersprungen', '') hauptmenue(a.block) end }
    if s then opts[#opts + 1] = { title = 'Zurücksetzen (offen)', icon = 'rotate-left', onSelect = function() aufgabeSetzen(a, 'offen') hauptmenue(a.block) end } end
    lib.registerContext({ id = 'ds_startklar_aufgabe', title = ('%s %s'):format(a.id, a.titel), menu = 'ds_startklar_block', options = opts })
    lib.showContext('ds_startklar_aufgabe')
end

local function blockMenue(b, d)
    local opts = {}
    for _, a in ipairs(Config.Aufgaben) do
        if a.block == b.id then
            local s = d.aufgaben[a.id]
            local r = a.auto and d.auto[a.auto]
            local icon, farbe = 'circle', nil
            if s then icon, farbe = STATUS_ICON[s.status][1], STATUS_ICON[s.status][2]
            elseif r and r.stufe ~= 'ok' then icon, farbe = STUFE_ICON[r.stufe][1], STUFE_ICON[r.stufe][2] end
            opts[#opts + 1] = { title = ('%s %s'):format(a.id, a.titel),
                description = s and STATUS_TEXT[s.status] or (r and (r.stufe == 'ok' and 'automatisch in Ordnung' or r.zeilen[1]) or 'offen'),
                icon = icon, iconColor = farbe, arrow = true, onSelect = function() aufgabeMenue(a, d) end }
        end
    end
    lib.registerContext({ id = 'ds_startklar_block', title = ('%s %s'):format(b.id, b.titel), menu = 'ds_startklar', options = opts })
    lib.showContext('ds_startklar_block')
end

hauptmenue = function(blockDirekt)
    local d = lib.callback.await('ds_startklar:server:uebersicht', false)
    if not d then return notify('Keine Berechtigung.', 'error') end
    if blockDirekt then
        for _, b in ipairs(Config.Bloecke) do if b.id == blockDirekt then return blockMenue(b, d) end end
    end
    local z = { ok = 0, warnung = 0, fehler = 0 }
    for _, r in pairs(d.auto) do z[r.stufe] = z[r.stufe] + 1 end
    local opts = {
        { title = ('Automatische Prüfungen: %d Fehler, %d Warnungen'):format(z.fehler, z.warnung), icon = z.fehler > 0 and 'circle-xmark' or z.warnung > 0 and 'triangle-exclamation' or 'circle-check',
            iconColor = z.fehler > 0 and '#ef4444' or z.warnung > 0 and '#f59e0b' or '#22c55e', arrow = true, onSelect = function()
                local l = {}
                local ids = {}
                for id in pairs(d.auto) do ids[#ids + 1] = id end
                table.sort(ids, function(a, b) local s = { fehler = 0, warnung = 1, ok = 2 } return s[d.auto[a].stufe] < s[d.auto[b].stufe] end)
                for _, id in ipairs(ids) do
                    local r = d.auto[id]
                    l[#l + 1] = { title = r.titel, description = table.concat(r.zeilen, '\n'), icon = STUFE_ICON[r.stufe][1], iconColor = STUFE_ICON[r.stufe][2] }
                end
                lib.registerContext({ id = 'ds_startklar_auto', title = 'Automatische Prüfungen', menu = 'ds_startklar', options = l })
                lib.showContext('ds_startklar_auto')
            end },
    }
    for _, b in ipairs(Config.Bloecke) do
        local n, fertig, problem = 0, 0, 0
        for _, a in ipairs(Config.Aufgaben) do
            if a.block == b.id then
                n = n + 1
                local s = d.aufgaben[a.id]
                if s then fertig = fertig + 1 if s.status == 'fehler' then problem = problem + 1 end end
            end
        end
        opts[#opts + 1] = { title = ('%s %s'):format(b.id, b.titel), description = ('%d von %d bearbeitet%s'):format(fertig, n, problem > 0 and (' · %d Problem'):format(problem) or ''),
            icon = fertig >= n and 'circle-check' or 'list-check', iconColor = problem > 0 and '#ef4444' or (fertig >= n and '#22c55e' or nil), arrow = true,
            onSelect = function() blockMenue(b, d) end }
    end
    local punkte, geprueft = 0, 0
    for _, g in pairs(d.gruppen) do punkte, geprueft = punkte + g.n, geprueft + g.ok + g.fehler end
    opts[#opts + 1] = { title = 'Rundgang: alle Punkte', description = ('%d Punkte, %d geprüft'):format(punkte, geprueft), icon = 'route', iconColor = '#ff7a45', arrow = true,
        onSelect = function() gruppenListe(d) end }
    opts[#opts + 1] = { title = 'Bericht speichern', description = 'ds_startklar/data/bericht.md – danach sync.sh, dann behebe ich die Fehler', icon = 'file-export',
        onSelect = function() lib.callback.await('ds_startklar:server:bericht', false) end }
    lib.registerContext({ id = 'ds_startklar', title = 'Startklar', options = opts })
    lib.showContext('ds_startklar')
end

RegisterNetEvent('ds_startklar:client:menu', function() hauptmenue() end)
