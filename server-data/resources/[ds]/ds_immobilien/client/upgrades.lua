-- Ausbauten (Client): Menü, Kameras ansehen, Wandtresor, PIN-Eingabe, Hinlegen im Bett, Klingelton, Bewegungsmelder.

local function notify(msg, kind) lib.notify({ title = 'Immobilien', description = msg, type = kind or 'inform', duration = 7000 }) end
local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end
local U = Config.Upgrades

---PIN abfragen (nil = abgebrochen)
function ImmoPinEingabe(titel)
    local input = lib.inputDialog(titel or 'PIN eingeben', { { type = 'input', label = 'PIN', password = true, required = true, min = Config.Pin.laenge[1], max = Config.Pin.laenge[2] } })
    return input and tostring(input[1]) or nil
end

---Callback mit PIN-Rückfrage: Server antwortet 'pin' → abfragen und erneut senden
function ImmoMitPin(name, ...)
    local args = { ... }
    local ok, msg = lib.callback.await(name, false, table.unpack(args))
    if not ok and msg == 'pin' then
        local pin = ImmoPinEingabe()
        if not pin then return false end
        args[#args + 1] = pin
        ok, msg = lib.callback.await(name, false, table.unpack(args))
    end
    if not ok and msg and msg ~= 'pin' then notify(msg, 'error') end
    return ok
end

---------------------------------------------------------------------------
-- Ausbauten-Menü (Verwaltung → Ausbauten)
---------------------------------------------------------------------------

local function kaufen(id, art, wert, zurueck)
    local ok, msg = lib.callback.await('ds_immo:server:upgradeKaufen', false, id, art, wert)
    notify(msg or (ok and 'Erledigt.' or 'Nicht möglich.'), ok and 'success' or 'error')
    if ok then ImmoAusbauten(id, zurueck) end
end

function ImmoAusbauten(id, zurueck)
    CreateThread(function()
        local d = lib.callback.await('ds_immo:server:upgradeInfo', false, id)
        if not d then return notify('Kein Zugriff.', 'error') end
        local u = d.u or {}
        local options = {}
        local function eintrag(art, extra)
            local c = U[art]
            local hat = u[art]
            options[#options + 1] = { title = c.label, description = hat and ('Eingebaut · %s'):format(extra or c.text) or ('%s · %s'):format(money(c.preis), c.text),
                icon = hat and 'check' or 'screwdriver-wrench', disabled = (hat and not extra) or not d.besitzer,
                onSelect = function()
                    if lib.alertDialog({ header = c.label, content = ('%s\n\nPreis: **%s** (vom Bankkonto)'):format(c.text, money(c.preis)), cancel = true, centered = true, labels = { confirm = 'Einbauen lassen' } }) ~= 'confirm' then return end
                    kaufen(id, art, nil, zurueck)
                end }
        end
        eintrag('kamera')
        eintrag('bewegungsmelder')
        eintrag('lagerpin')
        if d.innen then
            local c = U.wandtresor
            options[#options + 1] = { title = c.label, icon = u.wandtresor and 'vault' or 'screwdriver-wrench', disabled = not d.besitzer,
                description = u.wandtresor and 'Eingebaut – hier hinstellen, um ihn zu versetzen (kostenlos)' or ('%s · %s'):format(money(c.preis), c.text),
                onSelect = function()
                    if not d.drin then return notify('Stell dich drinnen an die Stelle, an die der Tresor soll.', 'error') end
                    if lib.alertDialog({ header = c.label, content = u.wandtresor and 'Tresor an deine Position versetzen?' or ('Tresor hier einbauen lassen für **%s**? Danach einen Code einstellen.'):format(money(c.preis)),
                        cancel = true, centered = true }) ~= 'confirm' then return end
                    kaufen(id, 'wandtresor', nil, zurueck)
                end }
        end
        local st = U.stauraum
        local naechste = st.stufen[(d.stauraum or 0) + 1]
        options[#options + 1] = { title = st.label, icon = 'couch', disabled = not naechste or not d.besitzer,
            description = naechste and ('Stufe %d: +%d drinnen, +%d im Garten · %s'):format((d.stauraum or 0) + 1, naechste.innen, naechste.garten, money(naechste.preis))
                or ('Höchste Stufe (%d)'):format(d.stauraum),
            onSelect = function() kaufen(id, 'stauraum', nil, zurueck) end }
        local toene = {}
        for _, t in ipairs(Config.Klingeltoene) do toene[#toene + 1] = { value = t.key, label = t.label } end
        options[#options + 1] = { title = U.klingel.label, icon = 'bell', description = d.klingel and ('Aktuell: %s – jederzeit wechselbar'):format(d.klingelton or 'Summer') or ('%s · %s'):format(money(U.klingel.preis), U.klingel.text),
            onSelect = function()
                local input = lib.inputDialog('Klingelton', { { type = 'select', label = 'Ton', options = toene, default = d.klingelton or 'summer', required = true } })
                if input then kaufen(id, 'klingelton', input[1], zurueck) end
            end }
        lib.registerContext({ id = 'ds_immo_ausbauten', title = 'Ausbauten', menu = zurueck, options = options })
        lib.showContext('ds_immo_ausbauten')
    end)
end

---------------------------------------------------------------------------
-- Kameras ansehen
---------------------------------------------------------------------------

local kameraAn = false

function ImmoKameras(id)
    if kameraAn then return end
    local ok, liste = lib.callback.await('ds_immo:server:kameras', false, id)
    if not ok then return notify(liste or 'Keine Kameras.', 'error') end
    kameraAn = true
    local idx, drehung, neigung = 1, 0.0, -20.0
    local cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    local function setzen()
        local k = liste[idx]
        local p = k.pos
        local blick
        local pos
        if k.tuer then
            -- Türkamera: über der Tür, Blick auf den Bereich davor
            local h = math.rad((p.w or 0.0))
            pos = vec3(p.x - math.sin(h) * 0.5, p.y + math.cos(h) * 0.5, p.z + 1.6) -- ein Stück Richtung Tür, Blick zurück
            blick = (p.w or 0.0) + 180.0
        else
            pos = vec3(p.x, p.y, p.z + 0.3)
            blick = (k.rot and k.rot.z or 0.0)
        end
        SetFocusPosAndVel(pos.x, pos.y, pos.z, 0.0, 0.0, 0.0)
        SetCamCoord(cam, pos.x, pos.y, pos.z)
        SetCamRot(cam, neigung, 0.0, blick + drehung, 2)
        SetCamFov(cam, 70.0)
    end
    setzen()
    RenderScriptCams(true, false, 0, true, true)
    SetTimecycleModifier('scanline_cam_cheap')
    SetTimecycleModifierStrength(1.0)
    lib.showTextUI('[Q]/[E] Kamera wechseln · [Pfeiltasten] schwenken · [Rücktaste] beenden', { icon = 'video' })
    CreateThread(function()
        while kameraAn do
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true) -- Push-to-Talk
            local k = liste[idx]
            SetTextFont(4) SetTextScale(0.5, 0.5) SetTextColour(255, 255, 255, 220) SetTextOutline()
            BeginTextCommandDisplayText('STRING')
            AddTextComponentSubstringPlayerName(('CAM %d · %s · %02d:%02d'):format(idx, k.label, GetClockHours(), GetClockMinutes()))
            EndTextCommandDisplayText(0.03, 0.04)
            local neu = false
            if IsDisabledControlJustPressed(0, 44) then idx = idx > 1 and idx - 1 or #liste drehung = 0.0 neu = true end
            if IsDisabledControlJustPressed(0, 38) then idx = idx < #liste and idx + 1 or 1 drehung = 0.0 neu = true end
            if IsDisabledControlPressed(0, 174) then drehung = math.min(80.0, drehung + 0.8) neu = true end
            if IsDisabledControlPressed(0, 175) then drehung = math.max(-80.0, drehung - 0.8) neu = true end
            if IsDisabledControlPressed(0, 172) then neigung = math.min(10.0, neigung + 0.5) neu = true end
            if IsDisabledControlPressed(0, 173) then neigung = math.max(-60.0, neigung - 0.5) neu = true end
            if neu then setzen() end
            if IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 200) then kameraAn = false end
            Wait(0)
        end
        RenderScriptCams(false, false, 0, true, true)
        DestroyCam(cam, false)
        ClearFocus()
        ClearTimecycleModifier()
        lib.hideTextUI()
    end)
