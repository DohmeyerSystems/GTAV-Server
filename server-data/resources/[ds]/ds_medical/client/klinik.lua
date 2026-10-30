-- Klinik (Client): Behandlungsplätze (Zielpunkte, Infusionsständer, Setzen per Vorschau), Liegen auf dem Platz, Narkose,
-- Einträge im Notfall-Menü (Blutgruppe, Konserve, Ultraschall, Röntgen, OP/Gips) und die Geräte-Oberflächen.
local KL = Config.Klinik
local KEY_G = 47
local ARBEITEN = { dict = 'anim@amb@clubhouse@tutorial@bkr_tut_ig3@', clip = 'machinic_loop_mechandplayer' }
local ZONEN = { { 'kopf', 'Kopf' }, { 'brust', 'Brust' }, { 'bauch', 'Bauch' }, { 'arm_l', 'Linker Arm' }, { 'arm_r', 'Rechter Arm' }, { 'bein_l', 'Linkes Bein' }, { 'bein_r', 'Rechtes Bein' } }
local ZNAME = {}
for _, z in ipairs(ZONEN) do ZNAME[z[1]] = z[2] end

local function notify(msg, art) lib.notify({ title = 'Klinik', description = msg, type = art or 'inform', duration = 7000 }) end

Klinik = { aktion = {} }

---------------------------------------------------------------------------
-- Plätze: Zielpunkte und Infusionsständer
---------------------------------------------------------------------------

local zonen, staender = {}, {}

local function belegtVon(id) return (GlobalState.ds_klinikbelegt or {})[tostring(id)] end

local function pedVonKey(key)
    local typ, id = tostring(key or ''):match('^(%a):(%d+)$')
    id = tonumber(id)
    if typ == 'p' and id then
        local pl = GetPlayerFromServerId(id)
        return pl ~= -1 and GetPlayerPed(pl) or nil, id
    elseif typ == 'n' and id and NetworkDoesNetworkIdExist(id) then
        local e = NetToPed(id)
        return e ~= 0 and e or nil
    end
end

local function imDienst()
    local j = exports.qbx_core:GetPlayerData()?.job
    return (j and j.type == Config.EmsJobType and j.onduty) or LocalPlayer.state.ds_medtest == true
end

