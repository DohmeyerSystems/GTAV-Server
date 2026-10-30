-- Übungen (Client): Szenen erzeugen, Testpersonen steuern (wer den Ped kontrolliert, setzt den Zustand um),
-- Polizei-Aktionen per ox_target, Admin-Menü.

local function notify(text, typ) lib.notify({ title = 'Übung', description = text, type = typ or 'inform', duration = 7000 }) end

local function isCop()
    local j = exports.qbx_core:GetPlayerData()?.job
    return j ~= nil and j.type == Config.JobPolizei and j.onduty == true
end

local function laden(model)
    local hash = type(model) == 'number' and model or joaat(model)
    if not IsModelInCdimage(hash) then return nil end
    lib.requestModel(hash, 10000)
    return hash
end

local function boden(v)
    local ok, z = GetGroundZFor_3dCoord(v.x, v.y, v.z + 2.0, false)
    return vector3(v.x, v.y, ok and z or v.z)
end

local function vorne(h) local r = math.rad(h) return vector3(-math.sin(r), math.cos(r), 0.0) end
local function rechts(h) local r = math.rad(h) return vector3(math.cos(r), math.sin(r), 0.0) end

local function warteNetz(e)
    local bis = GetGameTimer() + 3000
    while not NetworkGetEntityIsNetworked(e) and GetGameTimer() < bis do Wait(50) end
    return NetworkGetEntityIsNetworked(e)
end

---------------------------------------------------------------------------
-- Szene erzeugen (dieser Client wurde vom Server ausgewählt)
---------------------------------------------------------------------------

local function pedErzeugen(model, pos, h)
    local hash = laden(model) or laden('a_m_y_genstreet_01')
    local ped = CreatePed(4, hash, pos.x, pos.y, pos.z, h, true, true)
    SetModelAsNoLongerNeeded(hash)
    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedKeepTask(ped, true)
    SetPedFleeAttributes(ped, 0, false)
    SetPedCanBeDraggedOut(ped, true)
    return ped
end

