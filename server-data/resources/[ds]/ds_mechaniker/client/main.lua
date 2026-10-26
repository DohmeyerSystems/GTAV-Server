-- Fahrzeugzustand für alle Spieler: Verschleiß beim Fahren, Auswirkungen (Bremsen, Reifen, Getriebe,
-- Öl, Kühlung), Bordcomputer-Warnungen, Motorstart, Notfall-Kit, Pannenhilfe-Ruf und NPC-Notdienst.

local WEAR = { 'oel', 'kuehlung', 'bremsen', 'reifen', 'getriebe' }
local LABEL = { oel = 'Öl', kuehlung = 'Kühlung', bremsen = 'Bremsen', reifen = 'Reifen', getriebe = 'Getriebe' }
local HANDLING = { 'fBrakeForce', 'fTractionCurveMax', 'fClutchChangeRateScaleUpShift', 'fClutchChangeRateScaleDownShift' }

local baseHandling = {}

function Notify(msg, kind, title)
    lib.notify({ title = title or 'Fahrzeug', description = msg, type = kind or 'inform', duration = 7000 })
end

local function exempt(veh)
    return Config.Ausgenommen[GetVehicleClass(veh)] == true
end

---Kontrolle über ein Fahrzeug holen (nötig für Reparatur-Natives)
function RequestVehicleControl(veh)
    if NetworkHasControlOfEntity(veh) then return true end
    local timeout = GetGameTimer() + 1500
    repeat
        NetworkRequestControlOfEntity(veh)
        Wait(50)
    until NetworkHasControlOfEntity(veh) or GetGameTimer() > timeout
    return NetworkHasControlOfEntity(veh)
end

---Arbeitsanimation am Fahrzeug mit Fortschrittsbalken
---@return boolean fertig
local SCHEIBEN = { [0] = 'window_lf', [1] = 'window_rf', [2] = 'window_lr', [3] = 'window_rr', [6] = 'windscreen', [7] = 'windscreen_r' }

---Anzahl zerbrochener Scheiben (heruntergelassene Fenster zählen nicht)
function KaputteScheiben(veh)
    local n, offen = 0, Entity(veh).state.ds_fenster or {}
    for i, bone in pairs(SCHEIBEN) do
        if GetEntityBoneIndexByName(veh, bone) ~= -1 and not IsVehicleWindowIntact(veh, i) and not offen[tostring(i)] then n = n + 1 end
    end
    return n
end

function WorkOnVehicle(veh, art, dauer, label)
    TaskTurnPedToFaceEntity(cache.ped, veh, 800)
    Wait(800)
    local hood = art == 'haube' and NetworkHasControlOfEntity(veh)
    if hood then SetVehicleDoorOpen(veh, 4, false, false) end
    local anim
    if art == 'haube' then anim = { dict = 'mini@repair', clip = 'fixing_a_ped', flag = 1 }
    elseif art == 'rad' then anim = { dict = 'anim@amb@clubhouse@tutorial@bkr_tut_ig3@', clip = 'machinic_loop_mechandplayer', flag = 1 }
    elseif art == 'schweissen' then anim = { scenario = 'WORLD_HUMAN_WELDING' }
    else anim = { scenario = 'WORLD_HUMAN_VEHICLE_MECHANIC' } end
    local done = lib.progressBar({
        duration = dauer, label = label, useWhileDead = false, canCancel = true,
        disable = { move = true, car = true, combat = true }, anim = anim,
    })
    ClearPedTasks(cache.ped)
    if hood then SetVehicleDoorShut(veh, 4, false) end
    return done
end

---------------------------------------------------------------------------
-- Zustand anwenden (vom Server an den Owner des Fahrzeugs)
---------------------------------------------------------------------------

