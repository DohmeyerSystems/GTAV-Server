-- Reparaturen als echte Arbeitsschritte: hingehen, Teile holen und tragen, Muttern über Kreuz anziehen,
-- Öl bis zur Markierung einfüllen, Geschick-Prüfungen. Fehler kosten Zeit und am Ende Qualität.

local P = Config.Arbeit.props
local aktiv = nil -- { veh, fehler, getragen, objekte, angehoben, haube, motorAn }

local ANIM = {
    rad = { dict = 'anim@amb@clubhouse@tutorial@bkr_tut_ig3@', clip = 'machinic_loop_mechandplayer', flag = 1 },
    haube = { dict = 'mini@repair', clip = 'fixing_a_ped', flag = 1 },
    unten = { scenario = 'WORLD_HUMAN_VEHICLE_MECHANIC' },
    schweissen = { scenario = 'WORLD_HUMAN_WELDING' },
    hammer = { scenario = 'WORLD_HUMAN_HAMMERING' },
    schleifen = { scenario = 'WORLD_HUMAN_MAID_CLEAN' },
    heben = { dict = 'random@domestic', clip = 'pickup_low', flag = 0 },
    giessen = { dict = 'weapons@misc@jerrycan@', clip = 'fire', flag = 1 },
    pruefen = { dict = 'amb@world_human_clipboard@male@idle_a', clip = 'idle_c', flag = 49 },
}

-- Tragen: Prop + Haltung (Platzierungen wie im Emote-Menü)
local TRAGEN = {
    reifen = { model = P.reifen, bone = 60309, pos = vec3(-0.05, 0.16, 0.32), rot = vec3(-130.0, -55.0, 150.0), dict = 'anim@heists@box_carry@', clip = 'idle' },
    kiste = { model = P.kiste, bone = 60309, pos = vec3(0.025, 0.08, 0.255), rot = vec3(-145.0, 290.0, 0.0), dict = 'anim@heists@box_carry@', clip = 'idle' },
    kanister = { model = P.kanister, bone = 57005, pos = vec3(0.18, 0.13, -0.24), rot = vec3(-165.87, -11.21, -32.95), dict = 'move_weapon@jerrycan@generic', clip = 'idle' },
}

local function notify(msg, kind) Notify(msg, kind, 'Werkstatt') end

---------------------------------------------------------------------------
-- Hilfen: Animationen, Props, Punkte am Fahrzeug
---------------------------------------------------------------------------

local function animStart(a)
    if not a then return end
    if a.scenario then
        TaskStartScenarioInPlace(cache.ped, a.scenario, 0, true)
        return
    end
    if not pcall(lib.requestAnimDict, a.dict) then return end
    TaskPlayAnim(cache.ped, a.dict, a.clip, 3.0, 3.0, -1, a.flag or 1, 0, false, false, false)
end

local function erstelleObjekt(model, coords)
    if not model or not IsModelValid(joaat(model)) then return end
    local hash = lib.requestModel(model)
    local obj = CreateObject(hash, coords.x, coords.y, coords.z, true, true, false)
    SetModelAsNoLongerNeeded(hash)
    return obj
end

local function tragenStop()
    if not aktiv or not aktiv.getragen then return end
    if DoesEntityExist(aktiv.getragen.obj or 0) then DeleteEntity(aktiv.getragen.obj) end
    aktiv.getragen = nil
    ClearPedTasks(cache.ped)
end

local function tragenAnim()
    local t = aktiv and aktiv.getragen
    if not t then return end
    local def = TRAGEN[t.art]
    if pcall(lib.requestAnimDict, def.dict) then
        TaskPlayAnim(cache.ped, def.dict, def.clip, 3.0, 3.0, -1, 49, 0, false, false, false)
    end
end

local function tragen(art)
    tragenStop()
    local def = TRAGEN[art]
    if not def then return end
    local obj = erstelleObjekt(def.model, GetEntityCoords(cache.ped))
    if obj then
        AttachEntityToEntity(obj, cache.ped, GetPedBoneIndex(cache.ped, def.bone), def.pos.x, def.pos.y, def.pos.z, def.rot.x, def.rot.y, def.rot.z, true, true, false, true, 1, true)
    end
    aktiv.getragen = { art = art, obj = obj }
    tragenAnim()
end

local function dims(veh)
    local min, max = GetModelDimensions(GetEntityModel(veh))
    return min, max
end

local function bonePos(veh, name)
    local idx = GetEntityBoneIndexByName(veh, name)
    if idx == -1 then return end
    return GetWorldPositionOfEntityBone(veh, idx)
end

local RAD_LABEL = { wheel_lf = 'vorne links', wheel_rf = 'vorne rechts', wheel_lr = 'hinten links', wheel_rr = 'hinten rechts',
    wheel_lm1 = 'Mitte links', wheel_rm1 = 'Mitte rechts' }

