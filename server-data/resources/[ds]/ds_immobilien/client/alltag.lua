-- Alltag im Haus (Client): Raumtemperatur, Klima/Kamin, Dreck/Putzen mit Müllsäcken, Teleskop, Lieferwagen, Gäste.

local function notify(msg, kind) lib.notify({ title = 'Immobilien', description = msg, type = kind or 'inform', duration = 7000 }) end
local A = Config.Alltag
local T = A.temperatur

---------------------------------------------------------------------------
-- Temperatur
---------------------------------------------------------------------------

local function aussen()
    local t = 22
    for name, wert in pairs(T.wetter) do
        if IsPrevWeatherType(name) then t = wert break end
    end
    local h = GetClockHours()
    if h >= 22 or h < 6 then t = t - T.nacht elseif h < 9 or h >= 19 then t = t - T.nacht / 2 end
    return t
end

---Raumtemperatur im aktuellen Objekt → ist, aussen, klima
function ImmoRaumtemperatur()
    local o = Drin and Objekte[Drin.id]
    local a = aussen()
    local ist = T.innen + (a - T.innen) * (1 - T.daemmung)
    local k = o and o.klima
    if k and k.an then
        if ImmoInnenMoebelMit('klima') and not o.stromAus then ist = k.soll
        elseif ImmoInnenMoebelMit('kamin') then ist = math.max(ist, math.min(k.soll, 26)) end
    end
    return math.floor(ist + 0.5), math.floor(a + 0.5), k
end

local function klimaDialog()
    local o = Drin and Objekte[Drin.id]
    if not o then return end
    local k = o.klima or {}
    local kamin = not ImmoInnenMoebelMit('klima') and ImmoInnenMoebelMit('kamin')
    local input = lib.inputDialog(kamin and 'Kamin' or 'Klimaanlage', {
        { type = 'checkbox', label = kamin and 'Feuer an' or 'Eingeschaltet', checked = k.an == true },
        { type = 'slider', label = 'Wunschtemperatur (°C)', default = k.soll or 21, min = T.soll[1], max = T.soll[2], step = 1 },
    })
    if not input then return end
    local ok, msg = lib.callback.await('ds_immo:server:klima', false, input[1] == true, input[2])
    notify(msg or (ok and 'Erledigt.' or 'Nicht möglich.'), ok and 'success' or 'error')
end

local function putzen()
    local ok, dauer = lib.callback.await('ds_immo:server:putzenStart', false)
    if not ok then return notify(dauer or 'Nicht nötig.', 'inform') end
    local fertig = lib.progressCircle({ duration = dauer * 1000, label = 'Aufräumen und putzen …', position = 'bottom', canCancel = true,
        anim = { scenario = 'WORLD_HUMAN_MAID_CLEAN' }, disable = { move = true, car = true, combat = true } })
    ClearPedTasks(cache.ped)
    if not fertig then return end
    local res, msg = lib.callback.await('ds_immo:server:putzen', false)
    notify(msg or 'Nicht möglich.', res and 'success' or 'error')
end

---Zeilen im Innenmenü
function ImmoInnenExtras(options, o)
    if not o then return end
    local ist, a, k = ImmoRaumtemperatur()
    local geraet = ImmoInnenMoebelMit('klima') or ImmoInnenMoebelMit('kamin')
    options[#options + 1] = { title = ('Raumtemperatur %d °C'):format(ist), icon = 'temperature-half', disabled = not geraet,
        description = ('Draußen %d °C%s'):format(a, geraet and (k and k.an and (' · %s an (%d °C)'):format(ImmoInnenMoebelMit('klima') and 'Klima' or 'Kamin', k.soll) or ' · Klima/Kamin aus') or ' · keine Klimaanlage oder Kamin'),
        onSelect = klimaDialog }
    local d = o.dreck or 0
    options[#options + 1] = { title = ('Sauberkeit %d %%'):format(100 - d), icon = 'broom', disabled = d < 5,
        description = d < 5 and 'Alles sauber' or ('Putzen (%d s)%s'):format(A.dreck.putzen.dauerSek, ImmoInnenMoebelMit('roboter') and ' · Saugroboter hilft mit' or ''),
        onSelect = putzen }