RegisterNetEvent('ds_mechaniker:client:anwenden', function(netId, art, wert)
    if GetInvokingResource() or not NetworkDoesEntityExistWithNetworkId(netId) then return end
    local veh = NetToVeh(netId)
    if veh == 0 then return end
    if art == 'scheiben' then
        -- kommt an alle Spieler: Scheiben lokal heil machen; heruntergelassene Fenster stellt nur der Owner wieder her
        for i = 0, 7 do FixVehicleWindow(veh, i) end
        if NetworkHasControlOfEntity(veh) and Entity(veh).state.ds_fenster then
            for i = 0, 3 do if Entity(veh).state.ds_fenster[tostring(i)] then RollDownWindow(veh, i) end end
        end
        return
    end
    if not RequestVehicleControl(veh) then return end
    if art == 'motor' then
        if GetVehicleEngineHealth(veh) < wert then SetVehicleEngineHealth(veh, wert + 0.0) end
        SetVehicleUndriveable(veh, false)
    elseif art == 'karosserie' then
        local engine, fuel, dirt = GetVehicleEngineHealth(veh), GetVehicleFuelLevel(veh), GetVehicleDirtLevel(veh)
        local burst = {}
        for i = 0, 7 do burst[i] = IsVehicleTyreBurst(veh, i, false) end
        -- SetVehicleFixed macht auch die Scheiben heil – die sind ein eigener Auftrag (Scheiben erneuern)
        local scheiben, offen = {}, Entity(veh).state.ds_fenster or {}
        for i, bone in pairs(SCHEIBEN) do
            if GetEntityBoneIndexByName(veh, bone) ~= -1 and not IsVehicleWindowIntact(veh, i) and not offen[tostring(i)] then scheiben[#scheiben + 1] = i end
        end
        SetVehicleFixed(veh)
        SetVehicleDeformationFixed(veh)
        SetVehicleEngineHealth(veh, engine)
        SetVehicleFuelLevel(veh, fuel)
        SetVehicleDirtLevel(veh, dirt)
        for i, b in pairs(burst) do
            if b then SetVehicleTyreBurst(veh, i, true, 1000.0) end
        end
        for _, i in ipairs(scheiben) do SmashVehicleWindow(veh, i) end
        for i = 0, 3 do if offen[tostring(i)] then RollDownWindow(veh, i) end end
        if wert < 1000 then SetVehicleBodyHealth(veh, wert + 0.0) end
    elseif art == 'motorAus' then
        SetVehicleEngineOn(veh, false, true, true)
    elseif art == 'waschen' then
        SetVehicleDirtLevel(veh, 0.0)
        WashDecalsFromVehicle(veh, 1.0)
    elseif art == 'reifen' or art == 'reifenFlicken' then
        for i = 0, 7 do SetVehicleTyreFixed(veh, i) end
    end
    if art == 'reifenFlicken' or art == 'fahrbereit' then
        if GetVehicleEngineHealth(veh) > 0 then SetVehicleUndriveable(veh, false) end
    end
end)

---------------------------------------------------------------------------
-- Auswirkungen auf das Fahrverhalten (nur beim Fahrer, pro Fahrzeug)
---------------------------------------------------------------------------

local function applyEffects(veh, t)
    local base = baseHandling[veh]
    if not base then
        base = {}
        for _, field in ipairs(HANDLING) do base[field] = GetVehicleHandlingFloat(veh, 'CHandlingData', field) end
        baseHandling[veh] = base
    end
    local brake = t.bremsen >= 40 and 1.0 or 0.35 + 0.65 * (t.bremsen / 40)
    local grip = t.reifen >= 50 and 1.0 or 0.7 + 0.3 * (t.reifen / 50)
    local shift = t.getriebe >= 40 and 1.0 or 0.4 + 0.6 * (t.getriebe / 40)
    local factors = { fBrakeForce = brake, fTractionCurveMax = grip, fClutchChangeRateScaleUpShift = shift, fClutchChangeRateScaleDownShift = shift }
    base.applied = base.applied or {}
    for field, factor in pairs(factors) do
        factor = math.floor(factor * 50 + 0.5) / 50 -- nur bei spürbarer Änderung neu setzen
        if base.applied[field] ~= factor then
            base.applied[field] = factor
            SetVehicleHandlingFloat(veh, 'CHandlingData', field, base[field] * factor)
        end
    end
end

local function restoreHandling(veh)
    local base = baseHandling[veh]
    baseHandling[veh] = nil
    if not base or not DoesEntityExist(veh) then return end
    for _, field in ipairs(HANDLING) do SetVehicleHandlingFloat(veh, 'CHandlingData', field, base[field]) end
end

local function warnOnEnter(t, electric)
    local due = {}
    for _, k in ipairs(WEAR) do
        if not (k == 'oel' and electric) and t[k] < Config.Warnung then due[#due + 1] = ('%s %d %%'):format(LABEL[k], math.floor(t[k])) end
    end
    if #due > 0 then
        Notify(('Wartung fällig: %s. Bitte eine Werkstatt aufsuchen.'):format(table.concat(due, ', ')), 'warning', 'Bordcomputer')
    end
end

local function loadState(veh)
    local st = Entity(veh).state.ds_teile
    if st then return st end
    if not NetworkGetEntityIsNetworked(veh) then return end
    return lib.callback.await('ds_mechaniker:server:laden', false, VehToNet(veh))
end

---------------------------------------------------------------------------
-- Verformung (Dellen) messen und nach dem Ausparken wiederherstellen
---------------------------------------------------------------------------

local function verformungMessen(veh)
    local min, max = GetModelDimensions(GetEntityModel(veh))
    local hx, hy = (max.x - min.x) / 2, (max.y - min.y) / 2
    local punkte = {}
    for _, fx in ipairs({ -0.8, 0.0, 0.8 }) do
        for _, fy in ipairs({ -0.85, -0.42, 0.0, 0.42, 0.85 }) do
            for _, z in ipairs({ min.z * 0.5, (min.z + max.z) * 0.25, max.z * 0.6 }) do
                local x, y = fx * hx, fy * hy
                local m = #GetVehicleDeformationAtPos(veh, x, y, z)
                if m > 0.02 then
                    punkte[#punkte + 1] = { math.floor(x * 100) / 100, math.floor(y * 100) / 100, math.floor(z * 100) / 100, math.floor(m * 1000) / 1000 }
                end
            end
        end
    end
    return punkte
end

local function verformen(veh, punkte)
    local engine, body = GetVehicleEngineHealth(veh), GetVehicleBodyHealth(veh)
    for _, p in ipairs(punkte) do
        for _ = 1, 6 do
            if #GetVehicleDeformationAtPos(veh, p[1], p[2], p[3]) >= p[4] * 0.85 then break end
            SetVehicleDamage(veh, p[1], p[2], p[3], 120.0, 0.6, true)
            Wait(0)
        end
    end
    -- Dellen eindrücken kostet Werte – die gespeicherten wiederherstellen
    SetVehicleEngineHealth(veh, engine)
    SetVehicleBodyHealth(veh, body)
end

AddStateBagChangeHandler('ds_verformung', nil, function(bagName, _, value)
    if type(value) ~= 'table' then return end
    CreateThread(function()
        local veh, timeout = 0, GetGameTimer() + 5000
        while veh == 0 and GetGameTimer() < timeout do
            veh = GetEntityFromStateBagName(bagName)
            Wait(100)
        end
        if veh == 0 then return end
        Wait(1000) -- Fahrzeug-Eigenschaften (Motor/Karosserie) zuerst setzen lassen
        if not NetworkHasControlOfEntity(veh) then return end -- nur der Besitzer verformt (wird synchronisiert)
        verformen(veh, value)
        TriggerServerEvent('ds_mechaniker:server:verformungAngewendet', VehToNet(veh))
    end)
end)

local tracking = false

local function track(veh)
    if tracking or exempt(veh) then return end
    tracking = true
    CreateThread(function()
        local st = loadState(veh)
        if not st then tracking = false return end
        local t, version = table.clone(st), st.v
        local electric = GetIsVehicleElectric(GetEntityModel(veh))
        local netId = NetworkGetEntityIsNetworked(veh) and VehToNet(veh)
        local lastPos, lastBody, lastSync = GetEntityCoords(veh), GetVehicleBodyHealth(veh), GetGameTimer()
        local startBody = lastBody
        local dirty, warned = false, {}
        warnOnEnter(t, electric)

        local function sync()
            if not dirty or not netId then return end
            dirty, lastSync = false, GetGameTimer()
            local data = { km = t.km, v = version }
            for _, k in ipairs(WEAR) do data[k] = t[k] end
            TriggerServerEvent('ds_mechaniker:server:verschleiss', netId, data)
        end

        local function warnOnce(key, msg)
            if warned[key] then return end
            warned[key] = true
            Notify(msg, 'error', 'Bordcomputer')
        end

        while cache.vehicle == veh and cache.seat == -1 and DoesEntityExist(veh) do
            Wait(1000)
            -- nach einer Reparatur den neuen Stand übernehmen
            local live = Entity(veh).state.ds_teile
            if live and live.v ~= version then
                t, version, warned = table.clone(live), live.v, {}
            end

            local running = GetIsVehicleEngineRunning(veh)
            local pos = GetEntityCoords(veh)
            local dist = #(pos - lastPos)
            lastPos = pos
            if dist > 0.5 and dist < 120.0 then -- Teleports ignorieren
                local km = dist / 1000
                t.km = t.km + km
                for _, k in ipairs(WEAR) do
                    if not (k == 'oel' and electric) then t[k] = math.max(0, t[k] - Config.Verschleiss[k] * km) end
                end
                dirty = true
            end

            local speed = GetEntitySpeed(veh)
            if speed > 8.0 and IsControlPressed(0, 72) and GetEntitySpeedVector(veh, true).y > 0 then
                t.bremsen = math.max(0, t.bremsen - Config.Verschleiss.bremsenHart)
            end
            if IsVehicleInBurnout(veh) then t.reifen = math.max(0, t.reifen - Config.Verschleiss.reifenBurnout) end
            if running and GetVehicleCurrentRpm(veh) > 0.97 then t.getriebe = math.max(0, t.getriebe - Config.Verschleiss.getriebeDrehzahl) end

            local body = GetVehicleBodyHealth(veh)
            local drop = lastBody - body
            lastBody = body
            if drop > 5 then
                t.kuehlung = math.max(0, t.kuehlung - drop * Config.Verschleiss.kuehlungUnfall)
                dirty = true
            end

            -- Folgeschäden: ohne Öl/Kühlung leidet der Motor
            if running then
                local dmg, rpm = 0, GetVehicleCurrentRpm(veh)
                if not electric then
                    if t.oel <= 0 then dmg = dmg + 4 elseif t.oel < 10 then dmg = dmg + 0.5 end
                end
                if t.kuehlung <= 0 then dmg = dmg + 3
                elseif t.kuehlung < 25 and rpm > 0.6 then dmg = dmg + (25 - t.kuehlung) * 0.08 end
                local engine = GetVehicleEngineHealth(veh)
                if dmg > 0 and engine > 0 then SetVehicleEngineHealth(veh, math.max(0.0, engine - dmg)) end

                if not electric and t.oel < 10 then warnOnce('oel', 'Öldruck-Warnleuchte! Sofort Öl wechseln lassen, sonst Motorschaden.') end
                if t.kuehlung < 15 then warnOnce('kuehlung', 'Motortemperatur zu hoch! Kühlsystem prüfen lassen.') end
                if t.getriebe < 15 and speed > 5.0 and math.random() < 0.04 then
                    warnOnce('getriebe', 'Die Kupplung rutscht – Getriebe dringend prüfen lassen.')
                    CreateThread(function()
                        local stop = GetGameTimer() + 900
                        while GetGameTimer() < stop do DisableControlAction(0, 71, true) Wait(0) end
                    end)
                end
            end
            if t.bremsen < 15 then warnOnce('bremsen', 'Bremsen quietschen und greifen schlecht.') end
            if t.reifen < 15 then warnOnce('reifen', 'Reifenprofil abgefahren – Rutschgefahr.') end
            if t.reifen <= 0 and speed > 15.0 and math.random() < 0.01 then
                SetVehicleTyreBurst(veh, math.random() < 0.5 and 0 or 1, false, 1000.0)
            end

            applyEffects(veh, t)
            if GetGameTimer() - lastSync > Config.SyncInterval then sync() end
        end
        sync()
        -- Beim Aussteigen/Einparken: Dellen speichern, wenn sich an der Karosserie etwas geändert hat
        if netId and DoesEntityExist(veh) and math.abs(GetVehicleBodyHealth(veh) - startBody) > 1.0 then
            TriggerServerEvent('ds_mechaniker:server:verformung', netId, verformungMessen(veh))
        end
        restoreHandling(veh)
        tracking = false
    end)
end

lib.onCache('seat', function(seat)
    if seat == -1 and cache.vehicle then
        local veh = cache.vehicle
        SetTimeout(0, function() track(veh) end)
    end
end)

CreateThread(function()
    if cache.vehicle and cache.seat == -1 then track(cache.vehicle) end
end)

---Für ds_fahrzeug: Springt der Motor an?
exports('CanStartEngine', function(veh)
    if not veh then return true end
    if Entity(veh).state.ds_tuning then return false, 'Die bestellten Tuningteile sind noch nicht eingebaut (Werkstatt).' end
    if exempt(veh) then return true end
    -- Batterie: leer → nur Klicken, schwach → Anlasser orgelt
    local teile = Entity(veh).state.ds_teile
    local batterie = teile and tonumber(teile.batterie) or 100
    if NetworkGetEntityIsNetworked(veh) then TriggerServerEvent('ds_mechaniker:server:anlassen', VehToNet(veh)) end
    if batterie < Config.Batterie.startMin then return false, 'Klick … klick … Batterie leer. Starthilfe (Kabel + zweites Auto) oder neue Batterie (Werkstatt).' end
    if batterie < Config.Batterie.startSchwach and math.random() < 0.5 then return false, 'Der Anlasser orgelt nur schwach – Batterie fast leer. Nochmal versuchen …' end
    local engine = GetVehicleEngineHealth(veh)
    if engine <= 100 then return false, 'Der Motor springt nicht an – Motorschaden.' end
    if engine < 300 and math.random() < 0.5 then return false, 'Der Motor stottert und geht wieder aus. Nochmal versuchen …' end
    return true
end)

---------------------------------------------------------------------------
-- Notfall-Kit
---------------------------------------------------------------------------

lib.callback.register('ds_mechaniker:client:notfallkit', function()
    if cache.vehicle then Notify('Steig dafür aus.', 'error') return end
    local veh = lib.getClosestVehicle(GetEntityCoords(cache.ped), 4.0, false)
    if not veh then Notify('Kein Fahrzeug in der Nähe.', 'error') return end
    if not NetworkGetEntityIsNetworked(veh) then return end
    if WorkOnVehicle(veh, 'haube', 20000, 'Notreparatur …') then
        Notify('Notdürftig repariert. Fahr damit direkt in eine Werkstatt.', 'success')
        return VehToNet(veh)
    end
end)

lib.callback.register('ds_mechaniker:client:reparaturkit', function()
    if cache.vehicle then Notify('Steig dafür aus.', 'error') return end
    local veh = lib.getClosestVehicle(GetEntityCoords(cache.ped), 4.0, false)
    if not veh then Notify('Kein Fahrzeug in der Nähe.', 'error') return end
    if not NetworkGetEntityIsNetworked(veh) then return end
    for _, s in ipairs(Config.Reparaturkit.schritte) do
        if not WorkOnVehicle(veh, s.anim, s.dauer, s.label) then
            Notify('Reparatur abgebrochen – das Kit ist nicht verbraucht.', 'inform')
            return
        end
    end
    return VehToNet(veh)
end)

---------------------------------------------------------------------------
-- NPC-Mechaniker (Notdienst-Werkstatt, Pannendienst)
---------------------------------------------------------------------------

local function spawnWorker(veh, fern)
    local hash = lib.requestModel('s_m_y_xmech_02')
    local min, max = GetModelDimensions(GetEntityModel(veh))
    local front = GetOffsetFromEntityInWorldCoords(veh, 0.0, max.y + 0.7, 0.0)
    local start = front
    if fern then
        local found, safe = GetSafeCoordForPed(front.x + 25.0, front.y + 10.0, front.z, false, 16)
        start = found and safe or GetOffsetFromEntityInWorldCoords(veh, 15.0, 15.0, 0.0)
    end
    local ped = CreatePed(4, hash, start.x, start.y, start.z, 0.0, false, true)
    SetModelAsNoLongerNeeded(hash)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetEntityInvincible(ped, true)
    if fern then
        TaskGoToCoordAnyMeans(ped, front.x, front.y, front.z, 1.0, 0, false, 786603, 0.0)
        local timeout = GetGameTimer() + 25000
        while #(GetEntityCoords(ped) - front) > 1.5 and GetGameTimer() < timeout do Wait(250) end
        if #(GetEntityCoords(ped) - front) > 1.5 then SetEntityCoords(ped, front.x, front.y, front.z - 1.0, false, false, false, false) end
    else
        SetEntityCoords(ped, front.x, front.y, front.z - 1.0, false, false, false, false)
    end
    TaskTurnPedToFaceEntity(ped, veh, 1000)
    Wait(1000)
    lib.requestAnimDict('mini@repair')
    TaskPlayAnim(ped, 'mini@repair', 'fixing_a_ped', 8.0, -8.0, -1, 1, 0, false, false, false)
    if NetworkHasControlOfEntity(veh) then SetVehicleDoorOpen(veh, 4, false, false) end
    return ped
end

local function dismissWorker(ped, veh)
    if veh and DoesEntityExist(veh) and NetworkHasControlOfEntity(veh) then SetVehicleDoorShut(veh, 4, false) end
    if not ped or not DoesEntityExist(ped) then return end
    ClearPedTasks(ped)
    TaskWanderStandard(ped, 10.0, 10)
    SetTimeout(15000, function() if DoesEntityExist(ped) then DeleteEntity(ped) end end)
end

local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end

local function notdienstWerkstatt()
    local veh = cache.vehicle
    if not veh or cache.seat ~= -1 then return end
    local offer = lib.callback.await('ds_mechaniker:server:notdienstAngebot', false, VehToNet(veh))
    if not offer then return end
    if offer.besetzt then
        return Notify(('Die Werkstatt ist mit Mechanikern besetzt. Ruf sie mit /%s oder geh zu den Mechanikern in der Halle.'):format(Config.Ruf.befehl), 'inform', 'Notdienst')
    end
    if offer.nichts then return Notify('Der Notdienst findet nichts, was er reparieren müsste.', 'inform', 'Notdienst') end
    local answer = lib.alertDialog({
        header = 'Notdienst-Werkstatt',
        content = ('Kein Mechaniker im Dienst. Der Notdienst repariert nur das Nötigste (alles auf %d %%):\n\n%s\n\n**Preis: %s**'):format(
            Config.Notdienst.ziel, table.concat(offer.posten, '\n'), money(offer.preis)),
        centered = true, cancel = true, labels = { confirm = 'Reparieren lassen', cancel = 'Abbrechen' },
    })
    if answer ~= 'confirm' then return end
    TaskLeaveVehicle(cache.ped, veh, 0)
    Wait(2000)
    FreezeEntityPosition(veh, true)
    local ped = spawnWorker(veh, false)
    local done = lib.progressBar({ duration = offer.dauer, label = 'Der Notdienst arbeitet am Fahrzeug …', canCancel = true, disable = { car = true, combat = true } })
    FreezeEntityPosition(veh, false)
    dismissWorker(ped, veh)
    if not done then return Notify('Abgebrochen.', 'error', 'Notdienst') end
    local ok, msg = lib.callback.await('ds_mechaniker:server:notdienstFertig', false)
    Notify(msg, ok and 'success' or 'error', 'Notdienst')
end

local function huPruefstelle()
    local veh = cache.vehicle
    if not veh or cache.seat ~= -1 then return end
    local answer = lib.alertDialog({
        header = 'Prüfstelle – Hauptuntersuchung',
        content = ('Der Prüfer kontrolliert Motor, Karosserie, Bremsen, Reifen, Kühlung, Öl und Getriebe. Bei erheblichen Mängeln gibt es keine Plakette – die Gebühr wird trotzdem fällig.\n\n**Gebühr: %s**'):format(money(Config.HU.npcPreis)),
        centered = true, cancel = true, labels = { confirm = 'HU machen', cancel = 'Abbrechen' },
    })
    if answer ~= 'confirm' then return end
    TaskLeaveVehicle(cache.ped, veh, 0)
    Wait(2000)
    FreezeEntityPosition(veh, true)
    local ped = spawnWorker(veh, false)
    local done = lib.progressBar({ duration = Config.HU.dauer, label = 'Der Prüfer untersucht das Fahrzeug …', canCancel = true, disable = { car = true, combat = true } })
    FreezeEntityPosition(veh, false)
    dismissWorker(ped, veh)
    if not done then return Notify('Abgebrochen.', 'error', 'Prüfstelle') end
    TaskEnterVehicle(cache.ped, veh, 5000, -1, 1.0, 1, 0)
    Wait(3000)
    local ok, msg = lib.callback.await('ds_mechaniker:server:huNpc', false, VehToNet(veh))
    lib.notify({ title = 'Prüfstelle', description = msg, type = ok and 'success' or 'error', duration = 12000 })
end

local function openPruefstelle()
    lib.registerContext({
        id = 'ds_mech_pruefstelle', title = 'Los Santos Customs',
        options = {
            { title = 'Hauptuntersuchung (HU)', description = ('Prüfstelle · %s'):format(money(Config.HU.npcPreis)), icon = 'clipboard-check', onSelect = function() CreateThread(huPruefstelle) end },
            { title = 'Werkstatt-Notdienst', description = 'Nur wenn kein Mechaniker im Dienst ist – repariert das Nötigste', icon = 'wrench', onSelect = function() CreateThread(notdienstWerkstatt) end },
        },
    })
    lib.showContext('ds_mech_pruefstelle')
end

for _, ort in ipairs(Config.Notdienst.orte) do
    local shown = false
    lib.points.new({
        coords = ort.coords,
        distance = Config.Notdienst.radius,
        nearby = function()
            local show = cache.vehicle and cache.seat == -1
            if show and not shown then lib.showTextUI('[E] Prüfstelle & Notdienst', { icon = 'wrench' }) shown = true end
            if not show and shown then lib.hideTextUI() shown = false end
            if show and IsControlJustReleased(0, 38) then openPruefstelle() end
        end,
        onExit = function() if shown then lib.hideTextUI() shown = false end end,
    })
end

local function npcPannendienst()
    local veh = cache.vehicle or GetVehiclePedIsIn(cache.ped, true)
    if veh == 0 or #(GetEntityCoords(veh) - GetEntityCoords(cache.ped)) > 15.0 then
        return Notify('Kein Mechaniker im Dienst. Für den Pannendienst musst du bei deinem Fahrzeug sein.', 'error', 'Pannenhilfe')
    end
    local answer = lib.alertDialog({
        header = 'Kein Mechaniker im Dienst',
        content = ('Soll der Pannendienst kommen? Er macht das Fahrzeug vor Ort notdürftig fahrbereit (Motor, Öl, Kühlung, Reifen flicken) – den Rest muss eine Werkstatt machen.\n\n**Preis: %s**'):format(money(Config.Pannendienst.preis)),
        centered = true, cancel = true, labels = { confirm = 'Pannendienst rufen', cancel = 'Abbrechen' },
    })
    if answer ~= 'confirm' then return end
    local ok, anfahrt = lib.callback.await('ds_mechaniker:server:pannendienst', false, VehToNet(veh))
    if not ok then return Notify(anfahrt or 'Nicht möglich.', 'error', 'Pannenhilfe') end
    Notify(('Der Pannendienst ist unterwegs (ca. %d Min.). Bleib beim Fahrzeug.'):format(math.max(1, math.floor(anfahrt / 60000 + 0.5))), 'success', 'Pannenhilfe')
    Wait(anfahrt)
    if not DoesEntityExist(veh) or #(GetEntityCoords(veh) - GetEntityCoords(cache.ped)) > 40.0 then
        return Notify('Der Pannendienst hat dich nicht angetroffen.', 'error', 'Pannenhilfe')
    end
    local ped = spawnWorker(veh, true)
    Wait(Config.Pannendienst.dauer)
    dismissWorker(ped, veh)
    local done, msg = lib.callback.await('ds_mechaniker:server:notdienstFertig', false)
    Notify(msg, done and 'success' or 'error', 'Pannenhilfe')
end

---------------------------------------------------------------------------
-- Pannenhilfe rufen
---------------------------------------------------------------------------

local function streetName()
    local c = GetEntityCoords(cache.ped)
    local street = GetStreetNameAtCoord(c.x, c.y, c.z)
    return GetStreetNameFromHashKey(street)
end

local function pannenhilfe()
    local input = lib.inputDialog('Pannenhilfe rufen', {
        { type = 'select', label = 'Was brauchst du?', required = true, default = 'panne', options = {
            { value = 'panne', label = 'Pannenhilfe vor Ort' },
            { value = 'abschleppen', label = 'Abschleppen' },
        } },
        { type = 'input', label = 'Was ist passiert?', placeholder = 'z. B. Motor qualmt, Reifen platt', max = 200 },
    })
    if not input then return end
    local res = lib.callback.await('ds_mechaniker:server:ruf', false, input[1], input[2] or '', streetName())
    if not res then return end
    if res.fehler then return Notify(res.fehler, 'error', 'Pannenhilfe') end
    if res.ok then
        return Notify(('Die Werkstatt wurde benachrichtigt (%d Mechaniker im Dienst). Bleib in der Nähe.'):format(res.anzahl), 'success', 'Pannenhilfe')
    end
    if res.keiner then npcPannendienst() end
end

RegisterCommand(Config.Ruf.befehl, function() CreateThread(pannenhilfe) end, false)
TriggerEvent('chat:addSuggestion', '/' .. Config.Ruf.befehl, 'Mechaniker oder Pannendienst rufen')
lib.addRadialItem({ id = 'ds_pannenhilfe', label = 'Pannenhilfe rufen', icon = 'wrench', onSelect = function() CreateThread(pannenhilfe) end })

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    lib.removeRadialItem('ds_pannenhilfe')
    for veh in pairs(baseHandling) do restoreHandling(veh) end
end)
