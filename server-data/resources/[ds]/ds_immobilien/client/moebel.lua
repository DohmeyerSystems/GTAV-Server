-- Möbel: anzeigen (innen in der Instanz, Garten für alle), Einrichtungsmodus (Maus + Tasten + Zahlen-Editor),
-- Bilder per Link (DUI), Lager/Kleiderschrank, Möbelhaus und Katalog (NUI)

local KATALOG = {}
for _, m in ipairs(Config.Moebel) do KATALOG[m.key] = m end

---Möbel aus [mlo]/[dlc]-Paketen (vom Server über GlobalState)
local function zusatzUebernehmen(liste)
    for _, e in ipairs(liste or {}) do
        if not KATALOG[e.key] then
            KATALOG[e.key] = e
            Config.Moebel[#Config.Moebel + 1] = e
        end
    end
end
zusatzUebernehmen(GlobalState.ds_immo_zusatz)
AddStateBagChangeHandler('ds_immo_zusatz', 'global', function(_, _, wert) zusatzUebernehmen(wert) end)

local function notify(msg, kind) lib.notify({ title = 'Einrichten', description = msg, type = kind or 'inform', duration = 6000 }) end
local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end

local gespawnt = { innen = {}, garten = {} } -- innen: [mid] = eintrag; garten: [immoId] = { [mid] = eintrag }

---Steht drinnen ein Möbelstück mit dieser Eigenschaft (klima, kamin, roboter …)?
function ImmoInnenMoebelMit(flag)
    for _, e in pairs(gespawnt.innen) do
        local k = KATALOG[e.daten.key]
        if k and k[flag] then return true end
    end
    return false
end
local bilder = {}                             -- [schluessel] = { pos, rot, w, h, url, mid, immo, bereich }
local platzieren = nil                        -- laufender Platziermodus

---------------------------------------------------------------------------
-- Bilder (DUI auf einer Fläche, DrawSpritePoly)
---------------------------------------------------------------------------

local duis = {} -- url -> { dui, txd, tex, zuletzt }
local duiZaehler = 0

local function duiFuer(url)
    local d = duis[url]
    if d then d.zuletzt = GetGameTimer() return d end
    local anzahl = 0
    for _ in pairs(duis) do anzahl = anzahl + 1 end
    if anzahl >= Config.Bild.maxGleichzeitig then return nil end
    duiZaehler = duiZaehler + 1
    local dui = CreateDui(('nui://%s/html/bild.html#%s'):format(GetCurrentResourceName(), url), 1024, 1024)
    local txdName = ('ds_immo_bild_%d'):format(duiZaehler)
    local txd = CreateRuntimeTxd(txdName)
    CreateRuntimeTextureFromDuiHandle(txd, 'bild', GetDuiHandle(dui))
    d = { dui = dui, txd = txdName, tex = 'bild', zuletzt = GetGameTimer() }
    duis[url] = d
    return d
end

local function ecken(b, abstand)
    local h = math.rad(b.rot.z)
    local p = math.rad(b.rot.x or 0)
    local right = vec3(math.cos(h), math.sin(h), 0.0)
    local forward = vec3(-math.sin(h), math.cos(h), 0.0)
    local up = vec3(0.0, 0.0, math.cos(p)) - forward * math.sin(p)
    local c = vec3(b.pos.x, b.pos.y, b.pos.z) + forward * (abstand or 0.0)
    local w2, h2 = b.w / 2, b.h / 2
    return c - right * w2 + up * h2, c + right * w2 + up * h2, c + right * w2 - up * h2, c - right * w2 - up * h2
end

local function polyBeidseitig(a, b, c, r, g, bl, al)
    DrawPoly(a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z, r, g, bl, al)
    DrawPoly(c.x, c.y, c.z, b.x, b.y, b.z, a.x, a.y, a.z, r, g, bl, al)
end

local function bildZeichnen(b, vorschau)
    -- Rahmen (etwas größer, minimal dahinter)
    local rahmen = { pos = b.pos, rot = b.rot, w = b.w + 0.06, h = b.h + 0.06 }
    local r1, r2, r3, r4 = ecken(rahmen, -0.008)
    polyBeidseitig(r1, r2, r3, 20, 18, 30, vorschau and 150 or 255)
    polyBeidseitig(r1, r3, r4, 20, 18, 30, vorschau and 150 or 255)
    local tl, tr, br, bl = ecken(b, 0.0)
    local d = b.url and duiFuer(b.url)
    if d then
        local a = vorschau and 180 or 255
        DrawSpritePoly(tl.x, tl.y, tl.z, tr.x, tr.y, tr.z, br.x, br.y, br.z, 255, 255, 255, a, d.txd, d.tex, 0.0, 0.0, 1.0, 1.0, 0.0, 1.0, 1.0, 1.0, 1.0)
        DrawSpritePoly(tl.x, tl.y, tl.z, br.x, br.y, br.z, bl.x, bl.y, bl.z, 255, 255, 255, a, d.txd, d.tex, 0.0, 0.0, 1.0, 1.0, 1.0, 1.0, 0.0, 1.0, 1.0)
        DrawSpritePoly(br.x, br.y, br.z, tr.x, tr.y, tr.z, tl.x, tl.y, tl.z, 255, 255, 255, a, d.txd, d.tex, 1.0, 1.0, 1.0, 1.0, 0.0, 1.0, 0.0, 0.0, 1.0)
        DrawSpritePoly(bl.x, bl.y, bl.z, br.x, br.y, br.z, tl.x, tl.y, tl.z, 255, 255, 255, a, d.txd, d.tex, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.0, 0.0, 1.0)
    else
        polyBeidseitig(tl, tr, br, 210, 210, 220, vorschau and 140 or 255)
        polyBeidseitig(tl, br, bl, 210, 210, 220, vorschau and 140 or 255)
    end
end

CreateThread(function()
    while true do
        local sleep = 500
        local pos = GetEntityCoords(cache.ped)
        for _, b in pairs(bilder) do
            if #(pos - vec3(b.pos.x, b.pos.y, b.pos.z)) < Config.Bild.sichtweite and not (platzieren and platzieren.versteckt == b.mid) then
                sleep = 0
                bildZeichnen(b)
            end
        end
        -- ungenutzte DUIs aufräumen
        local jetzt = GetGameTimer()
        for url, d in pairs(duis) do
            if jetzt - d.zuletzt > 20000 then DestroyDui(d.dui) duis[url] = nil end
        end
        Wait(sleep)
    end
end)

---------------------------------------------------------------------------
-- Möbel spawnen
---------------------------------------------------------------------------

local platzierStart -- forward
local bildMenue     -- forward

local function darf(immo) return ImmoRolle(immo) ~= nil end

local function zielOptionen(immo, m)
    local k = KATALOG[m.key]
    local opts = {}
    if k.lager then
        opts[#opts + 1] = { name = 'ds_immo_lager', icon = 'fa-solid fa-box-open', label = ('%s öffnen'):format(k.label), distance = 2.0, onSelect = function()
            ImmoMitPin('ds_immo:server:lagerOeffnen', immo, m.id)
        end }
        opts[#opts + 1] = { name = 'ds_immo_lagerpin', icon = 'fa-solid fa-lock', label = m.daten and m.daten.pin and 'PIN ändern/entfernen' or 'PIN einstellen', distance = 2.0,
            canInteract = function() return darf(immo) and Objekte[immo] and Objekte[immo].upgrades and Objekte[immo].upgrades.lagerpin end,
            onSelect = function()
                local input = lib.inputDialog('Codeschloss', { { type = 'input', label = ('Neue PIN (%d–%d Ziffern, leer = entfernen)'):format(Config.Pin.laenge[1], Config.Pin.laenge[2]), password = true } })
                if not input then return end
                local ok, msg = lib.callback.await('ds_immo:server:lagerPin', false, immo, m.id, tostring(input[1] or ''))
                notify(msg or (ok and 'Gespeichert.' or 'Nicht möglich.'), ok and 'success' or 'error')
            end }
    end
    if k.funktion and GetResourceState('ds_alltag') == 'started' then
        local aktion = exports.ds_alltag:Aktionen()[k.funktion]
        if aktion then
            opts[#opts + 1] = { name = 'ds_immo_fn_' .. m.id, icon = 'fa-solid fa-' .. aktion.icon, label = aktion.label, distance = 2.0,
                canInteract = function() return darf(immo) or (Drin and Drin.id == immo) end,
                onSelect = function() ImmoFunktion(k.funktion, { coords = vec3(m.pos.x, m.pos.y, m.pos.z), heading = (m.rot.z or 0.0) + 180.0, boden = true }) end }
        end
    end
    if k.liegen and m.bereich == 'innen' then
        opts[#opts + 1] = { name = 'ds_immo_hinlegen', icon = 'fa-solid fa-bed', label = 'Hinlegen und ausruhen', distance = 2.0,
            canInteract = function() return Drin and Drin.id == immo end, onSelect = function() ImmoHinlegen(m) end }
    end
    if ImmoMoebelExtras then ImmoMoebelExtras(opts, immo, m, k) end
    if ImmoMoebelAlltag then ImmoMoebelAlltag(opts, immo, m, k) end
    if k.kleiderschrank then
        opts[#opts + 1] = { name = 'ds_immo_outfit', icon = 'fa-solid fa-shirt', label = 'Umziehen (Outfits)', distance = 2.0,
            canInteract = function() return darf(immo) end, onSelect = function() TriggerEvent('illenium-appearance:client:openOutfitMenu') end }
    end
    opts[#opts + 1] = { name = 'ds_immo_verschieben', icon = 'fa-solid fa-arrows-up-down-left-right', label = 'Verschieben', distance = 2.5,
        canInteract = function() return darf(immo) and not platzieren end,
        onSelect = function() platzierStart({ immo = immo, id = m.id, key = m.key, bereich = m.bereich, pos = m.pos, rot = m.rot }) end }
    opts[#opts + 1] = { name = 'ds_immo_einlagern', icon = 'fa-solid fa-box', label = 'Einlagern', distance = 2.5,
        canInteract = function() return darf(immo) and not platzieren end,
        onSelect = function()
            local ok, msg = lib.callback.await('ds_immo:server:einlagern', false, immo, m.id)
            notify(msg, ok and 'success' or 'error')
        end }
    return opts
end

local function spawnen(immo, m)
    local k = KATALOG[m.key]
    if not k then return end
    if k.bild then
        local key = ('%s:%d'):format(m.bereich, m.id)
        bilder[key] = { pos = m.pos, rot = m.rot, w = k.bild[1], h = k.bild[2], url = m.daten and m.daten.url or nil, mid = m.id, immo = immo, bereich = m.bereich, key = m.key }
        return { bild = key, daten = m }
    end
    local hash = joaat(k.model)
    if not IsModelValid(hash) then return end
    lib.requestModel(hash, 5000)
    local obj = CreateObjectNoOffset(hash, m.pos.x, m.pos.y, m.pos.z, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityRotation(obj, m.rot.x + 0.0, m.rot.y + 0.0, m.rot.z + 0.0, 2, true)
    FreezeEntityPosition(obj, true)
    SetEntityAsMissionEntity(obj, true, true) -- Script-Möbel von Welt-Objekten unterscheidbar (z. B. öffentliche Grills in ds_alltag)
    exports.ox_target:addLocalEntity(obj, zielOptionen(immo, m))
    return { entity = obj, daten = m }
end

local function entfernen(e)
    if e.entity and DoesEntityExist(e.entity) then
        exports.ox_target:removeLocalEntity(e.entity)
        DeleteEntity(e.entity)
    end
    if e.bild then bilder[e.bild] = nil end
end

function MoebelEntladen(bereich, immo)
    if bereich == 'innen' then
        for _, e in pairs(gespawnt.innen) do entfernen(e) end
        gespawnt.innen = {}
    else
        for _, e in pairs(gespawnt.garten[immo] or {}) do entfernen(e) end
        gespawnt.garten[immo] = nil
    end
end

function MoebelLaden(immo, bereich)
    MoebelEntladen(bereich, immo)
    local list = lib.callback.await('ds_immo:server:moebel', false, immo, bereich) or {}
    local ziel = {}
    for _, m in ipairs(list) do ziel[m.id] = spawnen(immo, m) end
    if bereich == 'innen' then gespawnt.innen = ziel else gespawnt.garten[immo] = ziel end
end

RegisterNetEvent('ds_immo:client:moebelNeu', function(immo, bereich)
    if bereich == 'innen' or bereich == nil then
        if Drin and Drin.id == immo then MoebelLaden(immo, 'innen') end
    end
    if bereich == 'garten' or bereich == nil then
        if gespawnt.garten[immo] then MoebelLaden(immo, 'garten') end
    end
end)

-- Gartenmöbel: laden, sobald man in die Nähe des Grundstücks kommt
local gartenPunkte = {}
function GartenAktualisieren(o)
    if gartenPunkte[o.id] then gartenPunkte[o.id]:remove() gartenPunkte[o.id] = nil end
    if not o.garten then
        if gespawnt.garten[o.id] then MoebelEntladen('garten', o.id) end
        return
    end
    gartenPunkte[o.id] = lib.points.new({
        coords = vec3(o.garten.x, o.garten.y, o.garten.z), distance = o.garten.r + 60.0,
        onEnter = function() CreateThread(function() MoebelLaden(o.id, 'garten') end) end,
        onExit = function() MoebelEntladen('garten', o.id) end,
    })
end

-- Bilder: Interaktion mit [E] (kein Objekt im Spiel)
CreateThread(function()
    local shown
    while true do
        local sleep = 400
        local pos = GetEntityCoords(cache.ped)
        local naechstes
        if not platzieren then
            for _, b in pairs(bilder) do
                if darf(b.immo) and #(pos - vec3(b.pos.x, b.pos.y, b.pos.z)) < 1.8 then naechstes = b break end
            end
        end
        if naechstes then
            sleep = 0
            if shown ~= naechstes then lib.showTextUI('[E] Bild ändern / verschieben', { icon = 'image' }) shown = naechstes end
            if IsControlJustReleased(0, 38) then CreateThread(function() bildMenue(naechstes) end) end
        elseif shown then
            lib.hideTextUI()
            shown = nil
        end
        Wait(sleep)
    end
end)

bildMenue = function(b)
    lib.registerContext({
        id = 'ds_immo_bild', title = KATALOG[b.key].label,
        options = {
            { title = 'Bild-Link ändern', description = b.url or 'Noch kein Bild', icon = 'link', onSelect = function()
                local input = lib.inputDialog('Eigenes Bild', {
                    { type = 'input', label = 'Bild-Link (https)', description = 'Bild z. B. bei imgur.com hochladen und den direkten Link (i.imgur.com/….png) einfügen', default = b.url or '' },
                })
                if not input then return end
                local ok, msg = lib.callback.await('ds_immo:server:bild', false, b.immo, b.mid, input[1] or '')
                notify(msg, ok and 'success' or 'error')
            end },
            { title = 'Verschieben', icon = 'arrows-up-down-left-right', onSelect = function()
                platzierStart({ immo = b.immo, id = b.mid, key = b.key, bereich = b.bereich, pos = b.pos, rot = b.rot })
            end },
            { title = 'Abhängen (einlagern)', icon = 'box', onSelect = function()
                local ok, msg = lib.callback.await('ds_immo:server:einlagern', false, b.immo, b.mid)
                notify(msg, ok and 'success' or 'error')
            end },
        },
    })
    lib.showContext('ds_immo_bild')
end

---------------------------------------------------------------------------
-- Platziermodus
---------------------------------------------------------------------------

local function bereichOk(p)
    local pos = p.pos
    if p.bereich == 'innen' then
        return Drin and #(pos - Drin.mitte) <= Drin.radius
    end
    local o = Objekte[p.immo]
    return o and Grenze.enthaelt(o.garten, pos)
end

local HILFE = '[Maus] zielen · [Mausrad]/[Q][E] drehen · [Bild↑][Bild↓] Höhe · [Pfeile] fein verschieben\n[Leertaste] Maus folgen an/aus · [G] auf Boden · [Tab] Zahlen · [Enter] speichern · [Rücktaste] abbrechen'

local function editorSenden()
    SendNUIMessage({ action = 'editor', offen = platzieren.editor, werte = {
        x = platzieren.pos.x, y = platzieren.pos.y, z = platzieren.pos.z, rx = platzieren.rot.x, ry = platzieren.rot.y, rz = platzieren.rot.z,
    }, label = KATALOG[platzieren.key].label })
end

local function platzierEnde(gespeichert)
    local p = platzieren
    if not p then return end
    platzieren = nil
    if p.ghost and DoesEntityExist(p.ghost) then DeleteEntity(p.ghost) end
    if p.original and DoesEntityExist(p.original) and not gespeichert then SetEntityVisible(p.original, true, false) end
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'editor', offen = false })
    lib.hideTextUI()
