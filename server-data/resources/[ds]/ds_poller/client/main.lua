-- Versenkbare Poller: Objekte in der Nähe erzeugen, Hoch-/Runterfahren animieren, Steuerung per Taste/Radialmenü/ox_target

local welt = {} -- [id] = { sig, ents = {}, basis = {}, hoehe = {}, hides = {}, unten, laeuft }
local L = Config

---Stabiler Abdruck der Poller-Liste (gerundet; json.encode kann nach dem Übertragen anders aussehen)
local function signatur(liste)
    local t = {}
    for i, p in ipairs(liste or {}) do
        t[i] = ('%.2f,%.2f,%.2f,%.0f,%s,%s'):format(p.x or 0, p.y or 0, p.z or 0, p.w or 0, tostring(p.model), p.ersetzt and 1 or 0)
    end
    return table.concat(t, ';')
end

local function notify(msg, kind) lib.notify({ title = 'Poller', description = msg, type = kind or 'inform' }) end
local function gruppen() return GlobalState.ds_poller or {} end

---Darf ich diese Gruppe schalten? (Server prüft erneut; ohne Dienst trotzdem anzeigen, der Server nennt den Grund)
local function darf(g)
    local job = (exports.qbx_core:GetPlayerData() or {}).job
    if not job then return false end
    local mind = g.jobs and g.jobs[job.name]
    return mind ~= nil and (job.grade and job.grade.level or 0) >= mind
end

local function abstand(g)
    local c, best = GetEntityCoords(cache.ped), math.huge
    for _, p in ipairs(g.poller or {}) do
        local d = #(c - vec3(p.x, p.y, p.z))
        if d < best then best = d end
    end
    return best
end

---------------------------------------------------------------------------
-- Objekte
---------------------------------------------------------------------------

local schalten -- forward

local function abbauen(id)
    local w = welt[id]
    if not w then return end
    for i, e in pairs(w.ents) do
        if DoesEntityExist(e) then
            exports.ox_target:removeLocalEntity(e, 'ds_poller')
            DeleteEntity(e)
        end
    end
    -- ausgeblendete Karten-Poller wieder zeigen
    for _, o in pairs(w.versteckt or {}) do
        if DoesEntityExist(o) then SetEntityVisible(o, true, false) SetEntityCollision(o, true, true) end
    end
    welt[id] = nil
end

---Feste Karten-Poller an übernommenen Stellen unsichtbar und ohne Kollision schalten
---(nur fremde Objekte mit gleichem Modell an genau der Stelle – nie die eigenen beweglichen)
local function kartenPollerAusblenden(w)
    if not next(w.hides) then return end
    local eigene = {}
    for _, e in pairs(w.ents) do eigene[e] = true end
    w.versteckt = w.versteckt or {}
    for _, o in ipairs(GetGamePool('CObject')) do
        if not eigene[o] and not w.versteckt[o] then
            local m = GetEntityModel(o)
            for _, h in pairs(w.hides) do
                if m == h.model and #(GetEntityCoords(o) - vec3(h.x, h.y, h.z)) < 0.6 then
                    SetEntityVisible(o, false, false)
                    SetEntityCollision(o, false, false)
                    w.versteckt[o] = o
                end
            end
        end
    end
end

---Objekt (lokal, Skript-Objekt) mit Unterkante auf `boden` erzeugen; 0 wenn das Modell sich nicht erzeugen lässt
local function erzeugen(m, x, y, boden, unten)
    if not IsModelInCdimage(m) or not pcall(lib.requestModel, m, 5000) then return 0 end
    local min, max = GetModelDimensions(m)
    local hoehe = (max.z - min.z) + 0.05
    local z = boden - min.z - (unten and hoehe or 0.0)
    local e = CreateObjectNoOffset(m, x, y, z, false, true, false)
    if e == 0 then e = CreateObject(m, x, y, z, false, true, false) end
    SetModelAsNoLongerNeeded(m)
    return e, hoehe, z + (unten and hoehe or 0.0)
end