end

---------------------------------------------------------------------------
-- Wandtresor (Target-Zone im Objekt)
---------------------------------------------------------------------------

local tresorZone, tresorKey

local function tresorCode()
    local o = Drin and Objekte[Drin.id]
    local t = o and o.upgrades and o.upgrades.wandtresor
    local felder = {}
    if t and t.code then felder[#felder + 1] = { type = 'input', label = 'Alter Code', password = true, required = true } end
    felder[#felder + 1] = { type = 'input', label = ('Neuer Code (%d–%d Ziffern)'):format(Config.Pin.laenge[1], Config.Pin.laenge[2]), password = true, required = true }
    local input = lib.inputDialog('Tresorcode', felder)
    if not input then return end
    local ok, msg = lib.callback.await('ds_immo:server:tresor', false, 'code', { alt = t and t.code and input[1] or nil, neu = input[#input] })
    notify(msg or (ok and 'Gespeichert.' or 'Nicht möglich.'), ok and 'success' or 'error')
end

CreateThread(function()
    while true do
        Wait(1000)
        local o = Drin and Objekte[Drin.id]
        local t = o and o.upgrades and o.upgrades.wandtresor
        local key = t and ('%d:%.2f:%.2f:%.2f'):format(Drin.id, t.x, t.y, t.z) or nil
        if key ~= tresorKey then
            if tresorZone then exports.ox_target:removeZone(tresorZone) tresorZone = nil end
            tresorKey = key
            if t then
                tresorZone = exports.ox_target:addSphereZone({ coords = vec3(t.x, t.y, t.z), radius = 0.9, options = {
                    { name = 'ds_immo_tresor', icon = 'fa-solid fa-vault', label = 'Wandtresor öffnen', distance = 2.0,
                        onSelect = function()
                            local ob = Drin and Objekte[Drin.id]
                            if not (ob and ob.upgrades and ob.upgrades.wandtresor and ob.upgrades.wandtresor.code) then return notify('Erst einen Code einstellen.', 'error') end
                            local pin = ImmoPinEingabe('Tresorcode')
                            if not pin then return end
                            local ok, msg = lib.callback.await('ds_immo:server:tresor', false, 'oeffnen', pin)
                            if not ok and msg then notify(msg, 'error') end
                        end },
                    { name = 'ds_immo_tresor_bohren', icon = 'fa-solid fa-screwdriver', label = 'Aufbohren', distance = 2.0,
                        canInteract = function() return Drin ~= nil and ImmoRolle(Drin.id) == nil end, onSelect = function() ImmoTresorBohren() end },
                    { name = 'ds_immo_tresor_code', icon = 'fa-solid fa-key', label = 'Code einstellen', distance = 2.0,
                        canInteract = function() return Drin ~= nil and ImmoRolle(Drin.id) ~= nil end, onSelect = tresorCode },
                } })
            end
        end
    end
end)

---------------------------------------------------------------------------
-- Bett: Hinlegen und erholen
---------------------------------------------------------------------------

local liegt = false

function ImmoHinlegen(m)
    if liegt then return end
    liegt = true
    local ped = cache.ped
    local p = m.pos
    SetEntityCoords(ped, p.x, p.y, p.z + 0.65, false, false, false, false)
    SetEntityHeading(ped, ((m.rot and m.rot.z) or 0.0) + 180.0)
    lib.requestAnimDict('timetable@tracy@sleep@', 3000)
    TaskPlayAnim(ped, 'timetable@tracy@sleep@', 'idle_c', 3.0, 3.0, -1, 1, 0, false, false, false)
    lib.showTextUI('Ausruhen … [Rücktaste] aufstehen', { icon = 'bed' })
    CreateThread(function()
        local naechste = GetGameTimer() + Config.Erholung.intervall * 1000
        while liegt do
            DisableControlAction(0, 30, true) DisableControlAction(0, 31, true) DisableControlAction(0, 21, true) DisableControlAction(0, 22, true)
            if IsDisabledControlJustPressed(0, 177) or IsControlJustPressed(0, 177) or not Drin then liegt = false end
            if GetGameTimer() >= naechste then
                naechste = GetGameTimer() + Config.Erholung.intervall * 1000
                if lib.callback.await('ds_immo:server:erholen', false, m.id) then
                    local hp, max = GetEntityHealth(ped), GetEntityMaxHealth(ped)
                    if hp > 0 and hp < max then SetEntityHealth(ped, math.min(max, hp + Config.Erholung.leben)) end
                end
            end
            Wait(0)
        end
        StopAnimTask(ped, 'timetable@tracy@sleep@', 'idle_c', 2.0)
        ClearPedTasks(ped)
        lib.hideTextUI()
    end)
end

---------------------------------------------------------------------------
-- Klingelton und Bewegungsmelder
---------------------------------------------------------------------------

function ImmoKlingelton(key)
    for _, t in ipairs(Config.Klingeltoene) do
        if t.key == key then return PlaySoundFrontend(-1, t.name, t.set, true) end
    end
    PlaySoundFrontend(-1, 'DOOR_BUZZ', 'MP_PLAYER_APARTMENT', true)
end

RegisterNetEvent('ds_immo:client:bewegung', function()
    PlaySoundFrontend(-1, 'Beep_Red', 'DLC_HEIST_HACKING_SNAKE_SOUNDS', true)
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if kameraAn then kameraAn = false RenderScriptCams(false, false, 0, true, true) ClearFocus() ClearTimecycleModifier() end
    if tresorZone then exports.ox_target:removeZone(tresorZone) end
end)