end

function EinrichtenBeenden() platzierEnde(false) end

local function speichern()
    local p = platzieren
    if not bereichOk(p) then return notify(p.bereich == 'garten' and 'Außerhalb des Grundstücks.' or 'Außerhalb der Wohnung.', 'error') end
    local ok, msg = lib.callback.await('ds_immo:server:setzen', false, p.immo, {
        id = p.id, key = p.key, bereich = p.bereich,
        pos = { x = p.pos.x, y = p.pos.y, z = p.pos.z }, rot = { x = p.rot.x, y = p.rot.y, z = p.rot.z },
    })
    notify(msg, ok and 'success' or 'error')
    if ok then platzierEnde(true) end
end

platzierStart = function(opts)
    if platzieren then platzierEnde(false) end
    local k = KATALOG[opts.key]
    if not k then return end
    local start = opts.pos and vec3(opts.pos.x, opts.pos.y, opts.pos.z) or GetOffsetFromEntityInWorldCoords(cache.ped, 0.0, 1.5, 0.0)
    platzieren = {
        immo = opts.immo, id = opts.id, key = opts.key, bereich = opts.bereich, bild = k.bild ~= nil,
        pos = start, rot = opts.rot and vec3(opts.rot.x, opts.rot.y, opts.rot.z) or vec3(0.0, 0.0, GetEntityHeading(cache.ped) + 180.0),
        folgen = opts.id == nil, editor = false, versteckt = opts.id,
    }
    -- bestehendes Objekt während des Verschiebens ausblenden
    if opts.id then
        local liste = opts.bereich == 'innen' and gespawnt.innen or (gespawnt.garten[opts.immo] or {})
        local e = liste[opts.id]
        if e and e.entity then platzieren.original = e.entity SetEntityVisible(e.entity, false, false) end
    end
    if not k.bild then
        local hash = joaat(k.model)
        lib.requestModel(hash, 5000)
        local g = CreateObjectNoOffset(hash, start.x, start.y, start.z, false, false, false)
        SetModelAsNoLongerNeeded(hash)
        SetEntityAlpha(g, 190, false)
        SetEntityCollision(g, false, false)
        FreezeEntityPosition(g, true)
        platzieren.ghost = g
    end
    lib.showTextUI(HILFE, { position = 'left-center', icon = 'couch' })
    CreateThread(function()
        while platzieren do
            local p = platzieren
            if not p.editor then
                for _, c in ipairs({ 24, 25, 37, 44, 38, 45, 10, 11, 14, 15, 16, 17, 22, 47, 140, 141, 142, 172, 173, 174, 175, 199, 200 }) do DisableControlAction(0, c, true) end
                local fein = IsControlPressed(0, 21) -- Shift
                local schritt = fein and 0.005 or 0.02
                local winkel = fein and 1.0 or 5.0
                if p.folgen then
                    local hit, _, coords, normal = lib.raycast.cam(1 | 16, 4, 8.0)
                    if hit then
                        if p.bild and normal then
                            local h = math.deg(math.atan(normal.y, normal.x)) - 90.0
                            p.pos = coords + normal * 0.02
                            p.rot = vec3(0.0, 0.0, h)
                        else
                            p.pos = coords
                        end
                    end
                end
                if IsDisabledControlJustPressed(0, 14) or IsDisabledControlPressed(0, 44) then p.rot = p.rot + vec3(0.0, 0.0, winkel) end
                if IsDisabledControlJustPressed(0, 15) or IsDisabledControlPressed(0, 38) then p.rot = p.rot - vec3(0.0, 0.0, winkel) end
                if IsDisabledControlPressed(0, 10) then p.pos = p.pos + vec3(0.0, 0.0, schritt) p.folgen = false end
                if IsDisabledControlPressed(0, 11) then p.pos = p.pos - vec3(0.0, 0.0, schritt) p.folgen = false end
                -- Pfeiltasten relativ zur Kamera
                local camRot = GetGameplayCamRot(2)
                local h = math.rad(camRot.z)
                local vor, rechts = vec3(-math.sin(h), math.cos(h), 0.0), vec3(math.cos(h), math.sin(h), 0.0)
                if IsDisabledControlPressed(0, 172) then p.pos = p.pos + vor * schritt p.folgen = false end
                if IsDisabledControlPressed(0, 173) then p.pos = p.pos - vor * schritt p.folgen = false end
                if IsDisabledControlPressed(0, 174) then p.pos = p.pos - rechts * schritt p.folgen = false end
                if IsDisabledControlPressed(0, 175) then p.pos = p.pos + rechts * schritt p.folgen = false end
                if IsDisabledControlJustPressed(0, 22) then p.folgen = not p.folgen end
                if IsDisabledControlJustPressed(0, 47) and p.ghost then
                    PlaceObjectOnGroundProperly(p.ghost)
                    p.pos = GetEntityCoords(p.ghost)
                    p.folgen = false
                end
                if IsDisabledControlJustPressed(0, 37) then
                    p.editor = true
                    p.folgen = false
                    SetNuiFocus(true, true)
                    editorSenden()
                end
                if IsControlJustPressed(0, 191) then speichern() end
                if IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 200) or IsControlJustPressed(0, 194) then platzierEnde(false) end
            end
            if platzieren then
                local ok = bereichOk(p)
                if p.ghost then
                    SetEntityCoordsNoOffset(p.ghost, p.pos.x, p.pos.y, p.pos.z, false, false, false)
                    SetEntityRotation(p.ghost, p.rot.x, p.rot.y, p.rot.z, 2, true)
                    SetEntityAlpha(p.ghost, ok and 190 or 90, false)
                    if not ok then DrawMarker(0, p.pos.x, p.pos.y, p.pos.z + 1.2, 0, 0, 0, 0, 0, 0, 0.3, 0.3, 0.3, 255, 80, 90, 200, true, true, 2, false, nil, nil, false) end
                else
                    local k2 = KATALOG[p.key]
                    bildZeichnen({ pos = p.pos, rot = p.rot, w = k2.bild[1], h = k2.bild[2] }, true)
                end
            end
            Wait(0)
        end
    end)
