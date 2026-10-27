-- Streife (Client): Kennzeichen-Scanner vorn/hinten, Verkehrskontrolle per Knopf, Kennzeichen direkt im MDT abfragen.
-- Bedienung: Tasten (Config.Tasten) oder Radialmenü (Taste Y) → „Streife“. Alle Prüfungen und Daten liegen auf dem Server.

local an = false            -- Scanner eingeschaltet
local vorn, hinten          -- { plate, modell, netId, res }
local gemerkt = {}          -- plate -> { zeit, res }
local treffer = {}          -- letzte Treffer (neueste zuerst)
local kontrolle             -- { plate, modell, start }

local function notify(msg, kind, dauer) lib.notify({ title = 'Streife', description = msg, type = kind or 'inform', duration = dauer }) end

local function imDienst()
    local job = exports.qbx_core:GetPlayerData()?.job
    return job ~= nil and job.type == 'leo' and job.onduty == true
end

local function imStreifenwagen()
    local veh = cache.vehicle
    return veh and Config.Fahrzeugklassen[GetVehicleClass(veh)] and (cache.seat == -1 or cache.seat == 0) and imDienst() or false
end

---Warum geht eine Streifen-Funktion gerade nicht? nil = alles in Ordnung (für Fehlermeldungen und /streifecheck)
function StreifeGrund(nurFahrer, ohneDienst)
    local veh = cache.vehicle
    if not veh then return 'Du sitzt in keinem Fahrzeug.' end
    local klasse = GetVehicleClass(veh)
    if not Config.Fahrzeugklassen[klasse] then return ('Kein Einsatzfahrzeug (Fahrzeugklasse %d statt 18).'):format(klasse) end
    if nurFahrer and cache.seat ~= -1 then return 'Das geht nur vom Fahrersitz.' end
    if cache.seat ~= -1 and cache.seat ~= 0 then return 'Das geht nur vom Fahrer- oder Beifahrersitz.' end
    if ohneDienst then return nil end
    local job = exports.qbx_core:GetPlayerData()?.job
    if not job or job.type ~= 'leo' then return 'Nur für Polizei im Dienst.' end
    if not job.onduty then return 'Du bist nicht im Dienst – an der Wache „Dienst an/aus“.' end
end

local function kennzeichen(veh)
    return ((GetVehicleNumberPlateText(veh) or ''):gsub('^%s+', ''):gsub('%s+$', '')):upper()
end

local function modellName(veh)
    local name = GetDisplayNameFromVehicleModel(GetEntityModel(veh))
    local label = GetLabelText(name)
    local marke = GetLabelText(GetMakeNameFromVehicleModel(GetEntityModel(veh)))
    label = label ~= 'NULL' and label or name
    return marke ~= 'NULL' and marke ~= '' and ('%s %s'):format(marke, label) or label
end

local function adresse()
    if GetResourceState('ds_karte') == 'started' then return exports.ds_karte:Adresse().kurz end
    local c = GetEntityCoords(cache.ped)
    return GetStreetNameFromHashKey((GetStreetNameAtCoord(c.x, c.y, c.z)))
end

---Nächstes Fahrzeug vorn und hinten im Kegel der Kameras (mit Sichtlinie)
local function suchen(eigen, reichweite)
    local pos, fwd = GetEntityCoords(eigen), GetEntityForwardVector(eigen)
    local k = Config.Scanner.kegel
    local bv, dv, bh, dh
    for _, v in ipairs(GetGamePool('CVehicle')) do
        if v ~= eigen then
            local d = GetEntityCoords(v) - pos
            local dist = #d
            if dist > 2.0 and dist <= reichweite then
                local dot = (d.x * fwd.x + d.y * fwd.y + d.z * fwd.z) / dist
                if dot >= k and (not dv or dist < dv) then bv, dv = v, dist
                elseif dot <= -k and (not dh or dist < dh) then bh, dh = v, dist end
            end
        end
    end
    if bv and not HasEntityClearLosToEntity(eigen, bv, 17) then bv = nil end
    if bh and not HasEntityClearLosToEntity(eigen, bh, 17) then bh = nil end
    return bv, bh
