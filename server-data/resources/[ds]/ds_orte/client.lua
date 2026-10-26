-- Orte-Werkzeug (Client): /orte → Gruppe → Punkt → hier setzen, hingehen, zurücksetzen

local function notify(msg, kind) lib.notify({ title = 'Orte', description = msg, type = kind or 'inform' }) end

local zeigen = nil -- { x, y, z, w, art } aktuell markierter Punkt

-- Markierung des gewählten Punkts (solange das Menü offen ist)
CreateThread(function()
    while true do
        if zeigen and lib.getOpenContextMenu() then
            local p = zeigen
            DrawMarker(28, p.x, p.y, p.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.35, 0.35, 0.35, 59, 130, 246, 160, false, false, 2, false, nil, nil, false)
            if p.w then
                local r = math.rad(p.w)
                local ex, ey = p.x - math.sin(r) * 1.2, p.y + math.cos(r) * 1.2
                DrawLine(p.x, p.y, p.z, ex, ey, p.z, 59, 130, 246, 255)
            end
            Wait(0)
        else
            zeigen = nil
            Wait(300)
        end
    end
end)

local function aktuell(o, orte)
    local v = orte[o.key]
    if v then return { x = v.x, y = v.y, z = v.z, w = v.w }, true end
    local s = o.standard
    return { x = s[1], y = s[2], z = s[3], w = s[4] }, false
end

---Eigene Position: im Fahrzeug die Fahrzeugposition (für Ausparkplätze), sonst die Figur
local function hier(o)
    local ent = (cache.vehicle and o.art == 'vec4') and cache.vehicle or cache.ped
    local c = GetEntityCoords(ent)
    return { x = c.x, y = c.y, z = c.z, w = GetEntityHeading(ent) }
end

local menue, gruppeMenue, punktMenue

punktMenue = function(o, d)
    local pos, geaendert = aktuell(o, d.orte)
    zeigen = pos
    local dist = #(GetEntityCoords(cache.ped) - vec3(pos.x, pos.y, pos.z))
    local tipp = o.art == 'shop' and 'Stell dich dorthin, wo der Verkäufer stehen soll, Blick zum Kunden.'
        or o.art == 'vec4' and 'Position und Blickrichtung zählen (im Fahrzeug: Fahrzeug).' or 'Nur die Position zählt.'
    lib.registerContext({ id = 'ds_orte_punkt', title = o.label, menu = 'ds_orte_gruppe', options = {
        { title = ('%s · %.0f m entfernt'):format(geaendert and 'Geändert' or 'Standard aus der Config', dist), description = ('%.2f, %.2f, %.2f'):format(pos.x, pos.y, pos.z), icon = 'location-dot', disabled = true },
        { title = 'Hier setzen', description = tipp, icon = 'crosshairs', onSelect = function()
            local ok, msg = lib.callback.await('ds_orte:server:setzen', false, o.key, hier(o))
            notify(ok and 'Gesetzt. Gilt nach dem Neustart der Resource (Menü oben).' or msg or 'Nicht möglich.', ok and 'success' or 'error')
            if ok then menue(o.gruppe) end
        end },
        { title = 'Hinteleportieren', icon = 'person-walking-arrow-right', onSelect = function()
            SetEntityCoords(cache.ped, pos.x, pos.y, pos.z - (o.boden and 0.0 or 0.9), false, false, false, false)
            if pos.w then SetEntityHeading(cache.ped, pos.w) end
            punktMenue(o, d)
        end },
        { title = 'Auf Standard zurücksetzen', icon = 'rotate-left', disabled = not geaendert, onSelect = function()
            local ok = lib.callback.await('ds_orte:server:zuruecksetzen', false, o.key)
            notify(ok and 'Zurückgesetzt. Gilt nach dem Neustart der Resource.' or 'Nicht möglich.', ok and 'success' or 'error')
            if ok then menue(o.gruppe) end
        end },
    } })
    lib.showContext('ds_orte_punkt')
end

gruppeMenue = function(gruppe, d)
    local opts = {}
    local hierPos = GetEntityCoords(cache.ped)
    for _, o in ipairs(Config.Orte) do
        if o.gruppe == gruppe then
            local pos, geaendert = aktuell(o, d.orte)
            opts[#opts + 1] = { title = o.label, description = ('%s · %.0f m'):format(geaendert and 'geändert' or 'Standard', #(hierPos - vec3(pos.x, pos.y, pos.z))),
                icon = geaendert and 'circle-check' or 'circle', iconColor = geaendert and '#22c55e' or nil, arrow = true,
                onSelect = function() punktMenue(o, d) end }
        end
    end
    lib.registerContext({ id = 'ds_orte_gruppe', title = gruppe, menu = 'ds_orte', options = opts })
    lib.showContext('ds_orte_gruppe')
end

menue = function(gruppeDirekt)
    local d = lib.callback.await('ds_orte:server:liste', false)
    if not d then return notify('Keine Berechtigung.', 'error') end
    if gruppeDirekt then return gruppeMenue(gruppeDirekt, d) end
    local opts = {}
    for res, n in pairs(d.offen or {}) do
        opts[#opts + 1] = { title = ('Neu starten: %s'):format(Config.Resources[res] or res), description = ('%d Änderung(en) warten – %s neu starten, damit sie gelten'):format(n, res),
            icon = 'arrows-rotate', iconColor = '#f59e0b', onSelect = function()
                if res == 'ox_inventory' and lib.alertDialog({ header = 'ox_inventory neu starten?', centered = true, cancel = true,
                    content = 'Alle offenen Inventare schließen sich, Spieler sollten kurz nichts handeln. Am besten, wenn niemand online ist.' }) ~= 'confirm' then return end
                local ok, msg = lib.callback.await('ds_orte:server:neustart', false, res)
                notify(ok and ('%s wird neu gestartet.'):format(res) or msg or 'Nicht möglich.', ok and 'success' or 'error')
            end }
    end
    local gruppen, reihenfolge = {}, {}
    for _, o in ipairs(Config.Orte) do
        if not gruppen[o.gruppe] then gruppen[o.gruppe] = { n = 0, geaendert = 0 } reihenfolge[#reihenfolge + 1] = o.gruppe end
        gruppen[o.gruppe].n = gruppen[o.gruppe].n + 1
        if d.orte[o.key] then gruppen[o.gruppe].geaendert = gruppen[o.gruppe].geaendert + 1 end
    end
    for _, g in ipairs(reihenfolge) do
        opts[#opts + 1] = { title = g, description = ('%d Punkte · %d geändert'):format(gruppen[g].n, gruppen[g].geaendert), icon = 'map-pin', arrow = true,
            onSelect = function() gruppeMenue(g, d) end }
    end
    lib.registerContext({ id = 'ds_orte', title = 'Orte', options = opts })
    lib.showContext('ds_orte')
end

RegisterNetEvent('ds_orte:client:menu', function() menue() end)
