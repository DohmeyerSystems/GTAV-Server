-- Werkstatt-Tablet (F4, nur Mitarbeiter): Übersicht, Diagnose, Aufträge, Teile bestellen, Lager, Rechnung

local offen, prop = false, nil
local diag = nil -- angeschlossenes Fahrzeug { veh, netId, raeder, elektro }
local auftragBlip

local function wNotify(msg, kind) Notify(msg, kind, 'Werkstatt') end

local function istMitarbeiter()
    local d = exports.qbx_core:GetPlayerData()
    return d and d.job and d.job.name == Config.Job
end

local function vehicleName(veh)
    local model = GetEntityModel(veh)
    local make = GetLabelText(GetMakeNameFromVehicleModel(model))
    local name = GetLabelText(GetDisplayNameFromVehicleModel(model))
    if make == 'NULL' then make = '' end
    if name == 'NULL' then name = GetDisplayNameFromVehicleModel(model) end
    return (make ~= '' and (make .. ' ') or '') .. name
end

---------------------------------------------------------------------------
-- Tablet in der Hand
---------------------------------------------------------------------------

local TABLET_ANIM = { dict = 'amb@world_human_tourist_map@male@base', clip = 'base' }

local function propAn()
    local model = Config.Arbeit.props.tablet
    if not prop and IsModelValid(joaat(model)) then
        local hash = lib.requestModel(model)
        prop = CreateObject(hash, GetEntityCoords(cache.ped), true, true, false)
        SetModelAsNoLongerNeeded(hash)
        AttachEntityToEntity(prop, cache.ped, GetPedBoneIndex(cache.ped, 28422), 0.0, -0.03, 0.0, 20.0, -90.0, 0.0, true, true, false, true, 1, true)
    end
    if not cache.vehicle and pcall(lib.requestAnimDict, TABLET_ANIM.dict) then
        TaskPlayAnim(cache.ped, TABLET_ANIM.dict, TABLET_ANIM.clip, 3.0, 3.0, -1, 49, 0, false, false, false)
    end
end

local function propAus()
    if prop and DoesEntityExist(prop) then DeleteEntity(prop) end
    prop = nil
    StopAnimTask(cache.ped, TABLET_ANIM.dict, TABLET_ANIM.clip, 1.0)
end

local function schliessen()
    if not offen then return end
    offen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    propAus()
end