end

---------------------------------------------------------------------------
-- Stress durch Temperatur und Dreck, Müllsäcke
---------------------------------------------------------------------------

local muell = {}
local function muellWeg() for _, e in ipairs(muell) do if DoesEntityExist(e) then DeleteEntity(e) end end muell = {} end

CreateThread(function()
    local minute = 0
    while true do
        Wait(5000)
        local o = Drin and Objekte[Drin.id]
        local soll = o and (o.dreck or 0) >= A.dreck.muellAb
        if soll and #muell == 0 and Drin.eingang then
            local hash = joaat('prop_rub_binbag_01')
            lib.requestModel(hash, 3000)
            local e = Drin.eingang
            for i = 1, 3 do
                local w = math.rad((e.w or 0) + i * 40)
                local obj = CreateObject(hash, e.x + math.cos(w) * 1.6, e.y + math.sin(w) * 1.6, e.z - 0.9, false, false, false)
                PlaceObjectOnGroundProperly(obj)
                FreezeEntityPosition(obj, true)
                muell[#muell + 1] = obj
            end
            SetModelAsNoLongerNeeded(hash)
        elseif not soll and #muell > 0 then
            muellWeg()
        end
        minute = minute + 5
        if o and minute >= 60 then
            minute = 0
            local ist = ImmoRaumtemperatur()
            local stress = 0
            if ist < T.wohlfuehl[1] or ist > T.wohlfuehl[2] then stress = stress + T.stressProMinute end
            if (o.dreck or 0) >= A.dreck.stressAb then stress = stress + 1 end
            if stress > 0 then TriggerServerEvent('hud:server:GainStress', stress) end
        end
    end
end)

---------------------------------------------------------------------------
-- Möbel: Teleskop, Klima/Kamin
---------------------------------------------------------------------------

local teleskopAn = false
local function teleskop(m)
    if teleskopAn then return end
    if Drin and Drin.shell then return notify('Von hier unten sieht man nichts.', 'error') end
    teleskopAn = true
    local p = m.pos
    local cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    local rotZ, rotX, fov = (m.rot and m.rot.z or 0.0), 10.0, 30.0
    SetCamCoord(cam, p.x, p.y, p.z + 1.4)
    RenderScriptCams(true, false, 0, true, true)
    SetTimecycleModifier('telescope')
    lib.showTextUI('Maus: schwenken · Mausrad: Zoom · [Rücktaste] beenden', { icon = 'binoculars' })
    CreateThread(function()
        while teleskopAn do
            DisableAllControlActions(0)
            rotZ = rotZ - GetDisabledControlNormal(0, 1) * 6.0
            rotX = math.max(-20.0, math.min(70.0, rotX - GetDisabledControlNormal(0, 2) * 6.0))
            if IsDisabledControlJustPressed(0, 241) then fov = math.max(4.0, fov - 3.0) end
            if IsDisabledControlJustPressed(0, 242) then fov = math.min(50.0, fov + 3.0) end
            SetCamRot(cam, rotX, 0.0, rotZ, 2)
            SetCamFov(cam, fov)
            if IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 200) then teleskopAn = false end
            Wait(0)
        end
        RenderScriptCams(false, false, 0, true, true)
        DestroyCam(cam, false)
        ClearTimecycleModifier()
        lib.hideTextUI()
    end)
end