local function aufbauen(id, g)
    abbauen(id)
    local w = { sig = signatur(g.poller), ents = {}, basis = {}, hoehe = {}, hides = {}, versteckt = {}, unten = g.unten == true }
    welt[id] = w
    local n = 0
    local function teil(e, hoehe, x, y, oben, heading)
        n += 1
        SetEntityHeading(e, heading or 0.0)
        FreezeEntityPosition(e, true)
        SetEntityCollision(e, not g.unten, not g.unten)
        w.ents[n], w.hoehe[n], w.basis[n] = e, hoehe, vec3(x, y, oben)
        exports.ox_target:addLocalEntity(e, { {
            name = 'ds_poller', icon = 'fa-solid fa-road-barrier', label = ('Poller hoch/runter (%s)'):format(g.name), distance = 3.0,
            canInteract = function() return darf(g) end,
            onSelect = function() schalten(id) end,
        } })
    end
    for i, p in ipairs(g.poller) do
        local original = tonumber(p.hash) or joaat(p.model)
        if not IsModelInCdimage(original) and p.model then original = joaat(p.model) end
        if IsModelInCdimage(original) then pcall(lib.requestModel, original, 5000) end -- für die Modellmaße
        local omin = GetModelDimensions(original)
        local boden = p.z + (omin and omin.z or 0.0) -- Unterkante des Karten-Objekts
        local e, hoehe, oben = erzeugen(original, p.x, p.y, boden, g.unten)
        if e ~= 0 then
            teil(e, hoehe, p.x, p.y, oben, p.w)
            if p.ersetzt then w.hides[i] = { x = p.x, y = p.y, z = p.z, model = original } end
        else
            -- Modell lässt sich nicht einzeln erzeugen (z. B. ganze Poller-Reihe als ein Bauteil):
            -- entlang der längeren Seite einzelne GTA-Poller aufstellen
            local min, max = GetModelDimensions(original)
            local lx, ly = max.x - min.x, max.y - min.y
            -- das echte Karten-Objekt (für exakte Lage/Drehung)
            local karte
            for _, o in ipairs(GetGamePool('CObject')) do
                if GetEntityModel(o) == original and #(GetEntityCoords(o) - vec3(p.x, p.y, p.z)) < 0.6 then karte = o break end
            end
            local laenge = math.max(lx, ly)
            local anzahl = (p.ersetzt and laenge > 2.0) and math.floor((laenge - 0.6) / 1.4) + 1 or 1
            local r = math.rad(p.w or 0.0)
            local cs, sn = math.cos(r), math.sin(r)
            local cx, cy = (min.x + max.x) / 2, (min.y + max.y) / 2
            local ersatz = joaat(L.Modell)
            local gesetzt = 0
            for k = 0, anzahl - 1 do
                local t = anzahl > 1 and (k / (anzahl - 1)) or 0.5
                local ox, oy = cx, cy
                if lx >= ly then ox = min.x + 0.3 + (lx - 0.6) * t else oy = min.y + 0.3 + (ly - 0.6) * t end
                if anzahl == 1 then ox, oy = 0.0, 0.0 end
                local x, y = p.x + ox * cs - oy * sn, p.y + ox * sn + oy * cs
                if karte then
                    local w3 = GetOffsetFromEntityInWorldCoords(karte, ox, oy, 0.0)
                    x, y = w3.x, w3.y
                end
                -- Bodenhöhe an genau dieser Stelle messen (ohne Objekte – der Karten-Poller selbst zählt nicht)
                local ok, gz = GetGroundZExcludingObjectsFor_3dCoord(x, y, p.z + 3.0, false)
                local hier = ok and math.abs(gz - boden) < 4.0 and gz or boden
                local e2, h2, o2 = erzeugen(ersatz, x, y, hier, g.unten)
                if e2 ~= 0 then teil(e2, h2, x, y, o2, p.w) gesetzt += 1 end
            end
            if gesetzt > 0 then
                if p.ersetzt then w.hides[i] = { x = p.x, y = p.y, z = p.z, model = original } end
                print(('[ds_poller] Modell %s lässt sich nicht als Objekt erzeugen – ersetzt durch %d× %s (Poller %d, „%s“)'):format(tostring(p.model), gesetzt, L.Modell, i, g.name))
            else
                -- nichts ausblenden: der Karten-Poller bleibt sichtbar
                print(('[ds_poller] Poller %d der Gruppe „%s“ konnte nicht erzeugt werden (Modell %s)'):format(i, g.name, tostring(p.model)))
            end
        end
    end
end

---Steht ein Fahrzeug auf einem Poller der Gruppe? (zusätzlich zur Server-Prüfung, deckt ganze Reihen ab)
local function fahrzeugAufPollern(id)
    local w = welt[id]
    if not w then return false end
    for _, v in ipairs(GetGamePool('CVehicle')) do
        local c = GetEntityCoords(v)
        for _, b in pairs(w.basis) do
            if #(vec2(c.x, c.y) - vec2(b.x, b.y)) < 1.6 and math.abs(c.z - b.z) < 3.0 then return true end
        end
    end
    return false