local function pruefeVerbindung()
    if diag and (not DoesEntityExist(diag.veh) or #(GetEntityCoords(cache.ped) - GetEntityCoords(diag.veh)) > 12.0) then
        diag = nil
    end
end

---@param tab? string uebersicht | diagnose | auftraege | teile | lager | rechnung
function OpenWerkstattTablet(tab)
    if offen or not istMitarbeiter() then return end
    if ArbeitAktiv() then return wNotify('Erst die laufende Arbeit beenden.', 'error') end
    local basis = lib.callback.await('ds_mechaniker:server:tablet', false)
    if not basis then return end
    pruefeVerbindung()
    offen = true
    propAn()
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', tab = tab or 'uebersicht', basis = basis })
end

---------------------------------------------------------------------------
-- Diagnosegerät anschließen
---------------------------------------------------------------------------

---@return boolean ok, string? fehler
local function anschliessen(veh)
    if not IsMechanicOnDuty() then return false, 'Nur im Dienst.' end
    if not veh or not DoesEntityExist(veh) or not NetworkGetEntityIsNetworked(veh) then return false, 'Kein Fahrzeug in der Nähe (max. 6 m).' end
    if exports.ox_inventory:Search('count', Config.Diagnosegeraet) < 1 then return false, 'Du hast kein Diagnosegerät dabei (Spind → Werkzeugausgabe).' end
    local tuer = GetEntityBoneIndexByName(veh, 'door_dside_f')
    local p = tuer ~= -1 and GetWorldPositionOfEntityBone(veh, tuer) or GetEntityCoords(veh)
    TaskTurnPedToFaceCoord(cache.ped, p.x, p.y, p.z, 700)
    Wait(700)
    if not lib.progressBar({ duration = 4000, label = 'Diagnosegerät an der OBD-Buchse anschließen …', canCancel = true,
        disable = { move = true, car = true, combat = true }, anim = { dict = 'amb@world_human_clipboard@male@idle_a', clip = 'idle_c', flag = 49 } }) then
        return false, 'Abgebrochen.'
    end
    diag = { veh = veh, netId = VehToNet(veh), raeder = GetVehicleNumberOfWheels(veh), elektro = GetIsVehicleElectric(GetEntityModel(veh)) }
    return true
end

---Über ox_target am Fahrzeug: anschließen und Tablet auf der Diagnose öffnen
function WerkstattDiagnose(veh)
    if offen then return end
    local ok, err = anschliessen(veh)
    if not ok then return wNotify(err, 'error') end
    OpenWerkstattTablet('diagnose')
end

---------------------------------------------------------------------------
-- Reparatur (Arbeitsschritte) und HU
---------------------------------------------------------------------------

local function reparieren(key)
    local d = diag
    if not d or not DoesEntityExist(d.veh) then diag = nil return wNotify('Kein Fahrzeug angeschlossen.', 'error') end
    local scheiben = KaputteScheiben(d.veh)
    local info = lib.callback.await('ds_mechaniker:server:arbeitStart', false, d.netId, key, d.raeder, scheiben)
    if not info or info.fehler then
        wNotify(info and info.fehler or 'Nicht möglich.', 'error')
        return OpenWerkstattTablet('diagnose')
    end
    local fertig, fehler = StarteArbeit(d.veh, key, info)
    if not fertig then
        lib.callback.await('ds_mechaniker:server:arbeitAbbruch', false)
        return wNotify('Arbeit abgebrochen – die Teile sind noch in deinem Inventar.', 'inform')
    end
    local ok, msg = lib.callback.await('ds_mechaniker:server:reparieren', false, d.netId, key, d.raeder, fehler)
    wNotify(msg, ok and 'success' or 'error')
    Wait(800) -- Owner-Client setzt Motor-/Karosseriewerte
    OpenWerkstattTablet('diagnose')
end

local function hauptuntersuchung()
    local d = diag
    if not d or not DoesEntityExist(d.veh) then return end
    if lib.progressBar({ duration = Config.HU.dauer, label = 'Hauptuntersuchung: Bremsen, Licht, Fahrwerk, Abgase …', canCancel = true,
        disable = { move = true, car = true, combat = true }, anim = { dict = 'amb@world_human_clipboard@male@idle_a', clip = 'idle_c', flag = 49 } }) then
        local ok, msg = lib.callback.await('ds_mechaniker:server:hu', false, d.netId)
        lib.notify({ title = 'Hauptuntersuchung', description = msg, type = ok and 'success' or 'error', duration = 12000 })
    end
    OpenWerkstattTablet('diagnose')
end

---------------------------------------------------------------------------
-- Probefahrt: Strecke, Höchstgeschwindigkeit und echten Bremsweg messen
---------------------------------------------------------------------------

local probefahrtLaeuft = false

local function probefahrt(veh)
    if probefahrtLaeuft then return end
    probefahrtLaeuft = true
    local cfg = Config.Probefahrt
    wNotify(('Probefahrt: einsteigen, mind. %s km fahren und einmal aus über %d km/h voll bremsen.'):format(tostring(cfg.km):gsub('%.', ','), cfg.bremstestAb), 'inform')
    local ende = GetGameTimer() + cfg.limit * 1000
    -- warten, bis man am Steuer sitzt
    while GetGameTimer() < ende and not (cache.vehicle == veh and cache.seat == -1) do
        if not DoesEntityExist(veh) then break end
        Wait(500)
    end
    if cache.vehicle ~= veh then
        probefahrtLaeuft = false
        return wNotify('Probefahrt abgebrochen.', 'error')
    end
    local strecke, vmax, bremsweg = 0.0, 0.0, nil
    local last = GetEntityCoords(veh)
    local bremsStart, bremsV0, ausgestiegen
    local shown
    while GetGameTimer() < ende and DoesEntityExist(veh) do
        Wait(100)
        local pos = GetEntityCoords(veh)
        if cache.vehicle == veh then
            ausgestiegen = nil
            local v = GetEntitySpeed(veh)
            strecke = strecke + #(pos - last)
            vmax = math.max(vmax, v * 3.6)
            -- Bremstest: aus mind. X km/h mit voller Bremse bis zum Stillstand
            local bremst = IsControlPressed(0, 72) and GetEntitySpeedVector(veh, true).y > 0
            if not bremsStart and bremst and v * 3.6 >= cfg.bremstestAb then
                bremsStart, bremsV0 = pos, v * 3.6
            elseif bremsStart and not bremst then
                bremsStart = nil
            elseif bremsStart and v < 0.5 then
                -- auf 50 km/h umrechnen (Bremsweg wächst mit dem Quadrat der Geschwindigkeit)
                bremsweg = #(pos - bremsStart) * (50 / bremsV0) ^ 2
                bremsStart = nil
                wNotify(('Bremstest: %s m aus 50 km/h (umgerechnet)'):format(('%.1f'):format(bremsweg):gsub('%.', ',')), 'inform')
            end
        else
            ausgestiegen = ausgestiegen or GetGameTimer()
            if GetGameTimer() - ausgestiegen > 30000 then break end
        end
        last = pos
        local text = ('Probefahrt: %s / %s km · Bremstest: %s'):format(('%.1f'):format(strecke / 1000):gsub('%.', ','), tostring(cfg.km):gsub('%.', ','),
            bremsweg and 'erledigt' or ('aus über %d km/h voll bremsen'):format(cfg.bremstestAb))
        if text ~= shown then lib.showTextUI(text, { icon = 'gauge-high', position = 'top-center' }) shown = text end
        if strecke / 1000 >= cfg.km and bremsweg then break end
    end
    lib.hideTextUI()
    probefahrtLaeuft = false
    if strecke / 1000 < cfg.km or not bremsweg then return wNotify('Probefahrt nicht vollständig – kein Protokoll.', 'error') end
    local ok, msg = lib.callback.await('ds_mechaniker:server:probefahrt', false, VehToNet(veh), { km = strecke / 1000, vmax = vmax, bremsweg = bremsweg })
    wNotify(msg or 'Fehler.', ok and 'success' or 'error')
end

---------------------------------------------------------------------------
-- NUI
---------------------------------------------------------------------------

RegisterNUICallback('close', function(_, cb)
    schliessen()
    cb(true)
end)

RegisterNUICallback('dienst', function(_, cb)
    local ok, msg = lib.callback.await('ds_mechaniker:server:dienstTablet', false)
    Wait(300) -- Dienststatus kommt per Event
    cb({ ok = ok == true, msg = msg })
end)

RegisterNUICallback('basis', function(_, cb)
    cb(lib.callback.await('ds_mechaniker:server:tablet', false) or {})
end)

RegisterNUICallback('diagnose', function(_, cb)
    pruefeVerbindung()
    if not diag then return cb({ keins = true }) end
    local daten = lib.callback.await('ds_mechaniker:server:diagnose', false, diag.netId, diag.raeder, KaputteScheiben(diag.veh))
    if not daten or daten.fehler then return cb({ fehler = daten and daten.fehler or 'Diagnose nicht möglich.' }) end
    local kraftstoff = GetResourceState('ds_tankstelle') == 'started' and exports.ds_tankstelle:KraftstoffInfo(diag.veh) or nil
    cb({ fahrzeug = { name = vehicleName(diag.veh), kennzeichen = GetVehicleNumberPlateText(diag.veh), elektro = diag.elektro, kraftstoff = kraftstoff }, daten = daten })
end)

RegisterNUICallback('verbinden', function(_, cb)
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'hide' })
    local veh = lib.getClosestVehicle(GetEntityCoords(cache.ped), 6.0, false)
    local ok, err = anschliessen(veh)
    propAn()
    if offen then
        SetNuiFocus(true, true)
        SendNUIMessage({ action = 'show' })
    end
    cb({ ok = ok, fehler = err })
