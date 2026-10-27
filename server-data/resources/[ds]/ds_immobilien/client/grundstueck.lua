-- Grundstück (Client): Grenze ziehen (Makler/Admin) und anzeigen, Tore (Türsystem, Fernbedienung), Welt-Objekte ausblenden

local TOR_TEMPO = 2.0 -- Geschwindigkeit, mit der Tore selbst auf- und zufahren (ox_doorlock: 10 = sehr schnell)
local G = Config.Grundstueck
local function notify(msg, kind) lib.notify({ title = 'Grundstück', description = msg, type = kind or 'inform', duration = 7000 }) end

---------------------------------------------------------------------------
-- Zeichnen
---------------------------------------------------------------------------

local function linie(a, b, z1, z2, r, g, bl, al)
    DrawLine(a.x, a.y, z1, b.x, b.y, z2, r, g, bl, al)
    DrawLine(a.x, a.y, z1 + 0.6, b.x, b.y, z2 + 0.6, r, g, bl, math.floor(al * 0.6))
end

local function pfosten(p, z, r, g, b)
    DrawLine(p.x, p.y, z, p.x, p.y, z + 1.6, r, g, b, 230)
    DrawMarker(28, p.x, p.y, z + 1.6, 0, 0, 0, 0, 0, 0, 0.12, 0.12, 0.12, r, g, b, 200, false, false, 2, false, nil, nil, false)
end