---Räder in Laufreihenfolge um das Fahrzeug herum
local function raeder(veh)
    local list = {}
    for _, b in ipairs({ 'wheel_lf', 'wheel_lm1', 'wheel_lr', 'wheel_rr', 'wheel_rm1', 'wheel_rf' }) do
        if bonePos(veh, b) then list[#list + 1] = b end
    end
    return list
end

---Standpunkt und Blickpunkt für ein Ziel am Fahrzeug
local function punkt(veh, ziel)
    local min, max = dims(veh)
    local off = function(x, y) return GetOffsetFromEntityInWorldCoords(veh, x, y, 0.0) end
    if ziel:find('^wheel_') then
        local w = bonePos(veh, ziel)
        if w then
            local l = GetOffsetFromEntityGivenWorldCoords(veh, w.x, w.y, w.z)
            local seite = l.x < 0 and -1 or 1
            return off(l.x + seite * 0.75, l.y), w
        end
    elseif ziel == 'motor' then
        local b = bonePos(veh, 'bonnet') or bonePos(veh, 'engine')
        local y = max.y + 0.6
        if b and GetOffsetFromEntityGivenWorldCoords(veh, b.x, b.y, b.z).y < 0 then y = min.y - 0.6 end -- Heckmotor
        return off(0.0, y), b or off(0.0, y * 0.8)
    elseif ziel == 'ablage' or ziel == 'hinten' then
        local p = off(ziel == 'ablage' and 0.9 or 0.0, min.y - (ziel == 'ablage' and 1.2 or 0.6))
        return p, off(0.0, min.y)
    elseif ziel == 'vorne' then
        return off(0.0, max.y + 0.6), off(0.0, max.y)
    elseif ziel == 'unten' or ziel == 'links' then
        return off(min.x - 0.7, ziel == 'unten' and 0.3 or 0.0), off(0.0, 0.0)
    elseif ziel == 'rechts' then
        return off(max.x + 0.7, 0.0), off(0.0, 0.0)
    elseif ziel == 'tank' then
        local t = bonePos(veh, 'petrolcap') or bonePos(veh, 'petroltank') or off(min.x, min.y * 0.5)
        local l = GetOffsetFromEntityGivenWorldCoords(veh, t.x, t.y, t.z)
        return off(l.x < 0 and min.x - 0.6 or max.x + 0.6, l.y), t
    end
    return off(min.x - 0.7, 0.0), GetEntityCoords(veh)
end

local function bodenZ(p)
    local ok, z = GetGroundZFor_3dCoord(p.x, p.y, p.z + 1.0, false)
    return ok and z or p.z - 0.5
end

---------------------------------------------------------------------------
-- Fahrzeug anheben, Haube, Objekte
---------------------------------------------------------------------------

local function anheben(veh, hoch)
    if not RequestVehicleControl(veh) then return end
    local c = GetEntityCoords(veh)
    if hoch and not aktiv.angehoben then
        FreezeEntityPosition(veh, true)
        SetEntityCoordsNoOffset(veh, c.x, c.y, c.z + 0.35, false, false, false)
        aktiv.angehoben = true
    elseif not hoch and aktiv.angehoben then
        SetEntityCoordsNoOffset(veh, c.x, c.y, c.z - 0.3, false, false, false)
        FreezeEntityPosition(veh, false)
        SetVehicleOnGroundProperly(veh)
        aktiv.angehoben = false
    end
end

local function haube(veh, auf)
    if not RequestVehicleControl(veh) then return end
    if auf then SetVehicleDoorOpen(veh, 4, false, false) else SetVehicleDoorShut(veh, 4, false) end
    aktiv.haube = auf
end

local function objektSetzen(name, p)
    if aktiv.objekte[name] then return end
    local obj = erstelleObjekt(P[name], vec3(p.x, p.y, bodenZ(p)))
    if obj then
        PlaceObjectOnGroundProperly(obj)
        FreezeEntityPosition(obj, true)
    end
    aktiv.objekte[name] = obj or false
end

local function objektWeg(name)
    local obj = aktiv.objekte[name]
    if obj and DoesEntityExist(obj) then DeleteEntity(obj) end
    aktiv.objekte[name] = nil
end

local function aufraeumen()
    if not aktiv then return end
    local veh = aktiv.veh
    tragenStop()
    for name in pairs(aktiv.objekte) do objektWeg(name) end
    if DoesEntityExist(veh) then
        if aktiv.angehoben then anheben(veh, false) end
        if aktiv.haube then haube(veh, false) end
        if aktiv.motorAn then SetVehicleEngineOn(veh, false, true, true) end
    end
    ClearPedTasks(cache.ped)
    lib.hideTextUI()
    SendNUIMessage({ action = 'schritte', liste = false })
end

---------------------------------------------------------------------------
-- Minispiele in der NUI (Muttern über Kreuz, Einfüllen, Ring)
---------------------------------------------------------------------------

local miniPromise

local function minispiel(daten)
    miniPromise = promise.new()
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'mini', daten = daten })
    local res = Citizen.Await(miniPromise)
    SetNuiFocus(false, false)
    return res or {}
end

RegisterNUICallback('mini', function(data, cb)
    cb(true)
    if miniPromise then
        local p = miniPromise
        miniPromise = nil
        p:resolve(data)
    end
end)

---------------------------------------------------------------------------
-- Schritt-Ablauf
---------------------------------------------------------------------------

local function abbrechenFragen()
    lib.hideTextUI()
    return lib.alertDialog({
        header = 'Arbeit abbrechen?', centered = true, cancel = true,
        content = 'Die Ersatzteile bleiben in deinem Inventar. Angefangene Schritte gehen verloren.',
        labels = { confirm = 'Abbrechen', cancel = 'Weiterarbeiten' },
    }) == 'confirm'
end