end)

RegisterNUICallback('trennen', function(_, cb)
    diag = nil
    cb(true)
end)

RegisterNUICallback('reparieren', function(data, cb)
    cb(true)
    if type(data) ~= 'table' or type(data.key) ~= 'string' then return end
    schliessen()
    CreateThread(function() reparieren(data.key) end)
end)

RegisterNUICallback('probefahrt', function(_, cb)
    cb(true)
    if not diag or not DoesEntityExist(diag.veh) then return end
    local veh = diag.veh
    schliessen()
    CreateThread(function() probefahrt(veh) end)
end)

RegisterNUICallback('hu', function(_, cb)
    cb(true)
    schliessen()
    CreateThread(hauptuntersuchung)
end)

RegisterNUICallback('rechnungDaten', function(_, cb)
    cb(lib.callback.await('ds_mechaniker:server:rechnungDaten', false) or { arbeiten = {}, leute = {} })
end)

RegisterNUICallback('rechnung', function(data, cb)
    local ok, msg = lib.callback.await('ds_mechaniker:server:rechnung', false, data.target, data.amount, data.reason)
    cb({ ok = ok, message = msg })
end)

RegisterNUICallback('auftraege', function(_, cb)
    cb({ liste = lib.callback.await('ds_mechaniker:server:auftraege', false) or {} })
end)