function ImmoMoebelAlltag(opts, immo, m, k)
    if k.teleskop then
        opts[#opts + 1] = { name = 'ds_immo_teleskop', icon = 'fa-solid fa-binoculars', label = 'Durchschauen', distance = 2.0, onSelect = function() teleskop(m) end }
    end
    if (k.klima or k.kamin) and m.bereich == 'innen' then
        opts[#opts + 1] = { name = 'ds_immo_klima', icon = 'fa-solid fa-' .. (k.kamin and 'fire' or 'snowflake'), label = k.kamin and 'Kamin' or 'Klimaanlage einstellen', distance = 2.0,
            canInteract = function() return Drin and Drin.id == immo and ImmoRolle(immo) ~= nil end, onSelect = klimaDialog }
    end
end

---------------------------------------------------------------------------
-- Lieferwagen
---------------------------------------------------------------------------

local wagen = {} -- lieferungId -> { veh, fahrer, paket }

local function wagenWeg(id, abfahren)
    local w = wagen[id]
    if not w then return end
    wagen[id] = nil
    if w.paket and DoesEntityExist(w.paket) then exports.ox_target:removeLocalEntity(w.paket) DeleteEntity(w.paket) end
    if abfahren and w.veh and DoesEntityExist(w.veh) and w.fahrer and DoesEntityExist(w.fahrer) then
        TaskVehicleDriveWander(w.fahrer, w.veh, 15.0, 786603)
        SetTimeout(25000, function()
            if DoesEntityExist(w.veh) then DeleteEntity(w.veh) end
            if DoesEntityExist(w.fahrer) then DeleteEntity(w.fahrer) end
        end)
    else
        if w.veh and DoesEntityExist(w.veh) then DeleteEntity(w.veh) end
        if w.fahrer and DoesEntityExist(w.fahrer) then DeleteEntity(w.fahrer) end
    end
end

local function wagenSpawnen(l)
    local p = l.pos
    local vh, ph, bh = joaat(A.lieferung.wagen), joaat('s_m_m_ups_01'), joaat(A.lieferung.paket)
    if not IsModelInCdimage(vh) then return end
    lib.requestModel(vh, 5000) lib.requestModel(ph, 5000) lib.requestModel(bh, 5000)
    local h = math.rad(p.w or 0.0)
    local vpos = vec3(p.x + math.cos(h) * 3.5, p.y + math.sin(h) * 3.5, p.z)
    local veh = CreateVehicle(vh, vpos.x, vpos.y, vpos.z, (p.w or 0.0), false, false)
    SetVehicleOnGroundProperly(veh)
    SetVehicleDoorOpen(veh, 2, false, false) SetVehicleDoorOpen(veh, 3, false, false)
    local fahrer = CreatePedInsideVehicle(veh, 26, ph, -1, false, false)
    SetBlockingOfNonTemporaryEvents(fahrer, true)
    local paket = CreateObject(bh, p.x, p.y, p.z - 0.95, false, false, false)
    PlaceObjectOnGroundProperly(paket)
    FreezeEntityPosition(paket, true)
    SetModelAsNoLongerNeeded(vh) SetModelAsNoLongerNeeded(ph) SetModelAsNoLongerNeeded(bh)
    exports.ox_target:addLocalEntity(paket, { { name = 'ds_immo_lieferung', icon = 'fa-solid fa-box', label = ('Lieferung annehmen: %s'):format(l.label), distance = 2.5,
        onSelect = function()
            local ok, msg = lib.callback.await('ds_immo:server:lieferungAnnehmen', false, l.id)
            notify(msg or 'Nicht möglich.', ok and 'success' or 'error')
            if ok then OffeneLieferungWeg(l.id) wagenWeg(l.id, true) end
        end } })
    wagen[l.id] = { veh = veh, fahrer = fahrer, paket = paket }
end

local offen = {} -- id -> Lieferung
local function lieferungenLaden()
    offen = {}
    for _, l in ipairs(lib.callback.await('ds_immo:server:lieferungen', false) or {}) do offen[l.id] = l end
end
function OffeneLieferungWeg(id) offen[id] = nil end
RegisterNetEvent('ds_immo:client:lieferung', lieferungenLaden)
RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function() SetTimeout(5000, lieferungenLaden) end)

