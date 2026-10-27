-- Werkstatt-Tore (Client): auf das Tor zielen und eintragen; Tür, Animation und [E]-Bedienung übernimmt ox_doorlock.
-- Hier nur noch Fernbedienung [Pos1] und das Menü. Wer darf, prüft der Server (ox_doorlock-Hook).

local T = Config.Tore
local function tNotify(msg, kind) Notify(msg, kind, 'Werkstatt') end
local verwalter = {} -- [werkstattId] = true, wenn der Server das Einrichten erlaubt hat (nur für die Anzeige)

---------------------------------------------------------------------------
-- Zielen auf ein Tor
---------------------------------------------------------------------------

local zielt = false
local function objekteUm(c, radius)
    local l = {}
    for _, obj in ipairs(GetGamePool('CObject')) do
        if DoesEntityExist(obj) and not IsEntityAMissionEntity(obj) then
            local d = #(GetEntityCoords(obj) - c)
            if d <= radius then l[#l + 1] = { obj = obj, d = d } end
        end
    end
    table.sort(l, function(a, b) return a.d < b.d end)
    return l
end
local function gueltig(ent) return ent and ent ~= 0 and DoesEntityExist(ent) and GetEntityType(ent) == 3 and not IsEntityAMissionEntity(ent) end

---[E] wählt, [Mausrad]/[Bild↑][Bild↓] blättert durch Objekte in 10 m, [Leertaste] zurück zum Zielen, [Rücktaste] abbrechen
local function zielen(onWahl)
    if zielt then return end
    zielt = true
    local liste, index, zuletzt, letzterText = nil, 1, nil, nil
    local function hilfe(info)
        local t = liste and ('Tor wählen  \nNahbereich: Objekt %d/%d%s  \n[Mausrad]/[Bild↑][Bild↓] blättern · [E] auswählen · [Leertaste] zurück · [Rücktaste] abbrechen'):format(index, #liste, info or '')
            or ('Auf das Tor zielen  \n[E] auswählen · [Mausrad]/[Bild↑][Bild↓] Objekte in der Nähe · [Rücktaste] abbrechen%s'):format(info or '')
        if t ~= letzterText then lib.showTextUI(t, { icon = 'crosshairs' }) letzterText = t end
    end
    CreateThread(function()
        while zielt do
            DisableControlAction(0, 177, true)
            for _, c in ipairs({ 10, 11, 14, 15, 16, 17, 22 }) do DisableControlAction(0, c, true) end
            local ent
            local vor = IsDisabledControlJustPressed(0, 11) or IsDisabledControlJustPressed(0, 14) or IsDisabledControlJustPressed(0, 16)
            local zur = IsDisabledControlJustPressed(0, 10) or IsDisabledControlJustPressed(0, 15) or IsDisabledControlJustPressed(0, 17)
            if (vor or zur) and not liste then liste, index, vor, zur = objekteUm(GetEntityCoords(cache.ped), 10.0), 1, false, false end
            if liste and IsDisabledControlJustPressed(0, 22) then liste = nil end
            if liste then
                if #liste > 0 then
                    if vor then index = index % #liste + 1 end
                    if zur then index = (index - 2) % #liste + 1 end
                    ent = liste[index].obj
                    if not DoesEntityExist(ent) then ent = nil end
                end
            else
                local hit, e, ende = lib.raycast.cam(1 | 16, 4, 25.0)
                if hit and gueltig(e) then ent = e
                elseif hit and ende then local nah = objekteUm(ende, 2.0)[1] ent = nah and nah.obj end
            end
            if zuletzt and zuletzt ~= ent and DoesEntityExist(zuletzt) then SetEntityDrawOutline(zuletzt, false) end
            if ent then
                SetEntityDrawOutline(ent, true)
                SetEntityDrawOutlineColor(255, 122, 69, 255)
                zuletzt = ent
                hilfe((' · %.1f m'):format(#(GetEntityCoords(ent) - GetEntityCoords(cache.ped))))
                if IsControlJustPressed(0, 38) then
                    SetEntityDrawOutline(ent, false)
                    onWahl(GetEntityModel(ent), GetEntityCoords(ent), GetEntityHeading(ent))
                    break
                end
            else
                zuletzt = nil
                hilfe(liste and ' · keine Objekte in der Nähe' or nil)
            end
            if IsDisabledControlJustPressed(0, 177) then break end
            Wait(0)
        end
        if zuletzt and DoesEntityExist(zuletzt) then SetEntityDrawOutline(zuletzt, false) end
        zielt = false
        lib.hideTextUI()
    end)
end

---------------------------------------------------------------------------
-- Fernbedienung
---------------------------------------------------------------------------

local function schalten(wid, i)
    local ok, msg = lib.callback.await('ds_mechaniker:server:torSchalten', false, wid, i)
    if msg then tNotify(msg, ok and 'success' or 'error') end
    return ok
end

-- nächstes Werkstatttor in Reichweite (auch aus dem Fahrzeug)
lib.addKeybind({
    name = 'ds_werkstatt_tor', description = 'Werkstatttor öffnen/schließen (Fernbedienung)', defaultKey = T.taste,
    onPressed = function()
        if not IsMechanicOnDuty() and not next(verwalter) then return end
        local c = GetEntityCoords(cache.ped)
        local best, bestD
        for wid, l in pairs(GlobalState.ds_werkstatt_tore or {}) do
            for i, t in ipairs(l) do
                local d = #(c - vec3(t.x, t.y, t.z))
                if d <= T.reichweite and (not bestD or d < bestD) then best, bestD = { wid = wid, i = i }, d end
            end
        end
        if best and schalten(best.wid, best.i) then PlaySoundFrontend(-1, 'Remote_Control_Fob', 'PI_Menu_Sounds', true) end
    end,
})

---------------------------------------------------------------------------
-- Menü „Tore“ (Team, Werkstattleitung, Betreiber)
---------------------------------------------------------------------------

---Prüft beim Server, ob man hier Tore einrichten darf (merkt es sich für die Anzeige)
function WerkstattToreDarf(w)
    local darf = lib.callback.await('ds_mechaniker:server:toreDarf', false, w.id) == true
    verwalter[w.id] = darf or nil
    return darf
end

function WerkstattToreMenue(w, zurueck)
    if not WerkstattToreDarf(w) then return tNotify('Tore richtet die Werkstattleitung bzw. der Betreiber ein.', 'error') end
    local liste = (GlobalState.ds_werkstatt_tore or {})[w.id] or {}
    local opts = {
        { title = 'Tor eintragen', icon = 'crosshairs', description = ('Auf das Tor zielen und [E] drücken. Höchstens %d Tore.'):format(T.max),
          disabled = #liste >= T.max, onSelect = function()
            zielen(function(model, c, h)
                local ok, msg = lib.callback.await('ds_mechaniker:server:torEintragen', false, w.id, { model = model, x = c.x, y = c.y, z = c.z, h = h })
                tNotify(msg, ok and 'success' or 'error')
            end)
        end },
    }
    local hier = GetEntityCoords(cache.ped)
    for i, t in ipairs(liste) do
        opts[#opts + 1] = { title = ('Tor %d – %s'):format(i, t.zu and 'abgeschlossen' or 'offen'), arrow = true,
            description = ('%.0f m entfernt · %s'):format(#(hier - vec3(t.x, t.y, t.z)), t.halten and 'Offen halten' or 'Automatik'),
            icon = t.zu and 'lock' or 'lock-open', onSelect = function()
                lib.registerContext({ id = 'ds_mech_tor', title = ('Tor %d'):format(i), menu = 'ds_mech_tore', options = {
                    { title = t.zu and 'Öffnen' or 'Schließen', icon = t.zu and 'lock-open' or 'lock', onSelect = function() schalten(w.id, i) end },
                    { title = t.halten and 'Modus: Offen halten' or 'Modus: Automatik', icon = t.halten and 'hand' or 'wand-magic-sparkles',
                      description = t.halten and 'Aufgeschlossen bleibt das Tor offen stehen. Umschalten auf Automatik (Rolltor fährt selbst auf und zu).'
                          or 'Aufgeschlossen fährt das Rolltor selbst auf. Umschalten auf „Offen halten“ (z. B. Schiebetore).',
                      onSelect = function()
                        local ok, msg = lib.callback.await('ds_mechaniker:server:torAendern', false, w.id, i, 'modus')
                        tNotify(msg, ok and 'success' or 'error')
                    end },
                    { title = 'Austragen', icon = 'trash', description = 'Wird wieder ein normales Tor.', onSelect = function()
                        if lib.alertDialog({ header = 'Tor austragen?', content = 'Es ist dann wieder ein normales Tor, das jeder öffnen kann.', cancel = true, centered = true }) ~= 'confirm' then return end
                        local ok, msg = lib.callback.await('ds_mechaniker:server:torAendern', false, w.id, i, 'entfernen')
                        tNotify(msg, ok and 'success' or 'error')
                    end },
                } })
                lib.showContext('ds_mech_tor')
            end }
    end
    lib.registerContext({ id = 'ds_mech_tore', title = ('Tore · %s'):format(w.label), menu = zurueck, options = opts })
    lib.showContext('ds_mech_tore')
end