---Personen/Puppen, die man auf den Platz legen kann
local function kandidaten(c)
    local l = {}
    for _, pid in ipairs(GetActivePlayers()) do
        local ped = GetPlayerPed(pid)
        local sid = GetPlayerServerId(pid)
        if (ped ~= cache.ped or LocalPlayer.state.ds_medtest) and #(GetEntityCoords(ped) - c) <= KL.reichweite + 2.0 and not Player(sid).state.ds_aufPlatz then
            local st = Player(sid).state
            l[#l + 1] = { key = 'p:' .. sid, label = ('%s (%d)%s'):format(st.dead and 'Bewusstlose Person' or 'Person', sid, st.ds_aufTrage and ' · auf der Trage' or '') }
        end
    end
    for _, ped in ipairs(GetGamePool('CPed')) do
        if not IsPedAPlayer(ped) and NetworkGetEntityIsNetworked(ped) and Entity(ped).state.ds_puppe and #(GetEntityCoords(ped) - c) <= KL.reichweite + 2.0 then
            l[#l + 1] = { key = 'n:' .. PedToNet(ped), label = 'Übungspuppe' }
        end
    end
    return l
end

local function lagern(pl)
    local l = kandidaten(vec3(pl.x, pl.y, pl.z))
    if #l == 0 then return notify('Niemand in der Nähe des Platzes.', 'error') end
    local key = l[1].key
    if #l > 1 then
        local opt = {}
        for _, k in ipairs(l) do opt[#opt + 1] = { value = k.key, label = k.label } end
        local input = lib.inputDialog(pl.label, { { type = 'select', label = 'Wen hinlegen?', options = opt, required = true } })
        if not input then return end
        key = input[1]
    end
    local ok, err = lib.callback.await('ds_medical:server:lagern', false, pl.id, key)
    notify(ok and ('Patient liegt auf: %s.'):format(pl.label) or err or 'Nicht möglich.', ok and 'success' or 'error')
end

local function staenderModell()
    for _, m in ipairs(KL.staender.modelle) do
        if IsModelInCdimage(joaat(m)) then return joaat(m) end
    end
end

local function plaetzeAufbauen(liste)
    for _, z in pairs(zonen) do exports.ox_target:removeZone(z) end
    for _, o in pairs(staender) do if DoesEntityExist(o) then DeleteEntity(o) end end
    zonen, staender = {}, {}
    local sm = staenderModell()
    for _, pl in ipairs(liste or {}) do
        local typ = KL.typen[pl.typ]
        zonen[pl.id] = exports.ox_target:addSphereZone({
            coords = vec3(pl.x, pl.y, pl.z), radius = 1.3, debug = false,
            options = {
                { name = 'ds_platz_lagern', icon = 'fa-solid fa-bed-pulse', label = ('Patient hinlegen (%s)'):format(pl.label), distance = 3.0,
                    canInteract = function() return imDienst() and not belegtVon(pl.id) end,
                    onSelect = function() lagern(pl) end },
                { name = 'ds_platz_behandeln', icon = 'fa-solid fa-user-doctor', label = ('Patient versorgen (%s)'):format(pl.label), distance = 3.0,
                    canInteract = function() return imDienst() and belegtVon(pl.id) ~= nil end,
                    onSelect = function()
                        local key = belegtVon(pl.id)
                        local ped, sid = pedVonKey(key)
                        if not ped then return notify('Patient nicht in Sichtweite.', 'error') end
                        Notfall.oeffnen(key, ped, sid)
                    end },
            },
        })
        if typ.transfusion and sm then
            lib.requestModel(sm)
            local o = KL.staender.offset
            local w = math.rad(pl.w or 0.0)
            local x = pl.x + o.x * math.cos(w) - o.y * math.sin(w)
            local y = pl.y + o.x * math.sin(w) + o.y * math.cos(w)
            local obj = CreateObject(sm, x, y, pl.z + o.z, false, false, false)
            PlaceObjectOnGroundProperly(obj)
            FreezeEntityPosition(obj, true)
            staender[pl.id] = obj
        end
    end
    if sm then SetModelAsNoLongerNeeded(sm) end
end

AddStateBagChangeHandler('ds_klinikplaetze', 'global', function(_, _, liste) plaetzeAufbauen(liste) end)
CreateThread(function() Wait(1500) plaetzeAufbauen(GlobalState.ds_klinikplaetze) end)

---Freier Platz in der Nähe (für die Trage: „Auf Behandlungsplatz umlagern“)
function Klinik.freierPlatz(c)
    local best, bestD
    for _, pl in ipairs(GlobalState.ds_klinikplaetze or {}) do
        local d = #(vec3(pl.x, pl.y, pl.z) - c)
        if d <= KL.reichweite + 2.0 and not belegtVon(pl.id) and (not bestD or d < bestD) then best, bestD = pl, d end
    end
    return best
end

---------------------------------------------------------------------------
-- Platz setzen (Team): liegende Vorschau, Mausrad drehen, Bild↑/↓ Höhe, Linksklick speichern
---------------------------------------------------------------------------

RegisterNetEvent('ds_medical:client:platzSetzen', function(typ, label)
    local ghost = ClonePed(cache.ped, false, false, true)
    SetEntityAlpha(ghost, 170, false)
    SetEntityCollision(ghost, false, false)
    SetEntityInvincible(ghost, true)
    FreezeEntityPosition(ghost, true)
    SetBlockingOfNonTemporaryEvents(ghost, true)
    lib.requestAnimDict(KL.liegen.dict)
    TaskPlayAnim(ghost, KL.liegen.dict, KL.liegen.clip, 8.0, -8.0, -1, 1, 0, false, false, false)
    local dreh, hoehe = GetEntityHeading(cache.ped), 1.0
    lib.showTextUI(('%s setzen  \n[Linksklick] Speichern · [Rechtsklick] Abbrechen  \n[Mausrad] Drehen · [Bild ↑/↓] Höhe'):format(KL.typen[typ].label), { icon = 'bed-pulse' })
    local ergebnis
    while true do
        for _, c in ipairs({ 24, 25, 14, 15, 10, 11, 140, 141, 142 }) do DisableControlAction(0, c, true) end
        local cam = GetGameplayCamCoord()
        local rot = GetGameplayCamRot(2)
        local r = vec3(math.rad(rot.x), 0.0, math.rad(rot.z))
        local dir = vec3(-math.sin(r.z) * math.abs(math.cos(r.x)), math.cos(r.z) * math.abs(math.cos(r.x)), math.sin(r.x))
        local ziel = cam + dir * 8.0
        local ray = StartShapeTestLosProbe(cam.x, cam.y, cam.z, ziel.x, ziel.y, ziel.z, 1 + 16, cache.ped, 4)
        local status, treffer, p
        repeat status, treffer, p = GetShapeTestResult(ray) Wait(0) until status ~= 1
        if IsDisabledControlPressed(0, 14) then dreh = dreh + 3.0 end
        if IsDisabledControlPressed(0, 15) then dreh = dreh - 3.0 end
        if IsDisabledControlPressed(0, 10) then hoehe = hoehe + 0.01 end
        if IsDisabledControlPressed(0, 11) then hoehe = hoehe - 0.01 end
        if treffer == 1 then
            SetEntityCoordsNoOffset(ghost, p.x, p.y, p.z + hoehe, false, false, false)
            SetEntityHeading(ghost, dreh)
        end
        if not IsEntityPlayingAnim(ghost, KL.liegen.dict, KL.liegen.clip, 3) then TaskPlayAnim(ghost, KL.liegen.dict, KL.liegen.clip, 8.0, -8.0, -1, 1, 0, false, false, false) end
        if IsDisabledControlJustPressed(0, 25) then break end
        if IsDisabledControlJustPressed(0, 24) and treffer == 1 then
            local c = GetEntityCoords(ghost)
            ergebnis = { x = c.x, y = c.y, z = c.z, w = dreh % 360.0 }
            break
        end
    end
    lib.hideTextUI()
    DeleteEntity(ghost)
    if not ergebnis then return notify('Abgebrochen.') end
    local ok, id = lib.callback.await('ds_medical:server:platzSpeichern', false, typ, label, ergebnis)
    notify(ok and ('Platz #%d gespeichert.'):format(id) or 'Speichern nicht möglich.', ok and 'success' or 'error')
end)

RegisterNetEvent('ds_medical:client:platzListe', function(liste)
    local opt = {}
    for _, pl in ipairs(liste) do
        opt[#opt + 1] = {
            title = ('#%d %s'):format(pl.id, pl.label), description = ('%s · %.1f m entfernt%s'):format(KL.typen[pl.typ].label,
                #(GetEntityCoords(cache.ped) - vec3(pl.x, pl.y, pl.z)), belegtVon(pl.id) and ' · belegt' or ''),
            icon = 'bed-pulse',
            onSelect = function()
                lib.registerContext({ id = 'ds_klinik_platz', title = pl.label, menu = 'ds_klinik_plaetze', options = {
                    { title = 'Hingehen', icon = 'location-arrow', onSelect = function() SetEntityCoords(cache.ped, pl.x + 1.0, pl.y, pl.z, false, false, false, false) end },
                    { title = 'Löschen', icon = 'trash', onSelect = function()
                        local ok, err = lib.callback.await('ds_medical:server:platzLoeschen', false, pl.id)
                        notify(ok and 'Gelöscht.' or err or 'Nicht möglich.', ok and 'success' or 'error')
                    end },
                } })
                lib.showContext('ds_klinik_platz')
            end,
        }
    end
    if #opt == 0 then opt[1] = { title = 'Noch keine Plätze', description = '/klinikpunkt op | schockraum | roentgen | bett', disabled = true } end
    lib.registerContext({ id = 'ds_klinik_plaetze', title = 'Behandlungsplätze', options = opt })
    lib.showContext('ds_klinik_plaetze')
end)

---------------------------------------------------------------------------
-- Ich liege auf einem Platz / Narkose / Transfusionsreaktion
---------------------------------------------------------------------------

AddStateBagChangeHandler('ds_aufPlatz', ('player:%s'):format(cache.serverId), function(_, _, pl)
    if not pl then
        FreezeEntityPosition(cache.ped, false)
        StopAnimTask(cache.ped, KL.liegen.dict, KL.liegen.clip, 1.0)
        return
    end
    CreateThread(function()
        Wait(0)
        SetEntityCoordsNoOffset(cache.ped, pl.x, pl.y, pl.z, false, false, false)
        SetEntityHeading(cache.ped, pl.w or 0.0)
        FreezeEntityPosition(cache.ped, true)
        lib.requestAnimDict(KL.liegen.dict)
        local hinweis = false
        while LocalPlayer.state.ds_aufPlatz do
            if not IsEntityPositionFrozen(cache.ped) then -- z. B. nach dem Aufwachen (neuer Ped): wieder hinlegen
                SetEntityCoordsNoOffset(cache.ped, pl.x, pl.y, pl.z, false, false, false)
                SetEntityHeading(cache.ped, pl.w or 0.0)
                FreezeEntityPosition(cache.ped, true)
            end
            if not IsEntityPlayingAnim(cache.ped, KL.liegen.dict, KL.liegen.clip, 3) then
                TaskPlayAnim(cache.ped, KL.liegen.dict, KL.liegen.clip, 8.0, -8.0, -1, 1, 0, false, false, false)
            end
            local wach = not LocalPlayer.state.dead and not LocalPlayer.state.ds_narkose
            if wach and not hinweis then lib.showTextUI('[G] Aufstehen', { icon = 'person' }) hinweis = true end
            if not wach and hinweis then lib.hideTextUI() hinweis = false end
            if wach and IsControlJustPressed(0, KEY_G) then TriggerServerEvent('ds_medical:server:platzAufstehen') end
            Wait(0)
        end
        if hinweis then lib.hideTextUI() end
        local c = GetOffsetFromEntityInWorldCoords(cache.ped, 1.0, 0.0, 0.0)
        SetEntityCoords(cache.ped, c.x, c.y, c.z, false, false, false, false)
    end)
end)

AddStateBagChangeHandler('ds_narkose', ('player:%s'):format(cache.serverId), function(_, _, an)
    if not an then return DoScreenFadeIn(1500) end
    DoScreenFadeOut(2500)
    CreateThread(function()
        while LocalPlayer.state.ds_narkose do
            DisableAllControlActions(0)
            EnableControlAction(0, 1, true) EnableControlAction(0, 2, true) EnableControlAction(0, 245, true) EnableControlAction(0, 249, true)
            Wait(0)
        end
    end)
end)

RegisterNetEvent('ds_medical:client:transfusionsreaktion', function(schaden)
    if GetInvokingResource() then return end
    ShakeGameplayCam('DRUNK_SHAKE', 1.2)
    AnimpostfxPlay('DrugsMichaelAliensFight', 15000, false)
    SetEntityHealth(cache.ped, math.max(101, GetEntityHealth(cache.ped) - (tonumber(schaden) or 25)))
    lib.notify({ title = 'Körper', description = 'Dir wird heiß und kalt, der Rücken schmerzt, das Herz rast.', type = 'error', duration = 10000 })
    SetTimeout(15000, function() StopGameplayCamShaking(true) end)
end)

-- Übungspuppe auf dem Platz (wer sie steuert, legt sie hin)
RegisterNetEvent('ds_medical:client:puppePlatz', function(net, pl)
    local ped = NetworkDoesNetworkIdExist(net) and NetToPed(net) or 0
    if ped == 0 or not NetworkHasControlOfEntity(ped) then return end
    if pl then
        SetEntityCoordsNoOffset(ped, pl.x, pl.y, pl.z, false, false, false)
        SetEntityHeading(ped, pl.w or 0.0)
        FreezeEntityPosition(ped, true)
    else
        FreezeEntityPosition(ped, false)
    end
end)

---------------------------------------------------------------------------
-- Einträge im Notfall-Menü und Aktionen
---------------------------------------------------------------------------

function Klinik.eintraege(i, neu)
    local k = i.klinik
    if not k then return end
    local r, m = k.rechte, k.material
    local kann = i.platz and i.platz.kann or {}
    if i.blutgruppe then
        neu('k_blutgruppe', ('Blutgruppe %s'):format(i.blutgruppe), 'blut', r.blutgruppe, true, 'bestimmt')
    else
        neu('k_blutgruppe', 'Blutgruppe bestimmen', 'blut', r.blutgruppe, (m.test or 0) < 1, 'Kein Test')
    end
    if i.transfusion then
        neu('k_transfusion', ('Konserve %s läuft'):format(i.transfusion.gruppe), 'beutel', r.transfusion, true, ('%d s'):format(i.transfusion.rest))
    else
        neu('k_transfusion', 'Blutkonserve anhängen', 'beutel', r.transfusion, #(m.konserven or {}) == 0, 'Keine Konserve')
    end
    neu('k_ultraschall', 'Ultraschall (eFAST)', 'schall', r.ultraschall, not kann.ultraschall and (m.ultraschall or 0) < 1, 'Kein Gerät')
    if kann.roentgen then neu('k_roentgen', 'Röntgen', 'roentgen', r.roentgen) end
    if kann.op or kann.gips then neu('k_op', 'Operation / Gips', 'op', r.op or r.gips) end
    if i.platz then neu('k_runter', ('Vom %s nehmen'):format(i.platz.label), 'aufhelfen', r.lagern) end
end

local function untermenu(titel, eintraege)
    eintraege[#eintraege + 1] = { id = 'k_zurueck', label = 'Zurück', icon = 'zurueck' }
    Notfall.nui('menu', { eintraege = eintraege, name = titel, x = 0.6, y = 0.42 })
    SetNuiFocus(true, true)
end

function Klinik.aktion.k_zurueck() Notfall.zurueck() end

function Klinik.aktion.k_blutgruppe()
    local A = Notfall.aktiv()
    Notfall.haltung(Notfall.KNIEN)
    if not Notfall.fortschritt('Bedside-Test: Blut auf die Testkarte', 8000) then return Notfall.zurueck() end
    local ok, g = lib.callback.await('ds_medical:server:blutgruppeTest', false, A.key)
    notify(ok and ('Agglutination abgelesen: Blutgruppe %s.'):format(g) or g or 'Nicht möglich.', ok and 'success' or 'error')
    Notfall.zurueck()
end

function Klinik.aktion.k_transfusion()
    local A = Notfall.aktiv()
    local l = {}
    for _, k in ipairs(A.info.klinik.material.konserven or {}) do
        l[#l + 1] = { id = 'k_konserve:' .. k.slot, label = ('Konserve %s'):format(k.gruppe), icon = 'beutel', hinweis = ('%d×'):format(k.anzahl) }
    end
    local g = A.info.blutgruppe
    untermenu(g and ('Patient: %s'):format(g) or 'Blutgruppe unbekannt', l)
end

local function transfusion(slot)
    local A = Notfall.aktiv()
    Notfall.haltung(Notfall.KNIEN)
    if not Notfall.fortschritt('Konserve prüfen, anhängen, Transfusion starten', 7000) then return Notfall.zurueck() end
    local ok, msg, reaktion = lib.callback.await('ds_medical:server:transfusion', false, A.key, tonumber(slot))
    notify(msg or (ok and 'Transfusion läuft.' or 'Nicht möglich.'), reaktion and 'error' or ok and 'success' or 'error')
    Notfall.zurueck()
end

function Klinik.aktion.k_ultraschall()
    local A = Notfall.aktiv()
    local d, grund = lib.callback.await('ds_medical:server:ultraschall', false, A.key)
    if not d then notify(grund or 'Nicht möglich.', 'error') return Notfall.zurueck() end
    A.modus = 'spiel'
    Notfall.haltung(Notfall.KNIEN)
    Notfall.nui('ultraschall', { daten = d, cfg = KL.ultraschall })
    SetNuiFocus(true, true)
end

function Klinik.aktion.k_roentgen()
    local l = {}
    for _, z in ipairs(ZONEN) do l[#l + 1] = { id = 'k_roe:' .. z[1], label = ('Röntgen: %s'):format(z[2]), icon = 'roentgen' } end
    untermenu('Röntgen', l)
end

local function roentgen(zone)
    local A = Notfall.aktiv()
    if not Notfall.fortschritt(('Aufnahme %s – alle raus aus dem Raum'):format(ZNAME[zone]), 5000) then return Notfall.zurueck() end
    local d, grund = lib.callback.await('ds_medical:server:roentgen', false, A.key, zone)
    if not d then notify(grund or 'Nicht möglich.', 'error') return Notfall.zurueck() end
    A.modus = 'spiel'
    Notfall.nui('roentgen', { daten = d })
    SetNuiFocus(true, true)
end

local function opStarten(zone, index, art)
    local A = Notfall.aktiv()
    local d, grund = lib.callback.await('ds_medical:server:opStart', false, A.key, zone, tonumber(index), art)
    if not d then notify(grund or 'Nicht möglich.', 'error') return Notfall.zurueck() end
    if d.narkose then notify('Narkose eingeleitet – der Patient schläft.', 'inform') end
    A.modus = 'spiel'
    lib.requestAnimDict(ARBEITEN.dict)
    TaskPlayAnim(cache.ped, ARBEITEN.dict, ARBEITEN.clip, 8.0, -8.0, -1, 1, 0, false, false, false)
    Notfall.nui('op', { daten = d, cfg = KL.op })
    SetNuiFocus(true, true)
end

function Klinik.aktion.k_op()
    local A = Notfall.aktiv()
    local i = A.info
    local r = i.klinik.rechte
    local kann = i.platz and i.platz.kann or {}
    local l = {}
    for _, v in ipairs(i.verletzungen or {}) do
        local wo = ZNAME[v.zone] or v.zone
        if (v.art == 'schuss' or (v.art == 'schnitt' and v.stufe >= 2)) and not v.versorgt and kann.op and r.op then
            l[#l + 1] = { id = ('k_opv:%s:%d:op'):format(v.zone, v.index), label = ('OP: %s · %s'):format(v.art == 'schuss' and 'Schusswunde' or 'Schnittwunde', wo), icon = 'op' }
        elseif v.art == 'bruch' and v.stufe >= 2 and v.gips ~= 'gips' and kann.gips and r.gips then
            l[#l + 1] = { id = ('k_opv:%s:%d:gips'):format(v.zone, v.index), label = ('Gips: Bruch · %s'):format(wo), icon = 'roentgen',
                aus = not v.geroentgt or nil, hinweis = not v.geroentgt and 'erst röntgen' or nil }
        end
    end
    if #l == 0 then notify('Hier gibt es nichts zu operieren oder zu gipsen.') return Notfall.zurueck() end
    untermenu('Operation / Gips', l)
end

function Klinik.aktion.k_runter()
    local A = Notfall.aktiv()
    local id = A.info.platz and A.info.platz.id
    Notfall.beenden()
    local ok, err = lib.callback.await('ds_medical:server:platzRunter', false, id)
    if not ok and err then notify(err, 'error') end
end

-- Aus der Patientenansicht (Knopf an der Verletzung)
function Klinik.aktion.k_opdirekt(d) opStarten(d.zone, d.index, d.art) end

-- Untermenü-Einträge mit Parameter: k_konserve:<slot>, k_roe:<zone>, k_opv:<zone>:<index>:<art>
setmetatable(Klinik.aktion, { __index = function(_, id)
    local slot = id:match('^k_konserve:(%d+)$')
    if slot then return function() transfusion(slot) end end
    local zone = id:match('^k_roe:(%a[%a_]*)$')
    if zone then return function() roentgen(zone) end end
    local z, idx, art = id:match('^k_opv:([%a_]+):(%d+):(%a+)$')
    if z then return function() opStarten(z, idx, art) end end
end })

---------------------------------------------------------------------------
-- NUI-Rückrufe der Geräte
---------------------------------------------------------------------------

local function zurueckZumMenue()
    ClearPedTasks(cache.ped)
    if Notfall.aktiv() then CreateThread(Notfall.zurueck) end
end

RegisterNUICallback('ultraschallZu', function(_, cb) cb(1) zurueckZumMenue() end)
RegisterNUICallback('roentgenZu', function(_, cb) cb(1) zurueckZumMenue() end)

RegisterNUICallback('opFertig', function(d, cb)
    cb(1)
    CreateThread(function()
        local ok, msg = lib.callback.await('ds_medical:server:opFertig', false,
            { erfolg = d.erfolg == true, abbruch = d.abbruch == true, blutverlust = tonumber(d.blutverlust) or 0 })
        notify(msg or (ok and 'Fertig.' or 'Nicht möglich.'), ok and (d.erfolg and 'success' or 'inform') or 'error')
        zurueckZumMenue()
    end)
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= cache.resource then return end
    for _, o in pairs(staender) do if DoesEntityExist(o) then DeleteEntity(o) end end
    if LocalPlayer.state.ds_narkose then DoScreenFadeIn(0) end
    FreezeEntityPosition(cache.ped, false)
end)
