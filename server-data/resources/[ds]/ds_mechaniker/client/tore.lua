-- Werkstatt-Tore (Client): auf das Tor zielen und eintragen, Zustand im Türsystem des Spiels durchsetzen,
-- öffnen/schließen per ox_target oder Fernbedienung. Die Prüfung, wer darf, macht der Server.
-- Zielen und Türsystem wie bei den Grundstückstoren (ds_immobilien/client/grundstueck.lua).

local TOR_TEMPO = 2.0 -- Geschwindigkeit, mit der Tore selbst auf- und zufahren (ox_doorlock: 10 = sehr schnell)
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
                    onWahl(GetEntityModel(ent), GetEntityCoords(ent))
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
-- Zustand anwenden (alle Spieler)
---------------------------------------------------------------------------

local aktiv = {}   -- { { wid, i, t, hash, eigen } }
local zonen = {}

local function torAnmelden(wid, i, t)
    local ok, gefunden, vorhanden = pcall(DoorSystemFindExistingDoor, t.x + 0.0, t.y + 0.0, t.z + 0.0, t.model)
    if ok and gefunden and vorhanden and vorhanden ~= 0 then return vorhanden, false end
    local hash = joaat(('ds_werkstatt_tor_%s_%d'):format(wid, i))
    AddDoorToSystem(hash, t.model, t.x + 0.0, t.y + 0.0, t.z + 0.0, false, false, false)
    return hash, true
end

local AUTO_ABSTAND = 20.0 -- Automatik: Tor öffnet sich (Spiel-Logik der Rolltore), wenn jemand so nah kommt

local function anwenden(e)
    local h = e.hash
    if not e.t.halten then
        -- Automatik (Standard): aufgeschlossen öffnet das Spiel das Rolltor bei Annäherung selbst, abgeschlossen bleibt es zu
        DoorSystemSetHoldOpen(h, false)
        if e.t.zu then
            DoorSystemSetAutomaticDistance(h, 0.0, false, false)
            DoorSystemSetOpenRatio(h, 0.0, false, true)
            DoorSystemSetDoorState(h, 1, false, true)
        else
            DoorSystemSetAutomaticDistance(h, AUTO_ABSTAND, false, false)
            DoorSystemSetDoorState(h, 0, false, true)
        end
        return
    end
    -- „Offen halten“: Tor fährt ganz auf und bleibt offen (Schiebetore u. Ä.); ohne Auto-Geschwindigkeit ließe es sich nur aufdrücken
    DoorSystemSetAutomaticRate(h, TOR_TEMPO, false, false)
    if e.t.zu ~= (e.t.umgekehrt == true) then
        DoorSystemSetHoldOpen(h, false)
        DoorSystemSetOpenRatio(h, 0.0, false, true)
        DoorSystemSetDoorState(h, 1, false, true)
    else
        DoorSystemSetDoorState(h, 0, false, true)
        DoorSystemSetHoldOpen(h, true)
        DoorSystemSetOpenRatio(h, 1.0, false, true)
    end
end

local function schalten(wid, i)
    local ok, msg = lib.callback.await('ds_mechaniker:server:torSchalten', false, wid, i)
    if msg then tNotify(msg, ok and 'success' or 'error') end
    return ok
end

local function aufbauen()
    for _, e in ipairs(aktiv) do
        if e.eigen then
            if IsDoorRegisteredWithSystem(e.hash) then RemoveDoorFromSystem(e.hash) end
        else
            DoorSystemSetHoldOpen(e.hash, false)
            DoorSystemSetDoorState(e.hash, 0, false, true)
        end
    end
    for _, z in ipairs(zonen) do exports.ox_target:removeZone(z) end
    aktiv, zonen = {}, {}
    for wid, liste in pairs(GlobalState.ds_werkstatt_tore or {}) do
        for i, t in ipairs(liste) do
            local hash, eigen = torAnmelden(wid, i, t)
            local e = { wid = wid, i = i, t = t, hash = hash, eigen = eigen }
            anwenden(e)
            aktiv[#aktiv + 1] = e
            zonen[#zonen + 1] = exports.ox_target:addSphereZone({ coords = vec3(t.x, t.y, t.z), radius = 1.6, options = { {
                name = ('ds_werkstatt_tor_%s_%d'):format(wid, i), distance = 3.0,
                icon = t.zu and 'fa-solid fa-lock-open' or 'fa-solid fa-lock',
                label = t.zu and 'Werkstatttor öffnen' or 'Werkstatttor schließen',
                canInteract = function() return IsMechanicOnDuty() or verwalter[wid] == true end,
                onSelect = function() schalten(wid, i) end,
            } } })
        end
    end