local function fahrzeugErzeugen(model, plate, pos, h)
    local hash = laden(model) or laden('asea')
    local veh = CreateVehicle(hash, pos.x, pos.y, pos.z, h, true, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityAsMissionEntity(veh, true, true)
    SetVehicleNumberPlateText(veh, plate)
    SetVehicleOnGroundProperly(veh)
    SetVehicleEngineOn(veh, true, true, false)
    return veh
end

RegisterNetEvent('ds_uebung:client:szene', function(d)
    if GetInvokingResource() then return end
    local basis, h = vector3(d.coords.x, d.coords.y, d.coords.z), d.heading or 0.0
    local liste, patient = {}, nil
    local fahrzeugNr = 0
    for _, t in ipairs(d.teile) do
        if t.t == 'fahrzeug' then
            fahrzeugNr = fahrzeugNr + 1
            local pos = boden(basis + vorne(h) * (t.abstand or 0.0))
            local veh = fahrzeugErzeugen(t.model, t.plate, pos, fahrzeugNr == 2 and (h + 75.0) % 360 or h)
            if t.art == 'unfall' then
                SetVehicleEngineHealth(veh, 250.0)
                SetVehicleBodyHealth(veh, 350.0)
                SetVehicleDamage(veh, 0.0, fahrzeugNr == 2 and -1.6 or 1.8, 0.2, 500.0, 200.0, true)
                SmashVehicleWindow(veh, 6)
                SetVehicleEngineOn(veh, false, true, true)
                SetVehicleIndicatorLights(veh, 0, true) SetVehicleIndicatorLights(veh, 1, true)
            elseif t.art == 'gestohlen' then
                SmashVehicleWindow(veh, 0)
                SetVehicleEngineOn(veh, false, true, true)
            end
            if warteNetz(veh) then liste[#liste + 1] = { net = VehToNet(veh) } end
        elseif t.t == 'person' then
            local ped
            if t.fahrzeug then
                local pos = boden(basis)
                local veh = fahrzeugErzeugen(t.fahrzeug.model, t.fahrzeug.plate, pos, h)
                ped = pedErzeugen(t.model, pos + vector3(0.0, 0.0, 1.0), h)
                TaskWarpPedIntoVehicle(ped, veh, -1)
                if t.fahrzeug.faehrt then TaskVehicleDriveWander(ped, veh, 14.0, 786603) end
                if warteNetz(veh) then liste[#liste + 1] = { net = VehToNet(veh) } end
            else
                local roh = basis + rechts(h) * 3.5 + vorne(h) * (t.abstand or 0.0)
                local ok, sicher = GetSafeCoordForPed(roh.x, roh.y, roh.z, true, 16)
                local pos = boden(ok and sicher or roh)
                ped = pedErzeugen(t.model, pos, (h + 90.0) % 360)
                if t.szenario then TaskStartScenarioInPlace(ped, t.szenario, 0, true) end
            end
            if warteNetz(ped) then liste[#liste + 1] = { net = PedToNet(ped), cid = t.cid, betrunken = t.betrunken } end
        elseif t.t == 'patient' then
            patient = { szenario = t.szenario, pos = boden(basis + rechts(h) * 2.5 + vorne(h) * (t.abstand or 0.0)) }
        end
    end
    lib.callback.await('ds_uebung:server:angemeldet', false, d.id, liste)
    if patient then lib.callback.await('ds_uebung:server:patient', false, d.id, patient.szenario, patient.pos) end
end)

---------------------------------------------------------------------------
-- Zustand umsetzen: nur der Client, der den Ped kontrolliert
---------------------------------------------------------------------------

local lokal = {} -- [ped] = { cuffed, flucht, boden, betrunken, angehalten }

local function copPed(serverId)
    local pl = GetPlayerFromServerId(serverId)
    return pl ~= -1 and GetPlayerPed(pl) or 0
end

local function sireneHinten(veh)
    local pos = GetEntityCoords(veh)
    for _, v in ipairs(GetGamePool('CVehicle')) do
        if v ~= veh and IsVehicleSirenOn(v) and #(GetEntityCoords(v) - pos) < 28.0 then
            local fahrer = GetPedInVehicleSeat(v, -1)
            if fahrer ~= 0 and IsPedAPlayer(fahrer) then return true end
        end
    end
    return false
end

CreateThread(function()
    lib.requestAnimDict('mp_arresting')
    lib.requestClipSet('move_m@drunk@verydrunk')
    while true do
        Wait(500)
        for _, ped in ipairs(GetGamePool('CPed')) do
            local st = not IsPedAPlayer(ped) and NetworkGetEntityIsNetworked(ped) and Entity(ped).state or nil
            if st and st.ds_uebung and NetworkHasControlOfEntity(ped) then
                local l = lokal[ped] or {}
                lokal[ped] = l
                if st.ds_uebung.betrunken and not l.betrunken then SetPedMovementClipset(ped, 'move_m@drunk@verydrunk', 1.0) l.betrunken = true end

                -- Fesseln
                local cuffed = st.ds_uebung_cuffed == true
                if cuffed then
                    if not l.cuffed then ClearPedTasks(ped) l.cuffed = true end
                    SetEnableHandcuffs(ped, true)
                    if not IsPedInAnyVehicle(ped, false) and not IsEntityPlayingAnim(ped, 'mp_arresting', 'idle', 3) and not IsPedRagdoll(ped) then
                        TaskPlayAnim(ped, 'mp_arresting', 'idle', 8.0, -8.0, -1, 49, 0, false, false, false)
                    end
                elseif l.cuffed then
                    l.cuffed = false
                    SetEnableHandcuffs(ped, false)
                    StopAnimTask(ped, 'mp_arresting', 'idle', 1.0)
                    TaskStandStill(ped, -1)
                end

                -- Eskortieren
                local esc = st.ds_uebung_escort
                if esc and esc ~= false then
                    local cp = copPed(esc)
                    if cp ~= 0 and not IsEntityAttachedToEntity(ped, cp) then
                        AttachEntityToEntity(ped, cp, 11816, 0.38, 0.45, 0.0, 0.0, 0.0, 0.0, false, false, false, false, 2, true)
                    end
                elseif IsEntityAttached(ped) then
                    DetachEntity(ped, true, false)
                end

                -- Sitzplatz (In Fahrzeug setzen / Aussteigen lassen)
                local sitz = st.ds_uebung_sitz
                if type(sitz) == 'table' then
                    local veh = NetworkDoesNetworkIdExist(sitz.veh) and NetToVeh(sitz.veh) or 0
                    if veh ~= 0 and GetVehiclePedIsIn(ped, false) ~= veh then
                        if IsEntityAttached(ped) then DetachEntity(ped, true, false) end
                        TaskWarpPedIntoVehicle(ped, veh, sitz.sitz)
                    end
                elseif sitz == false and IsPedInAnyVehicle(ped, false) and not l.aussteigen then
                    l.aussteigen = true
                    TaskLeaveVehicle(ped, GetVehiclePedIsIn(ped, false), 0)
                    SetTimeout(4000, function() l.aussteigen = nil if not l.cuffed then TaskStandStill(ped, -1) end end)
                end

                -- Flucht
                local fl = st.ds_uebung_flucht
                if fl and fl ~= false and not cuffed then
                    if not l.flucht then
                        l.flucht = true
                        local veh = GetVehiclePedIsIn(ped, false)
                        if veh ~= 0 and GetPedInVehicleSeat(veh, -1) == ped then
                            SetDriverAbility(ped, 1.0) SetDriverAggressiveness(ped, 1.0)
                            TaskVehicleDriveWander(ped, veh, 42.0, 786468)
                        else
                            ClearPedTasks(ped)
                            TaskSmartFleePed(ped, copPed(fl) ~= 0 and copPed(fl) or PlayerPedId(), 400.0, -1, false, false)
                        end
                    end
                elseif l.flucht then
                    l.flucht = false
                end

                -- Zu Boden gebracht
                if st.ds_uebung_boden and st.ds_uebung_boden ~= l.boden then
                    l.boden = st.ds_uebung_boden
                    ClearPedTasksImmediately(ped)
                    SetPedToRagdoll(ped, 3500, 3500, 0, false, false, false)
                    SetTimeout(3800, function() if not l.cuffed then TaskHandsUp(ped, 15000, 0, -1, true) end end)
                end

                -- Fahrer hält an, wenn hinter ihm Blaulicht ist (wer flieht, fährt weiter)
                local veh = GetVehiclePedIsIn(ped, false)
                if veh ~= 0 and GetPedInVehicleSeat(veh, -1) == ped and not l.flucht and not l.angehalten and GetEntitySpeed(veh) > 2.0 and sireneHinten(veh) then
                    l.angehalten = true
                    SetVehicleIndicatorLights(veh, 1, true)
                    TaskVehicleTempAction(ped, veh, 27, 600000)
                end
            end
        end
        for ped in pairs(lokal) do if not DoesEntityExist(ped) then lokal[ped] = nil end end
    end
end)

---------------------------------------------------------------------------
-- Polizei an der Testperson (ox_target)
---------------------------------------------------------------------------

local function st(e) return Entity(e).state end
local function istUebung(e) return not IsPedAPlayer(e) and NetworkGetEntityIsNetworked(e) and st(e).ds_uebung ~= nil end
local function net(e) return PedToNet(e) end

local function ausweis(e)
    local r = lib.callback.await('ds_uebung:server:ausweis', false, net(e))
    if not r then return end
    if r.flucht then return notify('Die Person dreht sich um und rennt los!', 'error') end
    local function lic(x) return x and '✅ gültig' or '❌ keine' end
    local fahndung = r.warrant and ('\n\n**⚠ FAHNDUNG AKTIV:** %s'):format(r.warrant.grund) or ''
    lib.alertDialog({
        header = 'Personenkontrolle (Übung)',
        content = ('**%s**  \nGeburtsdatum: %s  \nNationalität: %s  \nBürger-ID: %s\n\nFührerschein: %s  \nWaffenschein: %s%s\n\n*Im MDT unter der Bürger-ID abrufbar.*')
            :format(r.name, r.birthdate, r.nationality, r.citizenid, lic(r.licences.driver), lic(r.licences.weapon), fahndung),
        centered = true,
    })
end

local function alkohol(e)
    if not lib.progressCircle({ duration = 5000, label = 'Atemalkoholtest …', position = 'bottom', canCancel = true, disable = { move = true, car = true, combat = true } }) then return end
    local w = lib.callback.await('ds_uebung:server:alkohol', false, net(e))
    if not w then return end
    lib.alertDialog({ header = 'Atemalkohol', content = ('Messwert: **%.2f ‰**%s'):format(w, w >= 0.8 and '\n\nÜber der Grenze für das Führen eines Fahrzeugs.' or ''), centered = true })
end

local function fesseln(e, an)
    if an then
        lib.requestAnimDict('mp_arrest_paired')
        TaskPlayAnim(cache.ped, 'mp_arrest_paired', 'cop_p2_back_left', 8.0, -8.0, 3750, 48, 0, false, false, false)
        Wait(3000)
    end
    local ok, msg = lib.callback.await('ds_uebung:server:fesseln', false, net(e), an)
    if not ok and msg then notify(msg, 'error') end
end

local function freieRueckbank(veh)
    for sitz = 1, math.max(1, GetVehicleMaxNumberOfPassengers(veh) - 1) do
        if IsVehicleSeatFree(veh, sitz) then return sitz end
    end
    return IsVehicleSeatFree(veh, 0) and 0 or nil
end

local function insFahrzeug(e)
    local veh = lib.getClosestVehicle(GetEntityCoords(cache.ped), 6.0, false)
    local sitz = veh and freieRueckbank(veh)
    if not sitz then return notify('Kein freier Platz in der Nähe.', 'error') end
    lib.callback.await('ds_uebung:server:sitz', false, net(e), VehToNet(veh), sitz)
end

local function durchsuchen(e)
    if not lib.progressCircle({ duration = 3500, label = 'Durchsuchen …', position = 'bottom', canCancel = true, disable = { move = true, combat = true },
        anim = { dict = 'anim@gangops@facility@servers@bodysearch@', clip = 'player_search' } }) then return end
    local ok, msg = lib.callback.await('ds_uebung:server:durchsuchen', false, net(e))
    if not ok and msg then notify(msg, 'error') end
end

local function abfuehren(e)
    if lib.alertDialog({ header = 'Übung beenden', content = 'Person abführen und die Testperson entfernen? Akte, Strafregister und Fahndung im MDT bleiben bis „Testdaten löschen“.', centered = true, cancel = true }) ~= 'confirm' then return end
    lib.callback.await('ds_uebung:server:abfuehren', false, net(e))
end

exports.ox_target:addGlobalPed({
    { name = 'ds_uebung_ausweis', icon = 'fa-solid fa-id-card', label = 'Ausweis verlangen', distance = 2.5,
      canInteract = function(e) return istUebung(e) and isCop() end, onSelect = function(d) ausweis(d.entity) end },
    { name = 'ds_uebung_alkohol', icon = 'fa-solid fa-wine-bottle', label = 'Atemalkoholtest', distance = 1.8,
      canInteract = function(e) return istUebung(e) and isCop() end, onSelect = function(d) alkohol(d.entity) end },
    { name = 'ds_uebung_boden', icon = 'fa-solid fa-person-falling', label = 'Festhalten / zu Boden bringen', distance = 2.5,
      canInteract = function(e) return istUebung(e) and isCop() and st(e).ds_uebung_flucht and st(e).ds_uebung_flucht ~= false end,
      onSelect = function(d) lib.callback.await('ds_uebung:server:festhalten', false, net(d.entity)) end },
    { name = 'ds_uebung_cuff', icon = 'fa-solid fa-handcuffs', label = 'Handschellen anlegen', distance = 1.6,
      canInteract = function(e) return istUebung(e) and isCop() and not st(e).ds_uebung_cuffed end, onSelect = function(d) fesseln(d.entity, true) end },
    { name = 'ds_uebung_uncuff', icon = 'fa-solid fa-unlock', label = 'Handschellen abnehmen', distance = 1.6,
      canInteract = function(e) return istUebung(e) and isCop() and st(e).ds_uebung_cuffed == true end, onSelect = function(d) fesseln(d.entity, false) end },
    { name = 'ds_uebung_suchen', icon = 'fa-solid fa-magnifying-glass', label = 'Durchsuchen', distance = 2.0,
      canInteract = function(e) return istUebung(e) and isCop() end, onSelect = function(d) durchsuchen(d.entity) end },
    { name = 'ds_uebung_eskorte', icon = 'fa-solid fa-person-walking-arrow-right', label = 'Eskortieren / Loslassen', distance = 2.0,
      canInteract = function(e) return istUebung(e) and isCop() and st(e).ds_uebung_cuffed == true end,
      onSelect = function(d) lib.callback.await('ds_uebung:server:eskorte', false, net(d.entity)) end },
    { name = 'ds_uebung_fahrzeug', icon = 'fa-solid fa-car-side', label = 'In Fahrzeug setzen', distance = 2.5,
      canInteract = function(e) return istUebung(e) and isCop() and st(e).ds_uebung_cuffed == true and lib.getClosestVehicle(GetEntityCoords(cache.ped), 6.0, false) ~= nil end,
      onSelect = function(d) insFahrzeug(d.entity) end },
    { name = 'ds_uebung_ende', icon = 'fa-solid fa-building-shield', label = 'Abführen (Übung beenden)', distance = 2.5,
      canInteract = function(e) return istUebung(e) and isCop() and st(e).ds_uebung_cuffed == true end, onSelect = function(d) abfuehren(d.entity) end },
})

local function uebungImFahrzeug(veh)
    for sitz = -1, GetVehicleMaxNumberOfPassengers(veh) - 1 do
        local p = GetPedInVehicleSeat(veh, sitz)
        if p ~= 0 and istUebung(p) then return p end
    end
end

exports.ox_target:addGlobalVehicle({
    { name = 'ds_uebung_raus', icon = 'fa-solid fa-person-walking-arrow-loop-left', label = 'Übungsperson aussteigen lassen', distance = 3.0,
      canInteract = function(e) return isCop() and uebungImFahrzeug(e) ~= nil end,
      onSelect = function(d) local p = uebungImFahrzeug(d.entity) if p then lib.callback.await('ds_uebung:server:sitz', false, net(p), nil) end end },
})

---------------------------------------------------------------------------
-- Admin: Testperson hier, Testnotruf (Ort auf einer Straße in der Nähe), Menü
---------------------------------------------------------------------------

local function hierPerson(key)
    local v = Config.Personen[key]
    local h = GetEntityHeading(cache.ped)
    local pos = GetOffsetFromEntityInWorldCoords(cache.ped, 0.0, v and v.fahrzeug and 7.0 or 2.0, 0.0)
    TriggerServerEvent('ds_uebung:server:hierPerson', key, { x = pos.x, y = pos.y, z = pos.z, h = v and v.fahrzeug and h or (h + 180.0) % 360 })
end

RegisterNetEvent('ds_uebung:client:hierPerson', function(key) if not GetInvokingResource() then hierPerson(key) end end)

local function strassenText(pos)
    if GetResourceState('ds_karte') == 'started' then
        local ok, a = pcall(function() return exports.ds_karte:Adresse(pos) end)
        if ok and a and a.text then return a.text end
    end
    local s = GetStreetNameAtCoord(pos.x, pos.y, pos.z)
    return GetStreetNameFromHashKey(s)
end

local function notrufOrt(key)
    local hier = GetEntityCoords(cache.ped)
    local min, max = Config.Notruf.abstand[1], Config.Notruf.abstand[2]
    for _ = 1, 25 do
        local w, d = math.random() * 2 * math.pi, min + math.random() * (max - min)
        local ziel = hier + vector3(math.cos(w) * d, math.sin(w) * d, 0.0)
        local ok, pos, h = GetClosestVehicleNodeWithHeading(ziel.x, ziel.y, ziel.z, 1, 3.0, 0)
        if ok then
            local abstand = #(pos - hier)
            if abstand >= min * 0.8 and abstand <= max * 1.2 then
                TriggerServerEvent('ds_uebung:server:notruf', key, { x = pos.x, y = pos.y, z = pos.z, h = h, strasse = strassenText(pos) })
                return
            end
        end
    end
    notify('Keine passende Straße in der Nähe gefunden. Bitte woanders erneut versuchen.', 'error')
end

RegisterNetEvent('ds_uebung:client:notrufOrt', function(key) if not GetInvokingResource() then notrufOrt(key) end end)

RegisterNetEvent('ds_uebung:client:menue', function(d)
    if GetInvokingResource() then return end
    local personen, notrufe, aktiv = {}, {}, {}
    for _, p in ipairs(d.personen) do
        personen[#personen + 1] = { title = p.label, icon = 'user', onSelect = function() hierPerson(p.key) end }
    end
    for _, n in ipairs(d.notrufe) do
        local wer = (n.polizei and 'Polizei' or '') .. (n.polizei and n.rettung and ' + ' or '') .. (n.rettung and 'Rettung' or '')
        notrufe[#notrufe + 1] = { title = n.label, description = wer, icon = n.rettung and 'truck-medical' or 'shield-halved',
            onSelect = function() notrufOrt(n.key) end }
    end
    for _, a in ipairs(d.aktiv) do
        aktiv[#aktiv + 1] = { title = ('#%d %s'):format(a.id, a.typ), description = ('%s · vor %d Min. · %s'):format(a.strasse, a.alter, a.gespawnt and 'vor Ort' or 'wartet'),
            icon = 'location-dot', menu = 'ds_uebung_a' .. a.id }
        lib.registerContext({ id = 'ds_uebung_a' .. a.id, title = ('#%d %s'):format(a.id, a.typ), menu = 'ds_uebung_aktiv', options = {
            { title = 'Wegpunkt setzen', icon = 'route', onSelect = function() SetNewWaypoint(a.coords.x, a.coords.y) end },
            { title = 'Entfernen', icon = 'trash', onSelect = function() TriggerServerEvent('ds_uebung:server:entfernen', a.id) end },
        } })
    end
    lib.registerContext({ id = 'ds_uebung_personen', title = 'Testperson vor dir', menu = 'ds_uebung', options = personen })
    lib.registerContext({ id = 'ds_uebung_notrufe', title = 'Testnotruf in der Nähe', menu = 'ds_uebung', options = notrufe })
    lib.registerContext({ id = 'ds_uebung_aktiv', title = 'Aktive Übungen', menu = 'ds_uebung', options = #aktiv > 0 and aktiv or { { title = 'Keine aktiven Übungen', disabled = true } } })
    lib.registerContext({ id = 'ds_uebung', title = 'Übungen Polizei & Rettung', options = {
        { title = 'Testperson vor dir', description = 'Ausweis, Alkoholtest, Durchsuchen, Fesseln, MDT-Akte', icon = 'user-secret', menu = 'ds_uebung_personen' },
        { title = 'Testnotruf in der Nähe', description = ('Einsatzort %d–%d m entfernt, Alarm an Polizei/Rettung'):format(Config.Notruf.abstand[1], Config.Notruf.abstand[2]), icon = 'phone-volume', menu = 'ds_uebung_notrufe' },
        { title = ('Aktive Übungen (%d)'):format(#d.aktiv), icon = 'list', menu = 'ds_uebung_aktiv' },
        { title = 'Alle Übungen entfernen', icon = 'broom', onSelect = function() TriggerServerEvent('ds_uebung:server:entfernen', 'alle') end },
        { title = 'Testdaten im MDT löschen', description = 'Strafregister, Notizen, Fahndungen, Kontrollen mit „UEB“', icon = 'eraser',
          onSelect = function()
              if lib.alertDialog({ header = 'Testdaten löschen', content = 'Alle MDT-Einträge zu Übungspersonen und -kennzeichen (UEB…) löschen?', centered = true, cancel = true }) == 'confirm' then
                  TriggerServerEvent('ds_uebung:server:mdtLoeschen')
              end
          end },
    } })
    lib.showContext('ds_uebung')
end)