---Zum Standpunkt gehen und [E] drücken. false = abgebrochen
local function hingehen(ziel, text)
    local shown
    while aktiv do
        local veh = aktiv.veh
        if not DoesEntityExist(veh) or #(GetEntityCoords(cache.ped) - GetEntityCoords(veh)) > 25.0 then
            notify('Du hast dich zu weit vom Fahrzeug entfernt.', 'error')
            return false
        end
        local stand, blick = punkt(veh, ziel)
        local z = bodenZ(stand)
        DrawMarker(2, stand.x, stand.y, z + 0.9, 0.0, 0.0, 0.0, 180.0, 0.0, 0.0, 0.25, 0.25, 0.2, 34, 211, 238, 200, true, true, 2, false, nil, nil, false)
        DrawMarker(25, stand.x, stand.y, z + 0.02, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.8, 0.8, 0.8, 124, 92, 255, 140, false, false, 2, false, nil, nil, false)
        local nah = #(GetEntityCoords(cache.ped).xy - stand.xy) < 1.1
        local label = nah and ('[E] %s'):format(text) or nil
        if label ~= shown then
            -- unten mittig: rechts mittig steht das Schritte-Fenster
            if label then lib.showTextUI(label, { icon = 'wrench', position = 'bottom-center' }) else lib.hideTextUI() end
            shown = label
        end
        if nah and IsControlJustReleased(0, 38) then
            lib.hideTextUI()
            TaskTurnPedToFaceCoord(cache.ped, blick.x, blick.y, blick.z, 700)
            Wait(700)
            return true
        end
        if IsControlJustReleased(0, Config.Arbeit.abbrechenTaste) and abbrechenFragen() then return false end
        Wait(0)
    end
    return false
end

---Fortschritt; bei Abbruch nachfragen. true = fertig, false = Arbeit abbrechen, nil = Schritt wiederholen
local function fortschritt(dauer, label)
    if lib.progressBar({ duration = dauer, label = label, canCancel = true, disable = { move = true, car = true, combat = true } }) then return true end
    if abbrechenFragen() then return false end
    return nil
end

local function fehler(text)
    aktiv.fehler = aktiv.fehler + 1
    SendNUIMessage({ action = 'schritteFehler', fehler = aktiv.fehler })
    notify(text or 'Nicht sauber gearbeitet – nochmal.', 'error')
end

---Einen Schritt ausführen: true = weiter, 'nochmal' = wiederholen, false = Abbruch
local function schritt(s)
    local veh = aktiv.veh
    if s.ziel and not hingehen(s.ziel, s.text) then return false end
    if s.ablegen then tragenStop() end
    if s.objektWeg then objektWeg(s.objektWeg) end
    if s.haube == 'auf' then haube(veh, true) end

    if s.kreuz then
        animStart(ANIM.rad)
        local res = minispiel({ typ = 'kreuz', titel = s.text, muttern = s.muttern or 5 })
        ClearPedTasks(cache.ped)
        if res.abbruch then
            if abbrechenFragen() then return false end
            return 'nochmal'
        end
        if not res.ok then
            fehler('Falsche Reihenfolge – das Rad sitzt schief. Muttern lösen und nochmal über Kreuz anziehen.')
            return 'nochmal'
        end
    elseif s.fuellen then
        local f = s.fuellen
        animStart(ANIM.giessen)
        local res = minispiel({ typ = 'fuellen', titel = s.text, label = f.label, max = f.max, einheit = f.einheit or 'L', start = aktiv.fuellstand })
        ClearPedTasks(cache.ped)
        if res.abbruch then
            if abbrechenFragen() then return false end
            tragenAnim()
            return 'nochmal'
        end
        if not res.ok then
            fehler(('Zu viel %s eingefüllt – über die Ablassschraube etwas ablassen.'):format(f.label))
            if not hingehen('unten', ('Etwas %s ablassen'):format(f.label)) then return false end
            animStart(ANIM.unten)
            local done = fortschritt(4000, ('%s ablassen …'):format(f.label))
            ClearPedTasks(cache.ped)
            if done == false then return false end
            aktiv.fuellstand = res.ablassen
            tragenAnim()
            return 'nochmal'
        end
        aktiv.fuellstand = nil
    elseif s.warten then
        if s.motorAn and RequestVehicleControl(veh) then
            SetVehicleEngineOn(veh, true, true, true)
            aktiv.motorAn = true
        end
        animStart(ANIM[s.anim])
        local done = fortschritt(s.warten, s.text)
        ClearPedTasks(cache.ped)
        if aktiv.motorAn then
            SetVehicleEngineOn(veh, false, true, true)
            aktiv.motorAn = false
        end
        if done == false then return false end
        if done == nil then return 'nochmal' end
    else
        animStart(ANIM[s.anim])
        if s.dauer then
            local done = fortschritt(s.dauer, ('%s …'):format(s.text))
            if done == false then ClearPedTasks(cache.ped) return false end
            if done == nil then ClearPedTasks(cache.ped) return 'nochmal' end
        end
        if s.check then
            local res = minispiel({ typ = 'ring', titel = s.text, runden = s.check, zeit = Config.Arbeit.ringZeit or 60 })
            if res.abbruch then
                ClearPedTasks(cache.ped)
                if abbrechenFragen() then return false end
                return 'nochmal'
            end
            if not res.ok then
                ClearPedTasks(cache.ped)
                fehler(res.zeit and 'Zu lange gezögert – das Teil ist verrutscht. Nochmal ansetzen.' or s.fehlerText)
                return 'nochmal'
            end
        end
        if s.anim ~= 'heben' then ClearPedTasks(cache.ped) end
    end

    if s.haube == 'zu' then haube(veh, false) end
    if s.objekt then
        local stand, blick = punkt(veh, s.ziel or 'unten')
        objektSetzen(s.objekt, stand + (blick - stand) * 0.5)
    end
    if s.anheben then anheben(veh, true) end
    if s.absenken then anheben(veh, false) end
    if s.tragen then
        if s.anim == 'heben' then Wait(600) end
        tragen(s.tragen)
    elseif aktiv.getragen then
        tragenAnim()
    end
    return true
end

---------------------------------------------------------------------------
-- Arbeitsabläufe je Bauteil
---------------------------------------------------------------------------

local function radText(b) return RAD_LABEL[b] or 'Rad' end