end

CreateThread(function()
    while GetResourceState('ox_target') ~= 'started' do Wait(500) end
    aufbauen()
end)
AddStateBagChangeHandler('ds_werkstatt_tore', 'global', function() SetTimeout(0, aufbauen) end)

-- Spiellogik überschreibt sonst den Zustand: in der Nähe regelmäßig neu setzen
CreateThread(function()
    while true do
        local hier = GetEntityCoords(cache.ped)
        local nah = false
        for _, e in ipairs(aktiv) do
            local d = #(hier - vec3(e.t.x, e.t.y, e.t.z))
            if d < 80.0 then anwenden(e) end
            if d < 60.0 then nah = true end
        end
        Wait(nah and 1000 or 3000)
    end
end)

-- Fernbedienung: nächstes Werkstatttor in Reichweite (auch aus dem Fahrzeug)
lib.addKeybind({
    name = 'ds_werkstatt_tor', description = 'Werkstatttor öffnen/schließen (Fernbedienung)', defaultKey = T.taste,
    onPressed = function()
        if not IsMechanicOnDuty() and not next(verwalter) then return end
        local c = GetEntityCoords(cache.ped)
        local best, bestD
        for _, e in ipairs(aktiv) do
            local d = #(c - vec3(e.t.x, e.t.y, e.t.z))
            if d <= T.reichweite and (not bestD or d < bestD) then best, bestD = e, d end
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
            zielen(function(model, c)
                local ok, msg = lib.callback.await('ds_mechaniker:server:torEintragen', false, w.id, { model = model, x = c.x, y = c.y, z = c.z })
                tNotify(msg, ok and 'success' or 'error')
            end)
        end },
    }
    local hier = GetEntityCoords(cache.ped)
    for i, t in ipairs(liste) do
        opts[#opts + 1] = { title = ('Tor %d – %s'):format(i, t.zu and 'abgeschlossen' or 'offen'), arrow = true,
            description = ('%.0f m entfernt%s'):format(#(hier - vec3(t.x, t.y, t.z)), t.umgekehrt and ' · Richtung umgekehrt' or ''),
            icon = t.zu and 'lock' or 'lock-open', onSelect = function()
                lib.registerContext({ id = 'ds_mech_tor', title = ('Tor %d'):format(i), menu = 'ds_mech_tore', options = {
                    { title = t.zu and 'Öffnen' or 'Schließen', icon = t.zu and 'lock-open' or 'lock', onSelect = function() schalten(w.id, i) end },
                    { title = t.halten and 'Modus: Offen halten' or 'Modus: Automatik', icon = t.halten and 'hand' or 'wand-magic-sparkles',
                      description = t.halten and 'Aufgeschlossen fährt das Tor ganz auf und bleibt offen. Umschalten auf Automatik (öffnet bei Annäherung, z. B. Rolltore).'
                          or 'Aufgeschlossen öffnet sich das Tor bei Annäherung von selbst. Umschalten auf „Offen halten“ (z. B. Schiebetore).',
                      onSelect = function()
                        local ok, msg = lib.callback.await('ds_mechaniker:server:torAendern', false, w.id, i, 'modus')
                        tNotify(msg, ok and 'success' or 'error')
                    end },
                    { title = 'Richtung umkehren', icon = 'right-left', description = 'Nur „Offen halten“: falls das Tor offen steht, obwohl es „abgeschlossen“ meldet (manche Tore reagieren spiegelverkehrt).',
                      onSelect = function()
                        local ok, msg = lib.callback.await('ds_mechaniker:server:torAendern', false, w.id, i, 'umkehren')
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

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, e in ipairs(aktiv) do
        if e.eigen and IsDoorRegisteredWithSystem(e.hash) then RemoveDoorFromSystem(e.hash)
        elseif not e.eigen then DoorSystemSetHoldOpen(e.hash, false) DoorSystemSetDoorState(e.hash, 0, false, true) end
    end
end)