---Grenzlinie zeichnen (ein Frame). Höhe je Ecke: eigene z oder Bodenhöhe der Grenze
local function grenzeZeichnen(punkte, z, r, g, b)
    for i, p in ipairs(punkte) do
        local q = punkte[i % #punkte + 1]
        local z1, z2 = (p.z or z) + 0.05, (q.z or z) + 0.05
        linie(p, q, z1, z2, r, g, b, 220)
        pfosten(p, z1, r, g, b)
    end
end

local zeigen = {} -- [immoId] = Ende (GameTimer)
local zeigenLaeuft = false

---Grenze eines Grundstücks für einige Sekunden anzeigen
function GrenzeZeigen(id, sek)
    zeigen[id] = GetGameTimer() + (sek or 30) * 1000
    if zeigenLaeuft then return end
    zeigenLaeuft = true
    CreateThread(function()
        while next(zeigen) do
            local jetzt = GetGameTimer()
            for i, ende in pairs(zeigen) do
                local o = Objekte[i]
                local g = o and Grenze.normalisieren(o.garten)
                if not g or jetzt > ende then zeigen[i] = nil
                else grenzeZeichnen(g.punkte, g.z, 62, 224, 143) end
            end
            Wait(0)
        end
        zeigenLaeuft = false
    end)
end

---------------------------------------------------------------------------
-- Grenze ziehen (Makler/Admin): Ecken der Reihe nach ablaufen
---------------------------------------------------------------------------

local zieht = false

function GrenzeZiehen(id)
    if zieht then return end
    local o = Objekte[id]
    if not o then return end
    zieht = true
    local punkte = {}
    local function hilfe()
        local f = #punkte >= 3 and Grenze.flaeche(punkte) or 0
        lib.showTextUI(('Grundstücksgrenze #%d – Ecke für Ecke ablaufen  \n%d Ecken · %d m²  \n[E] Ecke setzen · [Rücktaste] letzte Ecke weg · [Enter] fertig · [X] abbrechen')
            :format(id, #punkte, math.floor(f)), { icon = 'draw-polygon' })
    end
    hilfe()
    CreateThread(function()
        local fertig = false
        while zieht do
            local c = GetEntityCoords(cache.ped)
            local fuss = c.z - 1.0
            DisableControlAction(0, 177, true)
            DisableControlAction(0, 73, true)
            -- Nachbargrundstücke rot zur Orientierung
            for _, n in pairs(Objekte) do
                local ng = n.id ~= id and Grenze.normalisieren(n.garten)
                if ng and #(vec2(c.x, c.y) - vec2(ng.x, ng.y)) < ng.r + 80.0 then grenzeZeichnen(ng.punkte, ng.z, 255, 92, 108) end
            end
            -- gesetzte Ecken + Vorschau zur aktuellen Position
            for i, p in ipairs(punkte) do
                pfosten(p, p.z, 255, 122, 69)
                if punkte[i + 1] then linie(p, punkte[i + 1], p.z + 0.05, punkte[i + 1].z + 0.05, 255, 122, 69, 230) end
            end
            if #punkte > 0 then
                local last = punkte[#punkte]
                linie(last, c, last.z + 0.05, fuss + 0.05, 238, 241, 246, 200)
                if #punkte >= 2 then linie(c, punkte[1], fuss + 0.05, punkte[1].z + 0.05, 238, 241, 246, 90) end
            end
            DrawMarker(1, c.x, c.y, fuss, 0, 0, 0, 0, 0, 0, 0.5, 0.5, 0.25, 238, 241, 246, 150, false, false, 2, false, nil, nil, false)

            if IsControlJustPressed(0, 38) then
                if #punkte >= G.maxPunkte then notify(('Höchstens %d Ecken.'):format(G.maxPunkte), 'error')
                elseif o.tuer and #(vec2(c.x, c.y) - vec2(o.tuer.x, o.tuer.y)) > G.maxAbstandTuer then notify(('Zu weit von der Haustür (max. %d m).'):format(math.floor(G.maxAbstandTuer)), 'error')
                else
                    punkte[#punkte + 1] = { x = c.x, y = c.y, z = fuss }
                    PlaySoundFrontend(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
                    hilfe()
                end
            elseif IsDisabledControlJustPressed(0, 177) and #punkte > 0 then
                punkte[#punkte] = nil
                hilfe()
            elseif IsControlJustPressed(0, 191) then
                if #punkte < G.minPunkte then notify(('Mindestens %d Ecken.'):format(G.minPunkte), 'error')
                elseif Grenze.selbstSchnitt(punkte) then notify('Die Linie kreuzt sich selbst – Ecken der Reihe nach ablaufen.', 'error')
                else fertig = true break end
            elseif IsDisabledControlJustPressed(0, 73) then
                break
            end
            Wait(0)
        end
        zieht = false
        lib.hideTextUI()
        if not fertig then return notify('Abgebrochen – die Grenze bleibt wie sie war.') end
        local f = math.floor(Grenze.flaeche(punkte))
        if lib.alertDialog({ header = 'Grundstücksgrenze speichern?', centered = true, cancel = true,
            content = ('%d Ecken, **%d m²**.\n\nDer Besitzer kann innerhalb dieser Grenze Gartenmöbel stellen, Tore abschließen und einzelne Objekte entfernen.'):format(#punkte, f) }) ~= 'confirm' then return end
        local ok, msg = lib.callback.await('ds_immo:server:bearbeiten', false, id, 'garten', punkte)
        notify(msg or (ok and 'Gespeichert.' or 'Nicht möglich.'), ok and 'success' or 'error')
        if ok then GrenzeZeigen(id, 20) end
    end)
end

---------------------------------------------------------------------------
-- Zielen auf Welt-Objekte (Tor einrichten, Objekt entfernen)
---------------------------------------------------------------------------

local zielt = false

---Zielmodus: onWahl(entity, model, coords) wird bei [E] aufgerufen; mehrfach = nach der Wahl weiter zielen
---Welt-Objekte (keine Script-Objekte) im Umkreis, nach Abstand sortiert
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

---Zielmodus: onWahl(entity, model, coords) bei [E]; mehrfach = nach der Wahl weiter.
---Zielen mit der Kamera; trifft der Strahl kein Welt-Objekt, zählt das nächste Objekt am Zielpunkt.
---[Mausrad] oder [Bild↑][Bild↓] blättern durch alle Objekte in 10 m (für Tore, die schwer zu treffen sind), [Leertaste] zurück zum Zielen.
---(Tab geht nicht: ox_inventory belegt es über eine Tastenzuordnung, die sich nicht sperren lässt.)
local function zielen(text, mehrfach, onWahl)
    if zielt then return end
    zielt = true
    local liste, index, zuletzt, letzterText = nil, 1, nil, nil
    local function hilfe(info)
        local t = liste and ('%s  \nNahbereich: Objekt %d/%d%s  \n[Mausrad]/[Bild↑][Bild↓] blättern · [E] auswählen · [Leertaste] zurück zum Zielen · [Rücktaste] fertig'):format(text, index, #liste, info or '')
            or ('%s  \n[E] auswählen · [Mausrad]/[Bild↑][Bild↓] Objekte in der Nähe durchblättern · [Rücktaste] fertig%s'):format(text, info or '')
        if t ~= letzterText then lib.showTextUI(t, { icon = 'crosshairs' }) letzterText = t end
    end
    CreateThread(function()
        while zielt do
            DisableControlAction(0, 177, true)
            for _, c in ipairs({ 10, 11, 14, 15, 16, 17, 22 }) do DisableControlAction(0, c, true) end -- Bild↑/↓, Mausrad (Waffenwechsel), Leertaste
            local ent
            local vor = IsDisabledControlJustPressed(0, 11) or IsDisabledControlJustPressed(0, 14) or IsDisabledControlJustPressed(0, 16)
            local zurueckBl = IsDisabledControlJustPressed(0, 10) or IsDisabledControlJustPressed(0, 15) or IsDisabledControlJustPressed(0, 17)
            if (vor or zurueckBl) and not liste then
                liste, index = objekteUm(GetEntityCoords(cache.ped), 10.0), 1
                vor, zurueckBl = false, false
            end
            if liste and IsDisabledControlJustPressed(0, 22) then liste = nil end
            if liste then
                if #liste > 0 then
                    if vor then index = index % #liste + 1 end
                    if zurueckBl then index = (index - 2) % #liste + 1 end
                    ent = liste[index].obj
                    if not DoesEntityExist(ent) then ent = nil end
                end
            else
                local hit, e, ende = lib.raycast.cam(1 | 16, 4, 25.0)
                if hit and gueltig(e) then
                    ent = e
                elseif hit and ende then
                    local nah = objekteUm(ende, 2.0)[1]
                    ent = nah and nah.obj
                end
            end
            if zuletzt and zuletzt ~= ent and DoesEntityExist(zuletzt) then SetEntityDrawOutline(zuletzt, false) end
            if ent then
                SetEntityDrawOutline(ent, true)
                SetEntityDrawOutlineColor(255, 122, 69, 255)
                zuletzt = ent
                hilfe((' · %.1f m · Modell %d'):format(#(GetEntityCoords(ent) - GetEntityCoords(cache.ped)), GetEntityModel(ent)))
                if IsControlJustPressed(0, 38) then
                    local model, c = GetEntityModel(ent), GetEntityCoords(ent)
                    SetEntityDrawOutline(ent, false)
                    print(('[ds_immobilien] gewähltes Objekt: Modell %d (0x%X) bei %.2f, %.2f, %.2f'):format(model, model & 0xFFFFFFFF, c.x, c.y, c.z))
                    onWahl(ent, model, c)
                    if not mehrfach then break end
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
-- Ausgeblendete Objekte und Tore anwenden (für alle Spieler)
---------------------------------------------------------------------------

local versteckt = {} -- [immoId] = { {model, x, y, z} }
local tore = {}      -- [immoId] = { { hash, t } }
local nahe = {}      -- Tore im Umkreis von 60 m (werden jeden Frame durchgesetzt)
local torZonen = {}  -- [immoId] = { zoneId }

local function torHash(id, i) return joaat(('ds_immo_tor_%d_%d'):format(id, i)) end

---Kennung des Tors im Türsystem: vorhandene Tür des Spiels übernehmen (z. B. Einfahrtstore von NPC-Häusern,
---die das Spiel nachts selbst verriegelt), sonst eigene anlegen. eigen = von uns angelegt (beim Aufräumen entfernen)
local function torAnmelden(id, i, t)
    local ok, gefunden, vorhanden = pcall(DoorSystemFindExistingDoor, t.x + 0.0, t.y + 0.0, t.z + 0.0, t.model)
    if ok and gefunden and vorhanden and vorhanden ~= 0 then return vorhanden, false end
    local hash = torHash(id, i)
    AddDoorToSystem(hash, t.model, t.x + 0.0, t.y + 0.0, t.z + 0.0, false, false, false)
    return hash, true
end

---Zustand durchsetzen: zu = verriegelt und geschlossen, offen = entriegelt und aufgehalten (Schiebetore fahren auf)
---Bei „umgekehrt“ (spiegelverkehrt reagierende Spiel-Tore) werden die Befehle getauscht
local function torAnwenden(e)
    local h = e.hash
    if e.t.automatik then
        -- Automatik (z. B. Rolltore): aufgeschlossen öffnet das Spiel das Tor bei Annäherung selbst
        DoorSystemSetHoldOpen(h, false)
        DoorSystemSetAutomaticDistance(h, e.t.zu and 0.0 or 20.0, false, false)
        if e.t.zu then DoorSystemSetOpenRatio(h, 0.0, false, true) end
        DoorSystemSetDoorState(h, e.t.zu and 1 or 0, false, true)
        return
    end
    -- Ohne Auto-Geschwindigkeit fährt ein Tor nicht selbst, sondern lässt sich nur aufdrücken (wie bei ox_doorlock)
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

local torMenue -- forward

function GrundstueckAktualisieren(o)
    -- ausgeblendete Welt-Objekte
    for _, e in ipairs(versteckt[o.id] or {}) do RemoveModelHide(e.x, e.y, e.z, 0.75, e.model, false) end
    versteckt[o.id] = {}
    for _, e in ipairs(o.entfernt or {}) do
        CreateModelHideExcludingScriptObjects(e.x, e.y, e.z, 0.75, e.model, true)
        versteckt[o.id][#versteckt[o.id] + 1] = e
    end
    -- Tore im Türsystem des Spiels
    for _, t in ipairs(tore[o.id] or {}) do
        if t.eigen then
            if IsDoorRegisteredWithSystem(t.hash) then RemoveDoorFromSystem(t.hash) end
        else
            -- Tür des Spiels: wieder der Spiellogik überlassen
            DoorSystemSetHoldOpen(t.hash, false)
            DoorSystemSetDoorState(t.hash, 0, false, true)
        end
    end
    for _, z in ipairs(torZonen[o.id] or {}) do exports.ox_target:removeZone(z) end
    tore[o.id], torZonen[o.id] = {}, {}
    nahe = {} -- alte Einträge (alter Zustand) nicht weiter durchsetzen; die Schleife baut die Liste neu
    for i, t in ipairs(o.tore or {}) do
        local hash, eigen = torAnmelden(o.id, i, t)
        local e = { hash = hash, t = t, eigen = eigen }
        torAnwenden(e)
        tore[o.id][#tore[o.id] + 1] = e
        if #(GetEntityCoords(cache.ped) - vec3(t.x, t.y, t.z)) < 60.0 then nahe[#nahe + 1] = e end
        torZonen[o.id][#torZonen[o.id] + 1] = exports.ox_target:addSphereZone({ coords = vec3(t.x, t.y, t.z), radius = 1.6, options = { {
            name = ('ds_immo_tor_%d_%d'):format(o.id, i), icon = t.zu and 'fa-solid fa-lock-open' or 'fa-solid fa-lock', distance = 3.0,
            label = t.zu and 'Tor öffnen (aufschließen)' or 'Tor schließen und abschließen',
            canInteract = function() return ImmoRolle(o.id) ~= nil end,
            onSelect = function()
                local ok, msg = lib.callback.await('ds_immo:server:torSchalten', false, o.id, i)
                if msg then notify(msg, ok and 'success' or 'error') end
            end,
        } } })
    end
end

-- Spiellogik (z. B. Nachtverriegelung an NPC-Häusern) überschreibt sonst den Zustand: in der Nähe regelmäßig neu setzen
CreateThread(function()
    while true do
        local hier = GetEntityCoords(cache.ped)
        local l = {}
        for _, liste in pairs(tore) do
            for _, e in ipairs(liste) do
                local d = #(hier - vec3(e.t.x, e.t.y, e.t.z))
                if d < 80.0 then torAnwenden(e) end
                if d < 60.0 then l[#l + 1] = e end
            end
        end
        nahe = l
        Wait(2000)
    end
end)

-- Nachts verriegelt das Spiel die Einfahrtstore der NPC-Villen fortlaufend selbst – das „gilt nur in diesem Frame“-
-- Kommando des Türsystems hat Vorrang: 5 = offen halten, 4 = verriegeln (Richtung „umgekehrt“ beachtet)
CreateThread(function()
    while true do
        if #nahe > 0 then
            for _, e in ipairs(nahe) do
                local zu = e.t.zu ~= (e.t.umgekehrt == true)
                if not e.t.automatik and IsDoorRegisteredWithSystem(e.hash) then DoorSystemSetDoorState(e.hash, zu and 4 or 5, false, false) end
            end
            Wait(0)
        else
            Wait(500)
        end
    end
end)

function GrundstueckEntfernt(id)
    GrundstueckAktualisieren({ id = id })
    zeigen[id] = nil
end

-- Fernbedienung: nächstes eigenes Tor in Reichweite (auch aus dem Fahrzeug)
lib.addKeybind({
    name = 'ds_immo_tor', description = 'Grundstückstor öffnen/schließen (Fernbedienung)', defaultKey = 'HOME',
    onPressed = function()
        local c = GetEntityCoords(cache.ped)
        local best, bestD
        for id, liste in pairs(tore) do
            if ImmoRolle(id) then
                for i, e in ipairs(liste) do
                    local d = #(c - vec3(e.t.x, e.t.y, e.t.z))
                    if d <= G.torReichweite and (not bestD or d < bestD) then best, bestD = { id = id, i = i }, d end
                end
            end
        end
        if not best then return end
        local ok, msg = lib.callback.await('ds_immo:server:torSchalten', false, best.id, best.i)
        if msg then notify(msg, ok and 'success' or 'error') end
        if ok then PlaySoundFrontend(-1, 'Remote_Control_Fob', 'PI_Menu_Sounds', true) end
    end,
})

---------------------------------------------------------------------------
-- Menü „Grundstück“ (Eigentümer, Makler)
---------------------------------------------------------------------------

torMenue = function(id)
    local o = Objekte[id]
    if not o then return end
    local opts = {}
    for i, t in ipairs(o.tore or {}) do
        local d = #(GetEntityCoords(cache.ped) - vec3(t.x, t.y, t.z))
        opts[#opts + 1] = { title = ('Tor %d – %s'):format(i, t.zu and 'abgeschlossen' or 'offen'),
            description = ('%.0f m entfernt%s'):format(d, t.umgekehrt and ' · Richtung umgekehrt' or ''),
            icon = t.zu and 'lock' or 'lock-open', arrow = true, onSelect = function()
                lib.registerContext({ id = 'ds_immo_tor', title = ('Tor %d'):format(i), menu = 'ds_immo_tore', options = {
                    { title = t.automatik and 'Modus: Automatik' or 'Modus: Offen halten', icon = t.automatik and 'wand-magic-sparkles' or 'hand',
                        description = t.automatik and 'Aufgeschlossen öffnet sich das Tor bei Annäherung. Umschalten auf „Offen halten“ (Schiebetore).'
                            or 'Aufgeschlossen fährt das Tor ganz auf und bleibt offen. Umschalten auf Automatik (Rolltore, die sich bei Annäherung öffnen).',
                        onSelect = function()
                            local ok, msg = lib.callback.await('ds_immo:server:torModus', false, id, i)
                            notify(msg, ok and 'success' or 'error')
                        end },
                    { title = 'Richtung umkehren', icon = 'right-left',
                        description = 'Falls das Tor offen steht, obwohl es „abgeschlossen“ meldet (manche Schiebetore reagieren spiegelverkehrt).',
                        onSelect = function()
                            local ok, msg = lib.callback.await('ds_immo:server:torUmkehren', false, id, i)
                            notify(msg, ok and 'success' or 'error')
                        end },
                    { title = 'Austragen', icon = 'trash', description = 'Wird wieder ein normales Tor, das jeder öffnen kann.', onSelect = function()
                        if lib.alertDialog({ header = 'Tor austragen?', content = 'Es ist dann ein normales Tor, das jeder öffnen kann.', cancel = true, centered = true }) ~= 'confirm' then return end
                        local ok, msg = lib.callback.await('ds_immo:server:torEntfernen', false, id, i)
                        notify(msg, ok and 'success' or 'error')
                    end },
                } })
                lib.showContext('ds_immo_tor')
            end }
    end
    if #opts == 0 then opts[1] = { title = 'Noch keine Tore eingerichtet', disabled = true } end
    lib.registerContext({ id = 'ds_immo_tore', title = 'Tore', menu = 'ds_immo_grundstueck', options = opts })
    lib.showContext('ds_immo_tore')
end

local function entferntMenue(id)
    local o = Objekte[id]
    if not o then return end
    local opts = {}
    local c = GetEntityCoords(cache.ped)
    for i, e in ipairs(o.entfernt or {}) do
        opts[#opts + 1] = { title = ('Objekt %d'):format(i), description = ('%.0f m entfernt · Klicken: wiederherstellen'):format(#(c - vec3(e.x, e.y, e.z))), icon = 'rotate-left',
            onSelect = function()
                local ok, msg = lib.callback.await('ds_immo:server:objektZurueck', false, id, i)
                notify(msg, ok and 'success' or 'error')
            end }
    end
    if #opts == 0 then opts[1] = { title = 'Nichts entfernt', disabled = true } end
    lib.registerContext({ id = 'ds_immo_entfernt', title = 'Entfernte Objekte', menu = 'ds_immo_grundstueck', options = opts })
    lib.showContext('ds_immo_entfernt')
end

---Grundstücks-Menü (aus dem Tür-Menü)
function GrundstueckMenue(id, makler)
    local o = Objekte[id]
    if not o then return end
    local g = Grenze.normalisieren(o.garten)
    local opts = {
        { title = 'Grenze anzeigen', description = g and ('%d m² · 30 Sekunden sichtbar'):format(math.floor(g.flaeche or Grenze.flaeche(g.punkte))) or 'Keine Grenze gezogen',
            icon = 'draw-polygon', disabled = not g, onSelect = function() GrenzeZeigen(id, 30) end },
    }
    if makler then
        opts[#opts + 1] = { title = g and 'Grenze neu ziehen' or 'Grenze ziehen', description = 'Ecke für Ecke ablaufen und mit [E] setzen', icon = 'pen-ruler', onSelect = function() GrenzeZiehen(id) end }
        if g then opts[#opts + 1] = { title = 'Grenze entfernen', icon = 'trash', onSelect = function()
            if lib.alertDialog({ header = 'Grenze entfernen?', content = 'Gartenmöbel, Tore und entfernte Objekte bleiben gespeichert, sind aber ohne Grenze nicht mehr bearbeitbar.', cancel = true, centered = true }) ~= 'confirm' then return end
            local ok, msg = lib.callback.await('ds_immo:server:bearbeiten', false, id, 'gartenEntfernen')
            notify(msg, ok and 'success' or 'error')
        end } end
    end
    if g then
        opts[#opts + 1] = { title = 'Tor einrichten', description = 'Auf ein Tor zielen – oder mit dem Mausrad durch die Objekte in der Nähe blättern', icon = 'dungeon', onSelect = function()
            GrenzeZeigen(id, 60)
            zielen('Auf das Tor zielen', false, function(_, model, c)
                -- Probe: ist das Objekt im Spiel eine bewegliche Tür/ein Tor? (sonst wirkt Abschließen nicht)
                local probe = joaat('ds_immo_torprobe')
                local tuer = true
                pcall(function()
                    local gefunden = DoorSystemFindExistingDoor(c.x, c.y, c.z, model)
                    if gefunden then tuer = true return end -- vom Spiel schon als Tür geführt
                    AddDoorToSystem(probe, model, c.x, c.y, c.z, false, false, false)
                    Wait(400)
                    tuer = DoorSystemGetIsPhysicsLoaded(probe)
                    RemoveDoorFromSystem(probe)
                end)
                if not tuer and lib.alertDialog({ header = 'Kein bewegliches Tor?', centered = true, cancel = true,
                    content = ('Das gewählte Objekt (Modell %d) ist im Spiel vermutlich **keine bewegliche Tür**. Abschließen hat dann keine Wirkung.\n\nTrotzdem einrichten?'):format(model) }) ~= 'confirm' then return end
                local ok, msg = lib.callback.await('ds_immo:server:torRegistrieren', false, id, { model = model, x = c.x, y = c.y, z = c.z })
                notify(msg, ok and 'success' or 'error')
            end)
        end }
        opts[#opts + 1] = { title = ('Tore verwalten (%d)'):format(#(o.tore or {})), icon = 'lock', arrow = true, onSelect = function() torMenue(id) end }
        opts[#opts + 1] = { title = 'Objekte entfernen', description = 'Büsche, Mülltonnen, Zaunteile … – auf das Objekt zielen', icon = 'eraser', onSelect = function()
            GrenzeZeigen(id, 120)
            zielen('Auf das Objekt zielen, das verschwinden soll', true, function(_, model, c)
                if not Grenze.enthaelt(o.garten, c, 0.5) then return notify('Das steht nicht auf dem Grundstück.', 'error') end
                local ok, msg = lib.callback.await('ds_immo:server:objektAusblenden', false, id, { model = model, x = c.x, y = c.y, z = c.z })
                notify(msg, ok and 'success' or 'error')
            end)
        end }
        opts[#opts + 1] = { title = ('Entfernte Objekte (%d)'):format(#(o.entfernt or {})), description = 'Wiederherstellen', icon = 'rotate-left', arrow = true, onSelect = function() entferntMenue(id) end }
    end
    lib.registerContext({ id = 'ds_immo_grundstueck', title = ('Grundstück · %s'):format(o.name), menu = 'ds_immo_tuer', options = opts })
    lib.showContext('ds_immo_grundstueck')
end

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    zieht, zielt = false, false
    local ids = {}
    for id in pairs(versteckt) do ids[id] = true end
    for id in pairs(tore) do ids[id] = true end
    for id in pairs(ids) do GrundstueckAktualisieren({ id = id }) end
end)