end

---Poller einer Gruppe hoch- oder runterfahren (Animation über Config.Dauer)
local function fahren(id, zielUnten)
    local w = welt[id]
    if not w or w.unten == zielUnten then return end
    w.unten = zielUnten
    w.laeuft = (w.laeuft or 0) + 1
    local lauf = w.laeuft
    local erst = next(w.basis) and w.basis[next(w.basis)]
    if erst then PlaySoundFromCoord(-1, 'Beep_Red', erst.x, erst.y, erst.z, 'DLC_HEIST_HACKING_SNAKE_SOUNDS', false, 25, false) end
    CreateThread(function()
        local start = {}
        for i, e in pairs(w.ents) do
            start[i] = GetEntityCoords(e).z
            if not zielUnten then SetEntityCollision(e, true, true) end -- hochfahren: sofort fest
        end
        local t0 = GetGameTimer()
        while true do
            if not welt[id] or welt[id].laeuft ~= lauf then return end
            local t = math.min(1.0, (GetGameTimer() - t0) / L.Dauer)
            local k = t * t * (3 - 2 * t) -- weich anfahren und abbremsen
            for i, e in pairs(w.ents) do
                local b = w.basis[i]
                local ziel = zielUnten and b.z - w.hoehe[i] or b.z
                SetEntityCoordsNoOffset(e, b.x, b.y, start[i] + (ziel - start[i]) * k, false, false, false)
            end
            if t >= 1.0 then break end
            Wait(0)
        end
        if zielUnten then
            for _, e in pairs(w.ents) do SetEntityCollision(e, false, false) end -- unten: drüberfahren ohne Ruckeln
        end
    end)
end

AddStateBagChangeHandler('ds_poller', 'global', function(_, _, wert)
    for id, g in pairs(wert or {}) do
        local w = welt[id]
        if w then fahren(id, g.unten == true) end
    end
end)

---------------------------------------------------------------------------
-- Steuerung
---------------------------------------------------------------------------

schalten = function(id)
    local g = gruppen()[id]
    if g and g.unten and fahrzeugAufPollern(id) then return notify('Ein Fahrzeug steht auf den Pollern – Hochfahren blockiert.', 'error') end
    local ok, msg = lib.callback.await('ds_poller:server:schalten', false, id)
    if ok then notify(msg == 'runter' and 'Poller fahren runter.' or 'Poller fahren hoch.', 'success')
    else notify(msg or 'Nicht möglich.', 'error') end
end

---nächste Gruppe in Reichweite, die ich schalten darf
local function naechste()
    local best, bd = nil, L.Reichweite
    for id, g in pairs(gruppen()) do
        if #(g.poller or {}) > 0 and darf(g) then
            local d = abstand(g)
            if d <= bd then best, bd = id, d end
        end
    end
    return best
end

lib.addKeybind({
    name = 'ds_poller',
    description = 'Poller in der Nähe hoch/runter fahren (auch im Fahrzeug)',
    defaultKey = L.Taste,
    onPressed = function()
        local id = naechste()
        if id then schalten(id) end
    end,
})

-- Objekte nachladen und Radialmenü-Eintrag (Taste Y) in Reichweite
CreateThread(function()
    local radial = false
    while true do
        local gs = gruppen()
        for id, g in pairs(gs) do
            local nah = #(g.poller or {}) > 0 and abstand(g) < L.Ladeabstand
            local w = welt[id]
            if nah and (not w or w.sig ~= signatur(g.poller)) then aufbauen(id, g)
            elseif not nah and w then abbauen(id)
            elseif w and w.unten ~= (g.unten == true) then fahren(id, g.unten == true) end -- Zustand abgleichen, falls ein Ereignis fehlte
            if nah and welt[id] then kartenPollerAusblenden(welt[id]) end
        end
        for id in pairs(welt) do if not gs[id] then abbauen(id) end end
        local id = naechste()
        if id and not radial then
            lib.addRadialItem({ id = 'ds_poller', icon = 'road-barrier', label = 'Poller', onSelect = function() local n = naechste() if n then schalten(n) end end })
            radial = true
        elseif not id and radial then
            lib.removeRadialItem('ds_poller')
            radial = false
        end
        Wait(1000)
    end
end)