end

-- Zahlen-Editor (NUI)
RegisterNUICallback('editor', function(d, cb)
    cb(true)
    if not platzieren or type(d) ~= 'table' then return end
    local n = function(v, alt) return tonumber(v) or alt end
    platzieren.pos = vec3(n(d.x, platzieren.pos.x), n(d.y, platzieren.pos.y), n(d.z, platzieren.pos.z))
    platzieren.rot = vec3(n(d.rx, platzieren.rot.x), n(d.ry, platzieren.rot.y), n(d.rz, platzieren.rot.z))
end)

RegisterNUICallback('editorAktion', function(d, cb)
    cb(true)
    if not platzieren then return end
    if d.aktion == 'zurueck' then
        platzieren.editor = false
        SetNuiFocus(false, false)
        SendNUIMessage({ action = 'editor', offen = false })
    elseif d.aktion == 'speichern' then
        speichern()
    elseif d.aktion == 'abbrechen' then
        platzierEnde(false)
    end
end)

---------------------------------------------------------------------------
-- Katalog / Einrichten (NUI)
---------------------------------------------------------------------------

local ansicht = nil -- { modus = 'laden'|'innen'|'garten', immo }

local function katalogDaten()
    local list = {}
    -- möblierte Wohnung: nur Deko und Kleinkram (Möbelhaus und Garten zeigen alles)
    local moebliert = ansicht and ansicht.modus == 'innen' and Drin and not Drin.leer
    for _, m in ipairs(Config.Moebel) do
        if moebliert and not (Config.Moebliert.kategorien[m.kat] or Config.Moebliert.erlaubt[m.key]) then goto weiter end
        if m.bild or IsModelValid(joaat(m.model)) then
            list[#list + 1] = { key = m.key, label = m.label, kat = m.kat, preis = m.preis, garten = m.garten == true,
                lager = m.lager and m.lager.slots or nil, kleiderschrank = m.kleiderschrank, bild = m.bild ~= nil, alarm = m.alarm, img = m.img, funktion = m.funktion }
        end
        ::weiter::
    end
    return list