CreateThread(function()
    Wait(5000)
    lieferungenLaden()
    local takt = 0
    while true do
        Wait(2000)
        takt = takt + 1
        if takt % 30 == 0 then lieferungenLaden() end -- jede Minute neu (falls die Ankunftsmeldung verpasst wurde)
        local pos = GetEntityCoords(cache.ped)
        for id, l in pairs(offen) do
            local nah = #(pos - vec3(l.pos.x, l.pos.y, l.pos.z)) < 150.0
            if nah and not wagen[id] and not Drin then wagenSpawnen(l) elseif not nah and wagen[id] then wagenWeg(id) end
        end
        for id in pairs(wagen) do if not offen[id] then wagenWeg(id, true) end end
    end
end)

---------------------------------------------------------------------------
-- Verwaltung: Lieferpunkt, Gäste
---------------------------------------------------------------------------

local function gaesteMenue(id, zurueck)
    local ok, liste = lib.callback.await('ds_immo:server:gaeste', false, id, 'liste')
    if not ok then return notify(liste or 'Nicht möglich.', 'error') end
    local options = {
        { title = 'Gast einladen', description = 'Server-ID der Person; sie kommt für die gewählte Zeit ohne Klingeln hinein (nicht einrichten, nicht abschließen)', icon = 'user-plus', onSelect = function()
            local input = lib.inputDialog('Gast einladen', {
                { type = 'number', label = 'Server-ID', required = true, min = 1 },
                { type = 'slider', label = 'Stunden', default = 2, min = 1, max = A.gaeste.maxStunden, step = 1 },
            })
            if not input then return end
            local res, msg = lib.callback.await('ds_immo:server:gaeste', false, id, 'einladen', { ziel = input[1], stunden = input[2] })
            if not res then notify(msg or 'Nicht möglich.', 'error') else notify('Eingeladen.', 'success') end
            gaesteMenue(id, zurueck)
        end },
    }
    for _, g in ipairs(liste or {}) do
        options[#options + 1] = { title = g.name, description = ('noch %d Min. – klicken zum Ausladen'):format(g.minuten), icon = 'user-clock', onSelect = function()
            lib.callback.await('ds_immo:server:gaeste', false, id, 'weg', g.cid)
            gaesteMenue(id, zurueck)
        end }
    end
    lib.registerContext({ id = 'ds_immo_gaeste', title = 'Gäste', menu = zurueck, options = options })
    lib.showContext('ds_immo_gaeste')
end

function ImmoVerwaltungExtras(options, e)
    if e.rolle ~= 'Eigentümer' and e.rolle ~= 'Mieter' then return end
    if e.innen then
        options[#options + 1] = { title = 'Gäste einladen', description = 'Zutritt auf Zeit ohne Schlüssel', icon = 'user-group', arrow = true,
            onSelect = function() CreateThread(function() gaesteMenue(e.id, 'ds_immo_verwaltung') end) end }
    end
    options[#options + 1] = { title = 'Haustiere', description = 'Hund, Katze & Co. – Korb, füttern, Gassi', icon = 'paw', arrow = true,
        onSelect = function() ImmoHaustierMenue(e.id, 'ds_immo_verwaltung') end }
    options[#options + 1] = { title = 'Lieferpunkt hier setzen', description = 'Hier hält der Lieferwagen bei Möbelbestellungen (draußen, nah an der Haustür)', icon = 'truck',
        onSelect = function()
            local ok, msg = lib.callback.await('ds_immo:server:lieferpunkt', false, e.id)
            notify(msg or 'Nicht möglich.', ok and 'success' or 'error')
        end }
end

RegisterNetEvent('ds_immo:client:wegpunkt', function(p) if p then SetNewWaypoint(p.x + 0.0, p.y + 0.0) end end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    muellWeg()
    for id in pairs(wagen) do wagenWeg(id) end
    if teleskopAn then teleskopAn = false RenderScriptCams(false, false, 0, true, true) ClearTimecycleModifier() end
end)