-- /pollerinfo (Team): Zustand und Positionen der Poller in der Nähe (F8 + Markierungen 15 s)
RegisterCommand('pollerinfo', function()
    local bis = GetGameTimer() + 15000
    for id, w in pairs(welt) do
        local g = gruppen()[id] or {}
        print(('[ds_poller] Gruppe %s „%s“: %s, %d Objekte'):format(id, tostring(g.name), g.unten and 'UNTEN' or 'oben', #w.ents))
        for k, e in pairs(w.ents) do
            local c = GetEntityCoords(e)
            print(('[ds_poller]   %d: Objekt %d %s bei %.2f, %.2f, %.2f (oben %.2f), sichtbar=%s'):format(k, e, DoesEntityExist(e) and 'ok' or 'FEHLT',
                c.x, c.y, c.z, w.basis[k].z, tostring(IsEntityVisible(e))))
        end
    end
    CreateThread(function()
        while GetGameTimer() < bis do
            for _, w in pairs(welt) do
                for k, b in pairs(w.basis) do
                    DrawMarker(0, b.x, b.y, b.z + 1.2, 0, 0, 0, 0, 0, 0, 0.3, 0.3, 0.3, 255, 122, 69, 200, true, false, 2, false, nil, nil, false)
                end
            end
            Wait(0)
        end
    end)
end, false)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for id in pairs(welt) do abbauen(id) end
end)

---------------------------------------------------------------------------
-- Einrichten (/poller, Team)
---------------------------------------------------------------------------

local menue -- forward

---Vorhandenen Poller der Karte anvisieren (LMB übernehmen, RMB abbrechen)
local function anvisieren()
    lib.showTextUI('Poller anvisieren  \n[LMB] übernehmen  \n[RMB] abbrechen', { icon = 'crosshairs' })
    local letzte = 0
    while true do
        DisablePlayerFiring(cache.playerId, true)
        DisableControlAction(0, 24, true)
        DisableControlAction(0, 25, true)
        local hit, e, c = lib.raycast.cam(16, 4, 30)
        if letzte ~= e and letzte ~= 0 and DoesEntityExist(letzte) then SetEntityDrawOutline(letzte, false) end
        letzte = 0
        if hit and e and e > 0 and GetEntityType(e) == 3 then
            SetEntityDrawOutline(e, true)
            letzte = e
            if IsDisabledControlJustPressed(0, 24) then
                SetEntityDrawOutline(e, false)
                lib.hideTextUI()
                local p = GetEntityCoords(e)
                return { x = p.x, y = p.y, z = p.z, w = GetEntityHeading(e), model = GetEntityArchetypeName(e), hash = GetEntityModel(e) }
            end
        elseif hit and c then
            DrawMarker(28, c.x, c.y, c.z, 0, 0, 0, 0, 0, 0, 0.15, 0.15, 0.15, 255, 60, 60, 120, false, false, 0, false, false, false, false)
        end
        if IsDisabledControlJustPressed(0, 25) then
            if letzte ~= 0 then SetEntityDrawOutline(letzte, false) end
            lib.hideTextUI()
            return nil
        end
        Wait(0)
    end
end

local function gruppeMenue(id)
    local g = gruppen()[id]
    if not g then return menue() end
    local function antwort(ok, msg, weiter)
        notify(msg or (ok and 'Gespeichert.' or 'Nicht möglich.'), ok and 'success' or 'error')
        SetTimeout(300, function() if weiter then weiter() end end)
    end
    local jobsText = {}
    for job, rang in pairs(g.jobs or {}) do jobsText[#jobsText + 1] = rang > 0 and ('%s:%d'):format(job, rang) or job end
    local options = {
        { title = ('%d Poller · %s'):format(#g.poller, g.unten and 'unten' or 'oben'), description = 'Berechtigt: ' .. (next(jobsText) and table.concat(jobsText, ', ') or 'niemand'), icon = 'circle-info', disabled = true },
        { title = 'Vorhandenen Poller übernehmen', description = 'Festen Poller der Karte anvisieren: er wird ausgeblendet und durch einen beweglichen ersetzt', icon = 'crosshairs', onSelect = function()
            local p = anvisieren()
            if not p then return gruppeMenue(id) end
            if not p.model or p.model == '' then return antwort(false, 'Modellname des Objekts nicht lesbar – „Neuen Poller hier setzen“ nutzen.', function() gruppeMenue(id) end) end
            p.ersetzt = true
            antwort(lib.callback.await('ds_poller:server:pollerHinzufuegen', false, id, p), ('Poller übernommen (%s).'):format(p.model), function() gruppeMenue(id) end)
        end },
        { title = 'Neuen Poller hier setzen', description = ('Modell %s an deiner Position, Blickrichtung zählt'):format(L.Modell), icon = 'plus', onSelect = function()
            local input = lib.inputDialog('Neuer Poller', { { type = 'input', label = 'Modell', default = L.Modell, required = true } })
            if not input then return gruppeMenue(id) end
            if not IsModelInCdimage(joaat(input[1])) then return antwort(false, 'Unbekanntes Modell.', function() gruppeMenue(id) end) end
            local c = GetEntityCoords(cache.ped)
            local ok, boden = GetGroundZFor_3dCoord(c.x, c.y, c.z + 1.0, false)
            antwort(lib.callback.await('ds_poller:server:pollerHinzufuegen', false, id,
                { x = c.x, y = c.y, z = ok and boden or c.z - 1.0, w = GetEntityHeading(cache.ped), model = input[1] }), nil, function() gruppeMenue(id) end)
        end },
        { title = 'Nächsten Poller entfernen', icon = 'trash', onSelect = function()
            local c, best, bd = GetEntityCoords(cache.ped), nil, 5.0
            for i, p in ipairs(g.poller) do
                local d = #(c - vec3(p.x, p.y, p.z))
                if d < bd then best, bd = i, d end
            end
            if not best then return antwort(false, 'Kein Poller dieser Gruppe innerhalb von 5 m.', function() gruppeMenue(id) end) end
            antwort(lib.callback.await('ds_poller:server:pollerEntfernen', false, id, best), 'Poller entfernt.', function() gruppeMenue(id) end)
        end },
        { title = 'Name / berechtigte Jobs ändern', icon = 'user-shield', onSelect = function()
            local input = lib.inputDialog(g.name, {
                { type = 'input', label = 'Name', default = g.name, required = true },
                { type = 'input', label = 'Jobs (Komma, optional :Mindestrang)', default = table.concat(jobsText, ', '), description = 'z. B. police, bcso, sasp:2' },
            })
            if not input then return gruppeMenue(id) end
            antwort(lib.callback.await('ds_poller:server:gruppeAendern', false, id, input[1], input[2]), nil, function() gruppeMenue(id) end)
        end },
        { title = 'Testen: hoch/runter', icon = 'arrows-up-down', onSelect = function() schalten(id) end },
        { title = 'Gruppe löschen', icon = 'ban', onSelect = function()
            if lib.alertDialog({ header = 'Löschen', content = ('Gruppe **%s** mit allen Pollern löschen?'):format(g.name), centered = true, cancel = true }) ~= 'confirm' then return gruppeMenue(id) end
            antwort(lib.callback.await('ds_poller:server:gruppeLoeschen', false, id), 'Gruppe gelöscht.', menue)
        end },
    }
    lib.registerContext({ id = 'ds_poller_gruppe', title = g.name, menu = 'ds_poller', options = options })
    lib.showContext('ds_poller_gruppe')
end

menue = function()
    local options = {
        { title = 'Neue Poller-Gruppe', description = 'Poller, die zusammen fahren (z. B. „Revier Einfahrt“)', icon = 'plus', onSelect = function()
            local input = lib.inputDialog('Neue Poller-Gruppe', {
                { type = 'input', label = 'Name', placeholder = 'Revier Einfahrt', required = true },
                { type = 'input', label = 'Berechtigte Jobs (Komma, optional :Mindestrang)', default = L.StandardJobs },
            })
            if not input then return menue() end
            local ok, id = lib.callback.await('ds_poller:server:gruppeAnlegen', false, input[1], input[2])
            if not ok then return notify(id or 'Nicht möglich.', 'error') end
            SetTimeout(300, function() gruppeMenue(id) end)
        end },
    }
    local liste = {}
    for id, g in pairs(gruppen()) do liste[#liste + 1] = { id = id, g = g } end
    table.sort(liste, function(a, b) return a.g.name < b.g.name end)
    for _, e in ipairs(liste) do
        local d = abstand(e.g)
        options[#options + 1] = { title = e.g.name, description = ('%d Poller · %s%s'):format(#e.g.poller, e.g.unten and 'unten' or 'oben', d < math.huge and (' · %d m entfernt'):format(math.floor(d)) or ''),
            icon = 'road-barrier', arrow = true, onSelect = function() gruppeMenue(e.id) end }
    end
    lib.registerContext({ id = 'ds_poller', title = 'Versenkbare Poller', options = options })
    lib.showContext('ds_poller')
end

RegisterNetEvent('ds_poller:client:menue', function()
    if GetInvokingResource() then return end
    menue()
end)