end

local function platziertDaten()
    if not ansicht or ansicht.modus == 'laden' then return {} end
    local liste = ansicht.modus == 'innen' and gespawnt.innen or (gespawnt.garten[ansicht.immo] or {})
    local out = {}
    for mid, e in pairs(liste) do
        local k = KATALOG[e.daten.key]
        out[#out + 1] = { id = mid, key = e.daten.key, label = k and k.label or e.daten.key, bild = k and k.bild ~= nil, url = e.daten.daten and e.daten.daten.url }
    end
    table.sort(out, function(a, b) return a.label < b.label end)
    return out
end

local function katalogOeffnen(modus, immo)
    ansicht = { modus = modus, immo = immo }
    SetNuiFocus(true, true)
    SendNUIMessage({
        action = 'katalog', modus = modus, kategorien = Config.Kategorien, katalog = katalogDaten(),
        lager = lib.callback.await('ds_immo:server:meinLager', false) or {}, platziert = platziertDaten(),
        gebuehr = modus ~= 'laden' and { prozent = Config.Moebelhaus.liefergebuehr, min = Config.Moebelhaus.liefergebuehrMin } or nil,
        titel = modus == 'laden' and Config.Moebelhaus.label or (Objekte[immo] and Objekte[immo].name or 'Einrichten'),
    })
end

---Einrichtungsmodus öffnen: drinnen oder im Garten des eigenen Objekts
function OeffneEinrichten(bereich)
    if bereich == 'innen' or (Drin and not bereich) then
        if not Drin or not Drin.einrichten then return notify('Nur Bewohner mit Schlüssel können einrichten.', 'error') end
        return katalogOeffnen('innen', Drin.id)
    end
    local pos = GetEntityCoords(cache.ped)
    for id, o in pairs(Objekte) do
        if o.garten and ImmoRolle(id) and Grenze.enthaelt(o.garten, pos, 2.0) then
            if not gespawnt.garten[id] then MoebelLaden(id, 'garten') end
            if GrenzeZeigen then GrenzeZeigen(id, 60) end
            return katalogOeffnen('garten', id)
        end
    end
    notify('Du bist weder in deiner Wohnung noch auf deinem Grundstück.', 'error')
end

RegisterCommand('einrichten', function() OeffneEinrichten(Drin and 'innen' or 'garten') end, false)

local function nuiSchliessen()
    ansicht = nil
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'katalogZu' })
end

