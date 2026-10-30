-- Werkstatt-Tablet: Logik für die App „Werkstatt“ im Tablet (ds_tablet, F6; nur Mitarbeiter): Diagnosegerät, Reparatur, HU,
-- Probefahrt, Aufträge, Teile, Lager, Rechnung. Die Oberfläche liegt in ds_tablet/html/apps/werkstatt.js.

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
-- Tablet: läuft in ds_tablet (Prop, Fokus); hier nur öffnen/schließen
---------------------------------------------------------------------------

local function schliessen()
    if GetResourceState('ds_tablet') == 'started' then exports.ds_tablet:Schliessen() end
end

local function pruefeVerbindung()
    if diag and (not DoesEntityExist(diag.veh) or #(GetEntityCoords(cache.ped) - GetEntityCoords(diag.veh)) > 12.0) then
        diag = nil
    end
end

---@param tab? string uebersicht | diagnose | auftraege | teile | lager | rechnung
function OpenWerkstattTablet(tab)
    if not istMitarbeiter() or GetResourceState('ds_tablet') ~= 'started' then return end
    if ArbeitAktiv() then return wNotify('Erst die laufende Arbeit beenden.', 'error') end
    pruefeVerbindung()
    exports.ds_tablet:Oeffnen('job_werkstatt', { tab = tab or 'uebersicht' })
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
-- Schnittstelle für die App „Werkstatt“ im Tablet (ds_tablet, html/apps/werkstatt.js)
---------------------------------------------------------------------------

local API = {}

API.dienst = function()
    local ok, msg = lib.callback.await('ds_mechaniker:server:dienstTablet', false)
    Wait(300) -- Dienststatus kommt per Event
    return { ok = ok == true, msg = msg }
end

API.basis = function() return lib.callback.await('ds_mechaniker:server:tablet', false) or {} end

API.diagnose = function()
    pruefeVerbindung()
    if not diag then return { keins = true } end
    local daten = lib.callback.await('ds_mechaniker:server:diagnose', false, diag.netId, diag.raeder, KaputteScheiben(diag.veh))
    if not daten or daten.fehler then return { fehler = daten and daten.fehler or 'Diagnose nicht möglich.' } end
    local kraftstoff = GetResourceState('ds_tankstelle') == 'started' and exports.ds_tankstelle:KraftstoffInfo(diag.veh) or nil
    return { fahrzeug = { name = vehicleName(diag.veh), kennzeichen = GetVehicleNumberPlateText(diag.veh), elektro = diag.elektro, kraftstoff = kraftstoff }, daten = daten }
end

-- Anschließen braucht die Hände: Tablet weg, Fortschritt, danach Tablet wieder auf der Diagnose
API.verbinden = function()
    schliessen()
    local veh = lib.getClosestVehicle(GetEntityCoords(cache.ped), 6.0, false)
    local ok, err = anschliessen(veh)
    if not ok then wNotify(err or 'Nicht möglich.', 'error') end
    SetTimeout(200, function() OpenWerkstattTablet('diagnose') end)
    return { ok = ok, fehler = err }
end

API.trennen = function() diag = nil return true end

API.reparieren = function(data)
    if type(data) ~= 'table' or type(data.key) ~= 'string' or ArbeitAktiv() then return false end
    schliessen()
    CreateThread(function() reparieren(data.key) end)
    return true
end

API.probefahrt = function()
    if not diag or not DoesEntityExist(diag.veh) then return false end
    local veh = diag.veh
    schliessen()
    CreateThread(function() probefahrt(veh) end)
    return true
end

API.hu = function()
    schliessen()
    CreateThread(hauptuntersuchung)
    return true
end

API.rechnungDaten = function() return lib.callback.await('ds_mechaniker:server:rechnungDaten', false) or { arbeiten = {}, leute = {} } end

API.rechnung = function(data)
    local ok, msg = lib.callback.await('ds_mechaniker:server:rechnung', false, data.target, data.amount, data.reason)
    return { ok = ok, message = msg }
end

API.auftraege = function() return { liste = lib.callback.await('ds_mechaniker:server:auftraege', false) or {} } end

API.annehmen = function(data)
    local ok, coords = lib.callback.await('ds_mechaniker:server:annehmen', false, data.id)
    if not ok then return { ok = false, message = coords or 'Nicht möglich.' } end
    if auftragBlip and DoesBlipExist(auftragBlip) then RemoveBlip(auftragBlip) end
    auftragBlip = AddBlipForCoord(coords.x, coords.y, coords.z)
    SetBlipSprite(auftragBlip, 446)
    SetBlipColour(auftragBlip, 5)
    SetBlipRoute(auftragBlip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(('Auftrag #%d'):format(data.id))
    EndTextCommandSetBlipName(auftragBlip)
    return { ok = true, message = ('Auftrag #%d angenommen – Route ist gesetzt.'):format(data.id) }
end

API.erledigt = function(data)
    lib.callback.await('ds_mechaniker:server:erledigt', false, data.id)
    if auftragBlip and DoesBlipExist(auftragBlip) then RemoveBlip(auftragBlip) end
    auftragBlip = nil
    return { ok = true, message = ('Auftrag #%d erledigt.'):format(data.id) }
end

API.auftragDaten = function()
    -- Kennzeichen vorschlagen: angeschlossenes Fahrzeug, sonst das nächste in der Nähe
    pruefeVerbindung()
    local veh = diag and diag.veh or lib.getClosestVehicle(GetEntityCoords(cache.ped), 6.0, false)
    local kennzeichen = veh and DoesEntityExist(veh) and GetVehicleNumberPlateText(veh):gsub('^%s+', ''):gsub('%s+$', '') or nil
    local d = lib.callback.await('ds_mechaniker:server:auftragDaten', false, kennzeichen) or {}
    d.kennzeichen = kennzeichen
    return d
end

API.auftragAnlegen = function(data)
    local ok, msg = lib.callback.await('ds_mechaniker:server:auftragAnlegen', false, data)
    return { ok = ok, message = msg }
end

API.werkstattAuftraege = function() return { liste = lib.callback.await('ds_mechaniker:server:werkstattAuftraege', false) or {} } end

API.auftragStatus = function(data)
    local ok, msg = lib.callback.await('ds_mechaniker:server:auftragStatus', false, data.id, data.aktion)
    return { ok = ok, message = msg }
end

API.spielerSuche = function(data) return { liste = lib.callback.await('ds_mechaniker:server:spielerSuche', false, data.text) or {} } end

API.katalog = function() return lib.callback.await('ds_mechaniker:server:katalog', false) or {} end

API.bestellen = function(data)
    local ok, msg = lib.callback.await('ds_mechaniker:server:bestellen', false, data.posten, data.art, data.ziel)
    return { ok = ok, message = msg }
end

API.lager = function() return { liste = lib.callback.await('ds_mechaniker:server:lager', false) or {} } end

exports('TabletApi', function(name, data)
    if not istMitarbeiter() or not API[name] then return nil end
    return API[name](type(data) == 'table' and data or {})
end)

---------------------------------------------------------------------------
-- Taste, Aufträge-Hinweis, Aufräumen
---------------------------------------------------------------------------

-- Geöffnet wird das Werkstatt-Tablet über die App „Werkstatt“ im Tablet (ds_tablet)
exports('Oeffnen', function(tab)
    if istMitarbeiter() and not IsPauseMenuActive() then CreateThread(function() OpenWerkstattTablet(tab) end) end
end)

RegisterNetEvent('ds_mechaniker:client:neuerAuftrag', function(a)
    PlaySoundFrontend(-1, 'Text_Arrive_Tone', 'Phone_SoundSet_Default', true)
    wNotify(('Neuer Auftrag #%d: %s – %s (%s). Tablet [%s] → Werkstatt → Aufträge'):format(a.id,
        a.art == 'abschleppen' and 'Abschleppen' or 'Pannenhilfe', a.name, a.strasse ~= '' and a.strasse or 'Unbekannt', Config.Tablet.taste), 'warning')
end)