RegisterNUICallback('annehmen', function(data, cb)
    local ok, coords = lib.callback.await('ds_mechaniker:server:annehmen', false, data.id)
    if not ok then return cb({ ok = false, message = coords or 'Nicht möglich.' }) end
    if auftragBlip and DoesBlipExist(auftragBlip) then RemoveBlip(auftragBlip) end
    auftragBlip = AddBlipForCoord(coords.x, coords.y, coords.z)
    SetBlipSprite(auftragBlip, 446)
    SetBlipColour(auftragBlip, 5)
    SetBlipRoute(auftragBlip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(('Auftrag #%d'):format(data.id))
    EndTextCommandSetBlipName(auftragBlip)
    cb({ ok = true, message = ('Auftrag #%d angenommen – Route ist gesetzt.'):format(data.id) })
end)

RegisterNUICallback('erledigt', function(data, cb)
    lib.callback.await('ds_mechaniker:server:erledigt', false, data.id)
    if auftragBlip and DoesBlipExist(auftragBlip) then RemoveBlip(auftragBlip) end
    auftragBlip = nil
    cb({ ok = true, message = ('Auftrag #%d erledigt.'):format(data.id) })
end)

RegisterNUICallback('auftragDaten', function(_, cb)
    -- Kennzeichen vorschlagen: angeschlossenes Fahrzeug, sonst das nächste in der Nähe
    pruefeVerbindung()
    local veh = diag and diag.veh or lib.getClosestVehicle(GetEntityCoords(cache.ped), 6.0, false)
    local kennzeichen = veh and DoesEntityExist(veh) and GetVehicleNumberPlateText(veh):gsub('^%s+', ''):gsub('%s+$', '') or nil
    local d = lib.callback.await('ds_mechaniker:server:auftragDaten', false, kennzeichen) or {}
    d.kennzeichen = kennzeichen
    cb(d)
end)

RegisterNUICallback('auftragAnlegen', function(data, cb)
    local ok, msg = lib.callback.await('ds_mechaniker:server:auftragAnlegen', false, data)
    cb({ ok = ok, message = msg })
end)

RegisterNUICallback('werkstattAuftraege', function(_, cb)
    cb({ liste = lib.callback.await('ds_mechaniker:server:werkstattAuftraege', false) or {} })
end)

RegisterNUICallback('auftragStatus', function(data, cb)
    local ok, msg = lib.callback.await('ds_mechaniker:server:auftragStatus', false, data.id, data.aktion)
    cb({ ok = ok, message = msg })
end)

RegisterNUICallback('spielerSuche', function(data, cb)
    cb({ liste = lib.callback.await('ds_mechaniker:server:spielerSuche', false, data.text) or {} })
end)

RegisterNUICallback('katalog', function(_, cb)
    cb(lib.callback.await('ds_mechaniker:server:katalog', false) or {})
end)

RegisterNUICallback('bestellen', function(data, cb)
    local ok, msg = lib.callback.await('ds_mechaniker:server:bestellen', false, data.posten, data.art, data.ziel)
    cb({ ok = ok, message = msg })
end)

RegisterNUICallback('lager', function(_, cb)
    cb({ liste = lib.callback.await('ds_mechaniker:server:lager', false) or {} })
end)

---------------------------------------------------------------------------
-- Taste, Aufträge-Hinweis, Aufräumen
---------------------------------------------------------------------------

lib.addKeybind({
    name = 'ds_werkstatt_tablet', description = 'Werkstatt-Tablet (Mechaniker)', defaultKey = Config.Tablet.taste,
    onPressed = function()
        if offen then return schliessen() end
        if istMitarbeiter() and not IsPauseMenuActive() then CreateThread(function() OpenWerkstattTablet() end) end
    end,
})

RegisterNetEvent('ds_mechaniker:client:neuerAuftrag', function(a)
    PlaySoundFrontend(-1, 'Text_Arrive_Tone', 'Phone_SoundSet_Default', true)
    wNotify(('Neuer Auftrag #%d: %s – %s (%s). Tablet [%s] → Aufträge'):format(a.id,
        a.art == 'abschleppen' and 'Abschleppen' or 'Pannenhilfe', a.name, a.strasse ~= '' and a.strasse or 'Unbekannt', Config.Tablet.taste), 'warning')
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if offen then SetNuiFocus(false, false) end
    if prop and DoesEntityExist(prop) then DeleteEntity(prop) end
end)