RegisterNUICallback('schliessen', function(_, cb) nuiSchliessen() cb(true) end)

RegisterNUICallback('kaufen', function(d, cb)
    local ok, msg = lib.callback.await('ds_immo:server:katalogKaufen', false, d.key, d.anzahl, ansicht and ansicht.modus ~= 'laden', ansicht and ansicht.immo)
    cb({ ok = ok, message = msg, lager = lib.callback.await('ds_immo:server:meinLager', false) or {} })
end)

RegisterNUICallback('aufstellen', function(d, cb)
    cb(true)
    if not ansicht or ansicht.modus == 'laden' then return end
    local k = KATALOG[d.key]
    if ansicht.modus == 'garten' and k and not k.garten then return notify('Das ist nichts für draußen.', 'error') end
    local a = ansicht
    nuiSchliessen()
    platzierStart({ immo = a.immo, key = d.key, bereich = a.modus })
end)

RegisterNUICallback('verschieben', function(d, cb)
    cb(true)
    if not ansicht or ansicht.modus == 'laden' then return end
    local a = ansicht
    local liste = a.modus == 'innen' and gespawnt.innen or (gespawnt.garten[a.immo] or {})
    local e = liste[tonumber(d.id)]
    if not e then return end
    nuiSchliessen()
    platzierStart({ immo = a.immo, id = e.daten.id, key = e.daten.key, bereich = a.modus, pos = e.daten.pos, rot = e.daten.rot })
end)