local function bereitlegen(list)
    list[#list + 1] = { ziel = 'ablage', text = 'Werkzeugkasten und Ersatzteile hinter dem Fahrzeug bereitlegen', anim = 'heben', dauer = 1800, objekt = 'werkzeug' }
end

local function einpacken(list)
    list[#list + 1] = { ziel = 'ablage', text = 'Werkzeug einpacken, Altteile entsorgen', anim = 'heben', dauer = 1800, objektWeg = 'werkzeug' }
end

local function anhebenSchritt(list, ctx)
    local text = ctx.zweirad and 'Auf den Montageständer stellen' or ctx.werkstatt and 'Fahrzeug auf der Hebebühne anheben' or 'Wagenheber ansetzen und Fahrzeug anheben'
    list[#list + 1] = { ziel = 'links', text = text, anim = 'rad', dauer = 4000, check = { 'easy' }, anheben = true, objekt = not ctx.werkstatt and not ctx.zweirad and 'wagenheber' or nil,
        fehlerText = 'Wagenheber rutscht weg – richtig am Aufnahmepunkt ansetzen.' }
end

local function absenkenSchritt(list, ctx)
    list[#list + 1] = { ziel = 'links', text = ctx.zweirad and 'Vom Montageständer nehmen' or 'Fahrzeug absenken', anim = 'rad', dauer = 3000, absenken = true, objektWeg = 'wagenheber' }
end

local ABLAUF = {}

ABLAUF.reifen = function(ctx)
    local list = {}
    bereitlegen(list)
    anhebenSchritt(list, ctx)
    for _, b in ipairs(ctx.raeder) do
        local r = radText(b)
        list[#list + 1] = { ziel = b, text = ('Radmuttern lösen (%s)'):format(r), anim = 'rad', dauer = 2500, check = { 'easy', 'easy' }, fehlerText = 'Schlüssel abgerutscht – neu ansetzen.' }
        list[#list + 1] = { ziel = b, text = ('Altes Rad abnehmen (%s)'):format(r), anim = 'rad', dauer = 2000, tragen = 'reifen' }
        list[#list + 1] = { ziel = 'ablage', text = 'Altreifen ablegen, neuen Reifen nehmen', anim = 'heben', dauer = 1500, ablegen = true, tragen = 'reifen' }
        list[#list + 1] = { ziel = b, text = ('Neues Rad aufsetzen (%s)'):format(r), anim = 'rad', dauer = 2500, ablegen = true }
        list[#list + 1] = { ziel = b, text = ('Radmuttern über Kreuz anziehen (%s)'):format(r), kreuz = true }
    end
    absenkenSchritt(list, ctx)
    list[#list + 1] = { ziel = ctx.raeder[1], text = 'Mit dem Drehmomentschlüssel nachziehen, Luftdruck prüfen', anim = 'rad', dauer = 3000, check = { 'medium', 'medium' },
        fehlerText = 'Drehmoment nicht getroffen – nochmal nachziehen.' }
    einpacken(list)
    return list
end

ABLAUF.oel = function(ctx)
    local list = {}
    bereitlegen(list)
    list[#list + 1] = { ziel = 'motor', text = 'Motorhaube öffnen, Öleinfülldeckel abschrauben', anim = 'haube', dauer = 2500, haube = 'auf' }
    list[#list + 1] = { ziel = 'unten', text = 'Ölauffangwanne unter den Motor stellen', anim = 'heben', dauer = 1500, objekt = 'wanne' }
    list[#list + 1] = { ziel = 'unten', text = 'Ölablassschraube lösen', anim = 'unten', dauer = 3000, check = { 'easy' }, fehlerText = 'Abgerutscht – Schlüssel neu ansetzen.' }
    list[#list + 1] = { ziel = 'unten', text = 'Altöl läuft ab …', anim = 'unten', warten = 9000 }
    list[#list + 1] = { ziel = 'unten', text = 'Ölfilter wechseln', anim = 'unten', dauer = 3500, check = { 'easy', 'medium' }, fehlerText = 'Dichtring des Filters verkantet – nochmal.' }
    list[#list + 1] = { ziel = 'unten', text = 'Ablassschraube mit neuem Dichtring festziehen', anim = 'unten', dauer = 2500, check = { 'medium' },
        fehlerText = 'Zu fest angezogen – lösen und mit Gefühl nochmal.' }
    list[#list + 1] = { ziel = 'ablage', text = 'Kanister mit neuem Motoröl holen', anim = 'heben', dauer = 1200, tragen = 'kanister' }
    list[#list + 1] = { ziel = 'motor', text = 'Motoröl einfüllen – zwischen MIN und MAX', fuellen = { label = 'Motoröl', max = 5.0 } }
    list[#list + 1] = { ziel = 'motor', text = 'Ölstand am Messstab prüfen, Deckel zu, Haube schließen', anim = 'haube', dauer = 3000, ablegen = true, haube = 'zu' }
    list[#list + 1] = { ziel = 'unten', text = 'Auffangwanne mit Altöl wegräumen', anim = 'heben', dauer = 1500, objektWeg = 'wanne' }
    einpacken(list)
    return list
end

ABLAUF.bremsen = function(ctx)
    local list = {}
    bereitlegen(list)
    anhebenSchritt(list, ctx)
    for _, b in ipairs(ctx.raeder) do
        local r = radText(b)
        list[#list + 1] = { ziel = b, text = ('Rad abnehmen (%s)'):format(r), anim = 'rad', dauer = 2500, check = { 'easy' }, fehlerText = 'Schlüssel abgerutscht – neu ansetzen.' }
        list[#list + 1] = { ziel = 'ablage', text = 'Bremsscheibe und Beläge holen', anim = 'heben', dauer = 1200, tragen = 'kiste' }
        list[#list + 1] = { ziel = b, text = ('Bremssattel abschrauben, Kolben zurückdrücken (%s)'):format(r), anim = 'rad', dauer = 3500, ablegen = true, check = { 'easy', 'medium' },
            fehlerText = 'Kolben verkantet – nochmal gerade zurückdrücken.' }
        list[#list + 1] = { ziel = b, text = ('Scheibe und Beläge tauschen, Sattel montieren (%s)'):format(r), anim = 'rad', dauer = 4000, check = { 'medium' },
            fehlerText = 'Belag sitzt nicht richtig im Sattel – nochmal.' }
        list[#list + 1] = { ziel = b, text = ('Rad montieren – Muttern über Kreuz (%s)'):format(r), kreuz = true }
    end
    absenkenSchritt(list, ctx)
    list[#list + 1] = { ziel = 'motor', text = 'Bremsflüssigkeit prüfen, Bremse pumpen bis das Pedal hart ist', anim = 'haube', dauer = 3500, haube = 'auf' }
    list[#list + 1] = { ziel = 'motor', text = 'Haube schließen', anim = 'haube', dauer = 1200, haube = 'zu' }
    einpacken(list)
    return list
end

ABLAUF.motor = function(ctx)
    local list = {}
    bereitlegen(list)
    list[#list + 1] = { ziel = 'motor', text = 'Motorhaube öffnen, Fehlerspeicher auslesen', anim = 'pruefen', dauer = 3500, haube = 'auf' }
    list[#list + 1] = { ziel = 'motor', text = 'Riemen, Zündkerzen und defekte Teile ausbauen', anim = 'haube', dauer = 5000, check = { 'easy', 'medium' },
        fehlerText = 'Schraube rund gedreht – mit dem Ausdreher nochmal.' }
    list[#list + 1] = { ziel = 'ablage', text = 'Motor-Ersatzteile holen', anim = 'heben', dauer = 1200, tragen = 'kiste' }
    list[#list + 1] = { ziel = 'motor', text = 'Neue Teile einbauen, Dichtungen setzen', anim = 'haube', dauer = 6000, ablegen = true, check = { 'medium', 'medium', 'hard' },
        fehlerText = 'Dichtung verkantet – ausbauen und neu setzen.' }
    list[#list + 1] = { ziel = 'motor', text = 'Probelauf – auf Geräusche achten', anim = 'pruefen', warten = 6000, motorAn = true }
    list[#list + 1] = { ziel = 'motor', text = 'Fehlerspeicher löschen, Haube schließen', anim = 'pruefen', dauer = 2000, haube = 'zu' }
    einpacken(list)
    return list
end

ABLAUF.kuehlung = function(ctx)
    local list = {}
    bereitlegen(list)
    list[#list + 1] = { ziel = 'motor', text = 'Haube öffnen – Motor abkühlen lassen (Verbrühungsgefahr!)', anim = 'pruefen', warten = 6000, haube = 'auf' }
    list[#list + 1] = { ziel = 'unten', text = 'Auffangwanne unterstellen', anim = 'heben', dauer = 1500, objekt = 'wanne' }
    list[#list + 1] = { ziel = 'unten', text = 'Kühlmittel ablassen', anim = 'unten', dauer = 3000, check = { 'easy' }, fehlerText = 'Ablasshahn klemmt – nochmal.' }
    list[#list + 1] = { ziel = 'ablage', text = 'Kühler und Schläuche holen', anim = 'heben', dauer = 1200, tragen = 'kiste' }
    list[#list + 1] = { ziel = 'motor', text = 'Kühler und Schläuche tauschen, Schellen festziehen', anim = 'haube', dauer = 5000, ablegen = true, check = { 'easy', 'medium' },
        fehlerText = 'Schelle nicht fest – das tropft. Nochmal.' }
    list[#list + 1] = { ziel = 'ablage', text = 'Kühlmittel holen', anim = 'heben', dauer = 1200, tragen = 'kanister' }
    list[#list + 1] = { ziel = 'motor', text = 'Kühlmittel einfüllen – zwischen MIN und MAX', fuellen = { label = 'Kühlmittel', max = 7.0 } }
    list[#list + 1] = { ziel = 'motor', text = 'System entlüften – Motor laufen lassen', anim = 'pruefen', warten = 6000, motorAn = true, ablegen = true }
    list[#list + 1] = { ziel = 'motor', text = 'Deckel zu, Haube schließen', anim = 'haube', dauer = 1500, haube = 'zu' }
    list[#list + 1] = { ziel = 'unten', text = 'Auffangwanne wegräumen', anim = 'heben', dauer = 1500, objektWeg = 'wanne' }
    einpacken(list)
    return list
end

ABLAUF.karosserie = function()
    local list = {}
    bereitlegen(list)
    for _, s in ipairs({ { 'vorne', 'Front' }, { 'links', 'linke Seite' }, { 'hinten', 'Heck' }, { 'rechts', 'rechte Seite' } }) do
        list[#list + 1] = { ziel = s[1], text = ('Dellen ausbeulen (%s)'):format(s[2]), anim = 'hammer', dauer = 3500, check = { 'easy', 'medium' },
            fehlerText = 'Zu fest geschlagen – neue Delle. Nochmal vorsichtig.' }
    end
    list[#list + 1] = { ziel = 'ablage', text = 'Bleche und Anbauteile holen', anim = 'heben', dauer = 1200, tragen = 'kiste' }
    list[#list + 1] = { ziel = 'links', text = 'Neue Teile anpassen und verschweißen', anim = 'schweissen', dauer = 6000, ablegen = true, check = { 'medium', 'medium' },
        fehlerText = 'Schweißnaht durchgebrannt – nachschweißen.' }
    list[#list + 1] = { ziel = 'rechts', text = 'Spachteln und schleifen', anim = 'schleifen', dauer = 5000, check = { 'easy' } }
    list[#list + 1] = { ziel = 'vorne', text = 'Grundieren und lackieren', anim = 'schleifen', dauer = 5000, check = { 'medium' }, fehlerText = 'Läufer im Lack – anschleifen und nochmal.' }
    einpacken(list)
    return list
end

ABLAUF.getriebe = function(ctx)
    local list = {}
    bereitlegen(list)
    anhebenSchritt(list, ctx)
    list[#list + 1] = { ziel = 'unten', text = 'Auffangwanne unterstellen', anim = 'heben', dauer = 1500, objekt = 'wanne' }
    list[#list + 1] = { ziel = 'unten', text = 'Getriebeöl-Ablassschraube lösen', anim = 'unten', dauer = 3000, check = { 'easy' } }
    list[#list + 1] = { ziel = 'unten', text = 'Getriebeöl läuft ab …', anim = 'unten', warten = 7000 }
    list[#list + 1] = { ziel = 'unten', text = 'Kardanwelle und Schaltgestänge lösen', anim = 'unten', dauer = 5000, check = { 'easy', 'medium' } }
    list[#list + 1] = { ziel = 'unten', text = 'Getriebe abstützen und ausbauen', anim = 'unten', dauer = 6000, check = { 'medium', 'hard' },
        fehlerText = 'Getriebe verkantet – neu ausrichten.' }
    list[#list + 1] = { ziel = 'ablage', text = 'Kupplungs- und Getriebesatz holen', anim = 'heben', dauer = 1200, tragen = 'kiste' }
    list[#list + 1] = { ziel = 'unten', text = 'Kupplung zentrieren, Getriebe einbauen', anim = 'unten', dauer = 7000, ablegen = true, check = { 'medium', 'medium', 'hard' },
        fehlerText = 'Kupplungsscheibe nicht zentriert – Getriebe geht nicht rein. Nochmal.' }
    list[#list + 1] = { ziel = 'ablage', text = 'Getriebeöl holen', anim = 'heben', dauer = 1200, tragen = 'kanister' }
    list[#list + 1] = { ziel = 'unten', text = 'Getriebeöl einfüllen – bis zur Kontrollbohrung', fuellen = { label = 'Getriebeöl', max = 2.5 } }
    list[#list + 1] = { ziel = 'unten', text = 'Einfüllschraube festziehen, Wanne wegräumen', anim = 'unten', dauer = 2000, ablegen = true, objektWeg = 'wanne' }
    absenkenSchritt(list, ctx)
    einpacken(list)
    return list
end

ABLAUF.tank = function()
    return {
        { ziel = 'tank', text = 'Tankdeckel öffnen, Absaugpumpe anschließen', anim = 'rad', dauer = 3000, check = { 'easy' }, fehlerText = 'Schlauch rutscht ab – nochmal.' },
        { ziel = 'tank', text = 'Falscher Kraftstoff wird abgepumpt …', anim = 'pruefen', warten = 14000 },
        { ziel = 'tank', text = 'Pumpe abklemmen, Tankdeckel schließen', anim = 'rad', dauer = 2000 },
    }
end

ABLAUF.batterie = function()
    local list = {}
    bereitlegen(list)
    list[#list + 1] = { ziel = 'motor', text = 'Motorhaube öffnen, Batterie freilegen', anim = 'haube', dauer = 2000, haube = 'auf' }
    list[#list + 1] = { ziel = 'motor', text = 'Minuspol (–) zuerst abklemmen', anim = 'haube', dauer = 2000, check = { 'easy' },
        fehlerText = 'Funken! Immer zuerst den Minuspol – nochmal sauber ansetzen.' }
    list[#list + 1] = { ziel = 'motor', text = 'Pluspol (+) abklemmen, Halterung lösen', anim = 'haube', dauer = 2500, check = { 'easy' } }
    list[#list + 1] = { ziel = 'motor', text = 'Alte Batterie herausheben', anim = 'haube', dauer = 2000, tragen = 'kiste' }
    list[#list + 1] = { ziel = 'ablage', text = 'Alte Batterie abstellen (Altbatterie zurück an den Händler), neue nehmen', anim = 'heben', dauer = 1500, ablegen = true, tragen = 'kiste' }
    list[#list + 1] = { ziel = 'motor', text = 'Neue Batterie einsetzen und festschrauben', anim = 'haube', dauer = 3000, ablegen = true, check = { 'easy' } }
    list[#list + 1] = { ziel = 'motor', text = 'Pluspol (+) zuerst anklemmen, dann Minuspol (–)', anim = 'haube', dauer = 2500, check = { 'medium' },
        fehlerText = 'Falsche Reihenfolge – Kurzschlussgefahr! Nochmal.' }
    list[#list + 1] = { ziel = 'motor', text = 'Bordelektronik prüfen, Haube schließen', anim = 'pruefen', dauer = 2500, haube = 'zu' }
    einpacken(list)
    return list
end

ABLAUF.waschen = function()
    local list = {
        { ziel = 'ablage', text = 'Eimer mit Wasser und Autoshampoo bereitstellen', anim = 'heben', dauer = 1500, objekt = 'wanne' },
    }
    for _, s in ipairs({ { 'vorne', 'Front' }, { 'links', 'linke Seite' }, { 'hinten', 'Heck' }, { 'rechts', 'rechte Seite' } }) do
        list[#list + 1] = { ziel = s[1], text = ('Einschäumen und schrubben (%s)'):format(s[2]), anim = 'schleifen', dauer = 3500 }
    end
    list[#list + 1] = { ziel = 'links', text = 'Mit klarem Wasser abspülen', anim = 'schleifen', warten = 4000 }
    list[#list + 1] = { ziel = 'rechts', text = 'Trockenledern – keine Wasserflecken', anim = 'schleifen', dauer = 3000, check = { 'easy' }, fehlerText = 'Schlieren – nochmal nachwischen.' }
    list[#list + 1] = { ziel = 'ablage', text = 'Eimer wegräumen', anim = 'heben', dauer = 1200, objektWeg = 'wanne' }
    return list
end

ABLAUF.scheiben = function()
    local list = {}
    bereitlegen(list)
    list[#list + 1] = { ziel = 'links', text = 'Glassplitter entfernen, Innenraum absaugen', anim = 'schleifen', dauer = 3500 }
    list[#list + 1] = { ziel = 'vorne', text = 'Alte Kleberaupe abschneiden', anim = 'haube', dauer = 3000, check = { 'easy' }, fehlerText = 'Lack angeritzt – vorsichtiger schneiden.' }
    list[#list + 1] = { ziel = 'ablage', text = 'Neue Scheibe(n) holen', anim = 'heben', dauer = 1200, tragen = 'kiste' }
    list[#list + 1] = { ziel = 'vorne', text = 'Kleber in einer durchgehenden Raupe auftragen', anim = 'haube', dauer = 3000, ablegen = true, check = { 'medium' },
        fehlerText = 'Kleberaupe unterbrochen – würde undicht. Nochmal.' }
    list[#list + 1] = { ziel = 'vorne', text = 'Scheibe einsetzen und gleichmäßig andrücken', anim = 'haube', dauer = 3500, check = { 'medium' }, fehlerText = 'Scheibe sitzt schief – neu ausrichten.' }
    list[#list + 1] = { ziel = 'vorne', text = 'Kleber aushärten lassen', anim = 'pruefen', warten = 8000 }
    einpacken(list)
    return list
end

local TUNING = {
    motor = function(list)
        list[#list + 1] = { ziel = 'ablage', text = 'Tuningteile für den Motor holen', anim = 'heben', dauer = 1200, tragen = 'kiste' }
        list[#list + 1] = { ziel = 'motor', text = 'Haube öffnen, Ansaugung und Turbolader montieren', anim = 'haube', dauer = 5000, ablegen = true, haube = 'auf',
            check = { 'medium', 'medium' }, fehlerText = 'Ladeluftschlauch nicht dicht – nochmal.' }
        list[#list + 1] = { ziel = 'motor', text = 'Steuergerät neu programmieren', anim = 'pruefen', warten = 5000 }
        list[#list + 1] = { ziel = 'motor', text = 'Probelauf, Haube schließen', anim = 'pruefen', warten = 4000, motorAn = true, haube = 'zu' }
    end,
    bremsen = function(list, ctx)
        for i = 1, math.min(2, #ctx.raeder) do
            local b = ctx.raeder[i]
            list[#list + 1] = { ziel = b, text = 'Sportbremsanlage montieren', anim = 'rad', dauer = 3500, check = { 'medium' }, fehlerText = 'Sattel nicht fest – nochmal.' }
        end
    end,
    getriebe = function(list)
        list[#list + 1] = { ziel = 'unten', text = 'Sportgetriebe und Kupplung einbauen', anim = 'unten', dauer = 6000, check = { 'medium', 'hard' }, fehlerText = 'Getriebe verkantet – neu ausrichten.' }
    end,
    fahrwerk = function(list, ctx)
        for _, b in ipairs(ctx.raeder) do
            list[#list + 1] = { ziel = b, text = 'Gewindefahrwerk einbauen', anim = 'rad', dauer = 3000, check = { 'easy' } }
        end
        list[#list + 1] = { ziel = 'vorne', text = 'Spur und Sturz einstellen', anim = 'pruefen', dauer = 3000, check = { 'medium' }, fehlerText = 'Spur stimmt nicht – nachjustieren.' }
    end,
    lack = function(list)
        list[#list + 1] = { ziel = 'vorne', text = 'Fahrzeug abkleben', anim = 'schleifen', dauer = 3000 }
        list[#list + 1] = { ziel = 'links', text = 'Anschleifen', anim = 'schleifen', dauer = 3500 }
        list[#list + 1] = { ziel = 'rechts', text = 'Lackieren – gleichmäßig, ohne Läufer', anim = 'schleifen', dauer = 4000, check = { 'medium' }, fehlerText = 'Läufer im Lack – anschleifen und nochmal.' }
        list[#list + 1] = { ziel = 'hinten', text = 'Klarlack auftragen und trocknen lassen', anim = 'pruefen', warten = 6000 }
    end,
    anbau = function(list)
        list[#list + 1] = { ziel = 'ablage', text = 'Anbauteile holen', anim = 'heben', dauer = 1200, tragen = 'kiste' }
        list[#list + 1] = { ziel = 'vorne', text = 'Anbauteile montieren', anim = 'haube', dauer = 4000, ablegen = true, check = { 'easy' } }
        list[#list + 1] = { ziel = 'rechts', text = 'Ausrichten und festschrauben', anim = 'rad', dauer = 3000, check = { 'easy' } }
    end,
}
local TUNING_REIHENFOLGE = { 'motor', 'getriebe', 'bremsen', 'fahrwerk', 'anbau', 'lack' }

ABLAUF.tuning = function(ctx)
    local list = {}
    bereitlegen(list)
    local hoch = ctx.gruppen.bremsen or ctx.gruppen.getriebe or ctx.gruppen.fahrwerk
    if hoch then anhebenSchritt(list, ctx) end
    for _, g in ipairs(TUNING_REIHENFOLGE) do
        if ctx.gruppen[g] and g ~= 'lack' and g ~= 'anbau' then TUNING[g](list, ctx) end
    end
    if hoch then absenkenSchritt(list, ctx) end
    if ctx.gruppen.anbau then TUNING.anbau(list, ctx) end
    if ctx.gruppen.lack then TUNING.lack(list, ctx) end
    einpacken(list)
    return list
end

-- Schrottplatz: Gebrauchtteil ausbauen
local AUSBAU = {
    motor = { ziel = 'motor', anim = 'haube', haube = true, texte = { 'Anbauteile und Kabelbaum lösen', 'Motorlager lösen, Motor mit dem Kran herausheben' } },
    getriebe = { ziel = 'unten', anim = 'unten', texte = { 'Kardanwelle und Schaltgestänge lösen', 'Getriebe abstützen und ausbauen' } },
    kuehlung = { ziel = 'motor', anim = 'haube', haube = true, texte = { 'Kühlmittel ablassen, Schläuche abziehen', 'Kühler ausbauen' } },
    karosserie = { ziel = 'links', anim = 'schweissen', texte = { 'Brauchbare Bleche heraustrennen', 'Anbauteile abschrauben' } },
}

ABLAUF.ausbau = function(ctx)
    local list = {}
    bereitlegen(list)
    if ctx.teil == 'reifen' or ctx.teil == 'bremsen' then
        anhebenSchritt(list, ctx)
        for _, b in ipairs(ctx.raeder) do
            list[#list + 1] = { ziel = b, text = ctx.teil == 'reifen' and 'Rad abschrauben' or 'Rad ab, Bremsscheibe und Sattel ausbauen', anim = 'rad', dauer = 3000, check = { 'easy' },
                tragen = ctx.teil == 'reifen' and 'reifen' or 'kiste' }
            list[#list + 1] = { ziel = 'ablage', text = 'Teil zur Ablage bringen', anim = 'heben', dauer = 1000, ablegen = true }
            if ctx.teil == 'bremsen' then break end
        end
        absenkenSchritt(list, ctx)
    else
        local a = AUSBAU[ctx.teil] or AUSBAU.karosserie
        if a.haube then list[#list + 1] = { ziel = a.ziel, text = 'Motorhaube öffnen', anim = 'haube', dauer = 1500, haube = 'auf' } end
        list[#list + 1] = { ziel = a.ziel, text = a.texte[1], anim = a.anim, dauer = 4000, check = { 'easy' } }
        list[#list + 1] = { ziel = a.ziel, text = a.texte[2], anim = a.anim, dauer = 5000, check = { 'medium' }, tragen = 'kiste', fehlerText = 'Hängt noch fest – nochmal ansetzen.' }
        list[#list + 1] = { ziel = 'ablage', text = 'Teil zur Ablage bringen', anim = 'heben', dauer = 1000, ablegen = true }
        if a.haube then list[#list + 1] = { ziel = a.ziel, text = 'Haube schließen', anim = 'haube', dauer = 1200, haube = 'zu' } end
    end
    einpacken(list)
    return list
end

local TITEL = { reifen = 'Reifenwechsel', oel = 'Ölwechsel', bremsen = 'Bremsen erneuern', motor = 'Motor instand setzen', kuehlung = 'Kühlsystem erneuern',
    karosserie = 'Karosserie instand setzen', getriebe = 'Getriebe & Kupplung tauschen', tank = 'Tank abpumpen',
    waschen = 'Fahrzeug waschen', scheiben = 'Scheiben erneuern', tuning = 'Tuning einbauen', ausbau = 'Gebrauchtteil ausbauen', batterie = 'Batterie wechseln' }

---------------------------------------------------------------------------
-- Einstieg
---------------------------------------------------------------------------

---Führt die Arbeitsschritte für ein Bauteil aus.
---@return boolean fertig, integer fehler
function StarteArbeit(veh, key, info)
    if aktiv then return false, 0 end
    if not ABLAUF[key] then return false, 0 end
    if not IsVehicleSeatFree(veh, -1) or GetVehicleNumberOfPassengers(veh) > 0 then
        notify('Im Fahrzeug darf niemand sitzen.', 'error')
        return false, 0
    end
    local ctx = { werkstatt = info.werkstatt, raeder = raeder(veh), zweirad = GetVehicleClass(veh) == 8, gruppen = info.gruppen or {}, teil = info.teil }
    if #ctx.raeder == 0 then ctx.raeder = { 'wheel_lf' } end
    aktiv = { veh = veh, fehler = 0, objekte = {} }
    if RequestVehicleControl(veh) then SetVehicleEngineOn(veh, false, true, true) end

    local liste = ABLAUF[key](ctx)
    local texte = {}
    for i, s in ipairs(liste) do texte[i] = s.text end
    SendNUIMessage({ action = 'schritte', titel = TITEL[key], liste = texte, aktuell = 1, fehler = 0 })

    local i, fertig = 1, true
    while i <= #liste do
        SendNUIMessage({ action = 'schritteAktuell', aktuell = i })
        local res = schritt(liste[i])
        if res == false then fertig = false break end
        if res == true then i = i + 1 end
    end
    local fehlerAnzahl = aktiv.fehler
    aufraeumen()
    aktiv = nil
    return fertig, fehlerAnzahl
end

function ArbeitAktiv() return aktiv ~= nil end

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and aktiv then aufraeumen() end
end)