end

---------------------------------------------------------------------------
-- Anzeige
---------------------------------------------------------------------------

local angezeigt = false
local function senden()
    local aktivAn = an and imStreifenwagen()
    -- nichts zu zeigen und schon ausgeblendet → keine Nachricht
    if not aktivAn and not kontrolle and not angezeigt then return end
    angezeigt = aktivAn or kontrolle ~= nil
    SendNUIMessage({
        aktion = 'stand', an = aktivAn, vorn = vorn, hinten = hinten, treffer = treffer,
        kontrolle = kontrolle and { plate = kontrolle.plate, modell = kontrolle.modell, seit = math.floor((GetGameTimer() - kontrolle.start) / 1000) } or nil,
        tasten = { scanner = Config.Tasten.scanner, abfrage = Config.Tasten.abfrage, kontrolle = Config.Tasten.kontrolle },
    })
end

local function neuerTreffer(e, seite)
    local texte = {}
    for _, t in ipairs(e.res.treffer) do texte[#texte + 1] = t.text end
    table.insert(treffer, 1, { plate = e.plate, modell = e.modell, seite = seite, texte = texte, stufe = e.res.treffer[1].stufe, zeit = GetCloudTimeAsInt() })
    while #treffer > 5 do table.remove(treffer) end
    SendNUIMessage({ aktion = 'alarm', stufe = e.res.treffer[1].stufe, ton = Config.Scanner.ton })
    notify(('Treffer %s: %s – %s'):format(seite, e.plate, table.concat(texte, ', ')), e.res.treffer[1].stufe == 'rot' and 'error' or 'warning', 8000)
end

---------------------------------------------------------------------------
-- Scanner
---------------------------------------------------------------------------

CreateThread(function()
    while true do
        if an and imStreifenwagen() then
            local v, h = suchen(cache.vehicle, Config.Scanner.reichweite)
            local offen = {}
            local function lesen(veh, seite)
                if not veh then return nil end
                local plate = kennzeichen(veh)
                if plate == '' then return nil end
                local e = { plate = plate, modell = modellName(veh), netId = NetworkGetEntityIsNetworked(veh) and VehToNet(veh) or nil }
                local m = gemerkt[plate]
                if m and GetGameTimer() - m.zeit < Config.Scanner.merken * 1000 then e.res = m.res
                else offen[#offen + 1] = { e = e, seite = seite } end
                return e
            end
            local nv, nh = lesen(v, 'vorn'), lesen(h, 'hinten')
            if #offen > 0 then
                local anfrage = {}
                for i, o in ipairs(offen) do anfrage[i] = { plate = o.e.plate, netId = o.e.netId } end
                local res = lib.callback.await('ds_streife:server:scan', false, anfrage)
                for i, o in ipairs(offen) do
                    local r = res and res[i]
                    if r then
                        o.e.res = r
                        gemerkt[o.e.plate] = { zeit = GetGameTimer(), res = r }
                        if #r.treffer > 0 then neuerTreffer(o.e, o.seite) end
                    end
                end
            end
            vorn, hinten = nv, nh
            senden()
            Wait(Config.Scanner.intervall)
        else
            if vorn or hinten then vorn, hinten = nil, nil end
            senden()
            Wait(kontrolle and 1000 or 750)
        end
    end
end)

-- alte Einträge aufräumen
CreateThread(function()
    while true do
        Wait(60000)
        local jetzt = GetGameTimer()
        for p, m in pairs(gemerkt) do if jetzt - m.zeit > Config.Scanner.merken * 1000 then gemerkt[p] = nil end end
    end
end)

local function scannerUmschalten()
    if not imStreifenwagen() then return notify('Kennzeichen-Scanner: ' .. (StreifeGrund() or 'nicht verfügbar.'), 'error') end
    an = not an
    notify(an and 'Kennzeichen-Scanner an.' or 'Kennzeichen-Scanner aus.', an and 'success' or 'inform')
    senden()
end

---------------------------------------------------------------------------
-- Abfrage im MDT
---------------------------------------------------------------------------

local function abfragen()
    local plate = treffer[1] and treffer[1].plate or vorn and vorn.plate
    if not plate and imStreifenwagen() then
        local v = suchen(cache.vehicle, Config.Kontrolle.abstand)
        plate = v and kennzeichen(v)
    end
    if GetResourceState('ds_mdt') ~= 'started' then return notify('Der Polizei-Computer ist nicht erreichbar.', 'error') end
    exports.ds_mdt:Oeffnen({ plate = plate })
end

---------------------------------------------------------------------------
-- Verkehrskontrolle
---------------------------------------------------------------------------

local function kontrolleStarten()
    if not imStreifenwagen() then return notify('Verkehrskontrolle: ' .. (StreifeGrund() or 'nicht verfügbar.'), 'error') end
    local veh = suchen(cache.vehicle, Config.Kontrolle.abstand)
    if not veh then
        local v = lib.getClosestVehicle(GetEntityCoords(cache.ped), 12.0, false)
        veh = v ~= cache.vehicle and v or nil
    end
    if not veh then return notify('Kein Fahrzeug vor dir erkannt.', 'error') end
    local plate, modell = kennzeichen(veh), modellName(veh)
    local ok, r = lib.callback.await('ds_streife:server:kontrolle', false, {
        plate = plate, modell = modell, strasse = adresse(), netId = NetworkGetEntityIsNetworked(veh) and VehToNet(veh) or nil,
        messung = StreifeMessung and StreifeMessung(plate) or nil,
    })
    if not ok then return notify(r or 'Nicht möglich.', 'error') end
    kontrolle = { plate = plate, modell = modell, start = GetGameTimer() }
    local texte = {}
    for _, t in ipairs(r.treffer or {}) do texte[#texte + 1] = t.text end
    notify(('Verkehrskontrolle %s (%s) an die Leitstelle gemeldet. Status 4.\n%s'):format(plate, modell,
        #texte > 0 and ('Abfrage: ' .. table.concat(texte, ', ')) or (r.register and 'Abfrage: keine Auffälligkeiten.' or 'Abfrage: nicht im Register.')),
        #texte > 0 and 'warning' or 'success', 10000)
    senden()
end

local function kontrolleBeenden()
    local opts = {}
    for _, e in ipairs(Config.Kontrolle.ergebnisse) do opts[#opts + 1] = { value = e, label = e } end
    local i = lib.inputDialog(('Kontrolle %s beenden'):format(kontrolle.plate), {
        { type = 'select', label = 'Ergebnis', options = opts, default = opts[1].value, required = true },
        { type = 'input', label = 'Notiz (optional)', placeholder = 'z. B. Rücklicht defekt, Verwarnung ausgesprochen', max = 500 },
    })
    if not i then return end
    local ok = lib.callback.await('ds_streife:server:kontrolleEnde', false, i[1], i[2])
    if not ok then notify('Die Kontrolle war schon beendet.', 'inform') end
    kontrolle = nil
    if ok then notify(('Kontrolle beendet: %s. Status 1.'):format(i[1]), 'success') end
    senden()
end

local function kontrolleTaste()
    if kontrolle then kontrolleBeenden() else kontrolleStarten() end
end

-- nach Resource-Neustart laufende Kontrolle übernehmen
CreateThread(function()
    while not LocalPlayer.state.isLoggedIn do Wait(1000) end
    local k = lib.callback.await('ds_streife:server:laeuft', false)
    if k then kontrolle = { plate = k.plate, modell = '', start = GetGameTimer() - (k.jetzt - k.start) * 1000 } end
end)

---------------------------------------------------------------------------
-- Tasten und Radialmenü
---------------------------------------------------------------------------

-- Die Tasten wirken nur im Einsatzfahrzeug – außerhalb bleiben sie still (Numpad ist dort frei).
-- Im Einsatzfahrzeug nennt die Funktion selbst den Grund, falls etwas fehlt (Sitz, Dienst).
function StreifeImEinsatzfahrzeug()
    local veh = cache.vehicle
    return veh ~= nil and veh ~= false and Config.Fahrzeugklassen[GetVehicleClass(veh)] == true
end

local function dienstOderHinweis()
    if imDienst() then return true end
    notify(StreifeGrund() or 'Nur für Polizei im Dienst.', 'error')
    return false
end

lib.addKeybind({ name = 'ds_streife_scanner', description = 'Streife: Kennzeichen-Scanner an/aus', defaultKey = Config.Tasten.scanner,
    onPressed = function() if StreifeImEinsatzfahrzeug() then scannerUmschalten() end end })
lib.addKeybind({ name = 'ds_streife_abfrage', description = 'Streife: Kennzeichen im MDT abfragen', defaultKey = Config.Tasten.abfrage,
    onPressed = function() if StreifeImEinsatzfahrzeug() and dienstOderHinweis() then abfragen() end end })
-- eine laufende Kontrolle lässt sich auch zu Fuß beenden
lib.addKeybind({ name = 'ds_streife_kontrolle', description = 'Streife: Verkehrskontrolle starten/beenden', defaultKey = Config.Tasten.kontrolle,
    onPressed = function() if (StreifeImEinsatzfahrzeug() or kontrolle ~= nil) and dienstOderHinweis() then CreateThread(kontrolleTaste) end end })

local radialDa = false
local function radial()
    local soll = imStreifenwagen() or (kontrolle ~= nil and imDienst())
    if soll == radialDa then return end
    radialDa = soll
    if not soll then return lib.removeRadialItem('ds_streife') end
    lib.addRadialItem({ id = 'ds_streife', label = 'Streife', icon = 'shield-halved', menu = 'ds_streife_menu' })
end
lib.registerRadial({ id = 'ds_streife_menu', items = {
    { label = 'Scanner an/aus', icon = 'camera', onSelect = scannerUmschalten },
    { label = 'Kennzeichen abfragen', icon = 'magnifying-glass', onSelect = function() abfragen() end },
    { label = 'Verkehrskontrolle', icon = 'car-on', onSelect = function() CreateThread(kontrolleTaste) end },
    { label = 'Waffenhalterung', icon = 'gun', onSelect = function() CreateThread(StreifeHalterung) end },
    { label = 'Radar', icon = 'gauge-high', menu = 'ds_streife_radar' },
    { label = 'Licht', icon = 'lightbulb', menu = 'ds_streife_licht' },
} })
lib.registerRadial({ id = 'ds_streife_radar', items = {
    { label = 'Radar an/aus', icon = 'power-off', onSelect = function() StreifeRadar('an') end },
    { label = 'Festhalten/Lösen', icon = 'lock', onSelect = function() StreifeRadar('fest') end },
} })
lib.registerRadial({ id = 'ds_streife_licht', items = {
    { label = 'Flutlicht', icon = 'sun', onSelect = function() StreifeLicht('td') end },
    { label = 'Suchscheinwerfer', icon = 'lightbulb', onSelect = function() StreifeLicht('sp') end },
    { label = 'Seitenlicht', icon = 'arrows-left-right', onSelect = function() StreifeLicht('al') end },
} })
CreateThread(function()
    while true do radial() Wait(1000) end
end)

-- Aus dem Dienst / Resource-Stopp: Scanner aus
RegisterNetEvent('QBCore:Client:SetDuty', function(onDuty) if not onDuty then an = false senden() end end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if radialDa then lib.removeRadialItem('ds_streife') end
end)