RegisterNUICallback('einlagern', function(d, cb)
    if not ansicht then return cb({}) end
    local ok, msg = lib.callback.await('ds_immo:server:einlagern', false, ansicht.immo, tonumber(d.id))
    Wait(300)
    cb({ ok = ok, message = msg, platziert = platziertDaten(), lager = lib.callback.await('ds_immo:server:meinLager', false) or {} })
end)

RegisterNUICallback('bildLink', function(d, cb)
    if not ansicht then return cb({}) end
    local ok, msg = lib.callback.await('ds_immo:server:bild', false, ansicht.immo, tonumber(d.id), d.url or '')
    Wait(300)
    cb({ ok = ok, message = msg, platziert = platziertDaten() })
end)

---------------------------------------------------------------------------
-- Möbelhaus (NPC)
---------------------------------------------------------------------------

-- Standort: per /moebelhaus gesetzt (GlobalState), sonst Config
local moebelhausPunkt, moebelhausBlip, moebelhausPed
local function moebelhausBauen()
    local npc = Config.Moebelhaus.npc
    local o = GlobalState.ds_moebelhaus
    local c = o and vec4(o.x, o.y, o.z, o.w or 0.0) or npc.coords
    if moebelhausPunkt then moebelhausPunkt:remove() end
    if moebelhausPed and DoesEntityExist(moebelhausPed) then exports.ox_target:removeLocalEntity(moebelhausPed) DeleteEntity(moebelhausPed) end
    if moebelhausBlip then RemoveBlip(moebelhausBlip) end
    moebelhausPed = nil
    moebelhausPunkt = lib.points.new({
        coords = c.xyz, distance = 60.0,
        onEnter = function()
            local hash = lib.requestModel(npc.model)
            moebelhausPed = CreatePed(4, hash, c.x, c.y, c.z - 1.0, c.w, false, true)
            SetModelAsNoLongerNeeded(hash)
            FreezeEntityPosition(moebelhausPed, true)
            SetEntityInvincible(moebelhausPed, true)
            SetBlockingOfNonTemporaryEvents(moebelhausPed, true)
            TaskStartScenarioInPlace(moebelhausPed, 'WORLD_HUMAN_CLIPBOARD', 0, true)
            exports.ox_target:addLocalEntity(moebelhausPed, { { name = 'ds_immo_moebelhaus', icon = 'fa-solid fa-couch', label = 'Möbel kaufen', distance = 3.0,
                onSelect = function() katalogOeffnen('laden') end } })
        end,
        onExit = function()
            if moebelhausPed and DoesEntityExist(moebelhausPed) then exports.ox_target:removeLocalEntity(moebelhausPed) DeleteEntity(moebelhausPed) end
            moebelhausPed = nil
        end,
    })
    moebelhausBlip = AddBlipForCoord(c.x, c.y, c.z)
    SetBlipSprite(moebelhausBlip, Config.Moebelhaus.blip.sprite)
    SetBlipColour(moebelhausBlip, Config.Moebelhaus.blip.color)
    SetBlipScale(moebelhausBlip, 0.75)
    SetBlipAsShortRange(moebelhausBlip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(Config.Moebelhaus.label)
    EndTextCommandSetBlipName(moebelhausBlip)
end
moebelhausBauen()
AddStateBagChangeHandler('ds_moebelhaus', 'global', function() SetTimeout(0, moebelhausBauen) end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    platzierEnde(false)
    MoebelEntladen('innen')
    for immo in pairs(gespawnt.garten) do MoebelEntladen('garten', immo) end
    for _, d in pairs(duis) do DestroyDui(d.dui) end
    if ansicht then SetNuiFocus(false, false) end
end)
