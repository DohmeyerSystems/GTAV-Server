-- Handy „iFruit 18“: Öffnen, Animation, Netz, Akku, Anrufe, Klingeln, Brücke zur Oberfläche

local GERAET = Config.GeraetItem
local offen = false
local imei        -- aktives Gerät (zuletzt geöffnet)
local akku        -- Akkustand des aktiven Geräts (Kommazahl)
local tel = {}    -- Telefonstatus vom Server: { aktiv, gehalten, rein, raus } (Gespräche mit Teilnehmerliste)
local video       -- { partner, handles } solange ein Videoanruf läuft
local prop
local tippt = false
local taschenlampe = false
local powerbankSlot
local kamera       -- { selfie } solange die Kamera-App aktiv ist
local kameraEnde   -- (vorab deklariert, unten definiert)

local function notify(msg, kind) lib.notify({ title = Config.Modell, description = msg, type = kind or 'inform' }) end

local function strasse()
    -- Adresse mit PLZ (ds_karte), z. B. „Strawberry Ave / Davis Ave · 20095 Strawberry“
    if GetResourceState('ds_karte') == 'started' then return exports.ds_karte:Adresse().kurz end
    local c = GetEntityCoords(cache.ped)
    local s, k = GetStreetNameAtCoord(c.x, c.y, c.z)
    local name = GetStreetNameFromHashKey(s)
    if k ~= 0 then name = ('%s / %s'):format(name, GetStreetNameFromHashKey(k)) end
    return name
end

local function playerData() return exports.qbx_core:GetPlayerData() or {} end
local function zuHause() return (playerData().metadata or {}).ds_immo_drin ~= nil end
local function hat(item) return exports.ox_inventory:Search('count', item) > 0 end

---Alle Handys im Inventar (Slot-Tabellen mit Metadaten)
local function handys()
    local list = {}
    for _, h in pairs(exports.ox_inventory:Search('slots', GERAET) or {}) do list[#list + 1] = h end
    table.sort(list, function(a, b) return a.slot < b.slot end)
    return list
end

---Aktives Handy: das zuletzt geöffnete (per IMEI), sonst das erste
local function aktivesHandy()
    local list = handys()
    for _, h in ipairs(list) do
        if imei and h.metadata and h.metadata.imei == imei then return h end
    end
    local h = list[1]
    if h and h.metadata then imei, akku = h.metadata.imei, h.metadata.akku or 100 end
    return h
end

local function gesperrt()
    return LocalPlayer.state.dead or LocalPlayer.state.ds_cuffed or IsPedSwimmingUnderWater(cache.ped) or IsPauseMenuActive()
end

---------------------------------------------------------------------------
-- Netz (Anzeige; der Server prüft selbst)
---------------------------------------------------------------------------

local function signal()
    if zuHause() then return 2, true end
    local c = GetEntityCoords(cache.ped)
    local best = 0
    for _, m in ipairs(Config.Funkmasten) do
        local q = 1 - #(vec2(c.x, c.y) - vec2(m[1], m[2])) / m[3]
        if q > best then best = q end
    end
    local stufe = best > 0.6 and 4 or best > 0.4 and 3 or best > 0.2 and 2 or best > 0 and 1 or 0
    if GetInteriorFromEntity(cache.ped) ~= 0 then stufe = stufe - 1 end -- Innenräume, Tunnel, Tiefgaragen
    if IsEntityInWater(cache.ped) and IsPedSwimmingUnderWater(cache.ped) then stufe = 0 end
    return math.max(0, stufe), false
end

---------------------------------------------------------------------------
-- Requisite + Animation
---------------------------------------------------------------------------

local function animDict() return cache.vehicle and 'anim@cellphone@in_car@ps' or 'cellphone@' end

local function propAn()
    if prop and DoesEntityExist(prop) then return end
    local model = lib.requestModel(`prop_npc_phone_02`)
    prop = CreateObject(model, 0.0, 0.0, 0.0, true, true, false)
    AttachEntityToEntity(prop, cache.ped, GetPedBoneIndex(cache.ped, 28422), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(model)
end

local function propAus()
    if prop and DoesEntityExist(prop) then DeleteEntity(prop) end
    prop = nil
end

local function anim(clip, loop)
    local dict = lib.requestAnimDict(animDict())
    TaskPlayAnim(cache.ped, dict, clip, 3.0, 3.0, -1, loop and 49 or 48, 0, false, false, false)
    RemoveAnimDict(dict)
end

local function telefoniert() return (tel.aktiv or tel.gehalten or tel.raus) ~= nil end
-- Am Ohr nur ohne Lautsprecher und ohne Video; sonst hält die Figur das Handy vor sich
local function amOhr()
    if tel.raus then return true end
    local g = tel.aktiv
    return g ~= nil and not g.lautsprecher and not g.video
end
local function haltungsModus() return amOhr() and 'ohr' or ((offen or telefoniert()) and 'hand') or 'weg' end
local letzteHaltung = 'weg'

local function haltung()
    if video and video.cellcam then return end -- Selfie-Ansicht im Videoanruf: GTA zeigt die Figur selbst mit Handy
    local modus = haltungsModus()
    letzteHaltung = modus
    if modus == 'ohr' then
        propAn()
        anim('cellphone_call_listen_base', true)
    elseif modus == 'hand' then
        propAn()
        anim('cellphone_text_in', false)
        SetTimeout(300, function() if haltungsModus() == 'hand' then anim('cellphone_text_read_base', true) end end)
    else
        anim('cellphone_text_out', false)
        SetTimeout(500, function()
            if haltungsModus() ~= 'weg' or taschenlampe then return end
            StopAnimTask(cache.ped, animDict(), 'cellphone_text_out', 1.0)
            propAus()
        end)
    end
end

---------------------------------------------------------------------------
-- Öffnen / Schließen
---------------------------------------------------------------------------

local function uhr()
    return { h = GetClockHours(), m = GetClockMinutes(), tag = GetClockDayOfMonth(), monat = GetClockMonth(), wochentag = GetClockDayOfWeek() }
end

local function status()
    local s, wlan = signal()
    return { aktion = 'status', signal = s, wlan = wlan, akku = akku or 100, laden = powerbankSlot ~= nil or (hat('ladekabel') and (zuHause() or (cache.vehicle and GetIsVehicleEngineRunning(cache.vehicle)))) or false, uhr = uhr() }
end

local function fokus(an)
    SetNuiFocus(an, an)
    SetNuiFocusKeepInput(an and not tippt)
end

local geschlossenAm = 0
local videoEnde, videoKamera -- (unten definiert)

local function schliessen()
    if kamera then kameraEnde() end
    if not offen then return end
    offen, tippt, geschlossenAm = false, false, GetGameTimer()
    if video then videoKamera() end -- Handy weg: kein Bild senden, Selfie-Ansicht aus
    fokus(false)
    SendNUIMessage({ aktion = 'schliessen' })
    haltung()
end

local function steuerungSperren()
    CreateThread(function()
        while offen do
            if not tippt and not kamera then
                DisableControlAction(0, 1, true)   -- Umsehen
                DisableControlAction(0, 2, true)
                DisableControlAction(0, 24, true)  -- Angriff
                DisableControlAction(0, 25, true)
                DisableControlAction(0, 140, true)
                DisableControlAction(0, 141, true)
                DisableControlAction(0, 142, true)
                DisableControlAction(0, 257, true)
                DisableControlAction(0, 263, true)
                DisableControlAction(0, 37, true)  -- Waffenrad
                DisableControlAction(0, 199, true) -- Pause
                DisableControlAction(0, 200, true)
                DisableControlAction(0, 245, true) -- Chat
                DisableControlAction(0, 14, true)  -- Mausrad
                DisableControlAction(0, 15, true)
                DisableControlAction(0, 16, true)
                DisableControlAction(0, 17, true)
                DisableControlAction(0, 81, true)  -- im Fahrzeug: Radiosender vor/zurück (Mausrad)
                DisableControlAction(0, 82, true)
                DisableControlAction(0, 83, true)  -- Radiotitel
                DisableControlAction(0, 84, true)
                DisableControlAction(0, 85, true)  -- Radiorad
                DisableControlAction(0, 99, true)  -- Fahrzeugwaffe wählen (Mausrad)
                DisableControlAction(0, 100, true)
            end
            if gesperrt() then schliessen() end
            Wait(0)
        end
    end)
end

local function oeffnen(slot)
    if offen then return schliessen() end
    if gesperrt() then return end
    local daten = lib.callback.await('ds_handy:server:oeffnen', false, slot)
    if not daten then return notify('Du hast kein Handy dabei.', 'error') end
    if imei ~= daten.imei then imei, akku = daten.imei, daten.akku end
    if (akku or 0) <= 0 then return notify('Der Akku ist leer – das Handy lässt sich nicht einschalten.', 'error') end
    offen = true
    daten.akku = akku
    SendNUIMessage({ aktion = 'oeffnen', geraet = daten, config = {
        modell = Config.Modell, notruf = Config.Notruf, datenpakete = Config.Datenpakete, vorwahlen = Config.Vorwahlen, apps = Config.Apps,
        markt = Config.Markt.kategorien, fms = Config.FMS,
    } })
    local e = daten.einstellungen or {}
    TriggerEvent('ds_handy:client:weckerSetzen', (e.apps or {}).uhr and e.wecker or {}, daten.imei)
    SendNUIMessage(status())
    fokus(true)
    haltung()
    if video then videoKamera() end
    steuerungSperren()
end

exports('benutzen', function(_, slot) oeffnen(slot and slot.slot) end)

lib.addKeybind({
    name = 'ds_handy',
    description = ('Handy (%s) öffnen/schließen'):format(Config.Modell),
    defaultKey = Config.Taste,
    onPressed = function()
        if offen then return schliessen() end
        if GetGameTimer() - geschlossenAm < 400 then return end -- M wurde gerade in der Oberfläche zum Schließen benutzt
        oeffnen()
    end,
})

-- Status (Uhr, Netz, Akku) während das Handy offen ist
CreateThread(function()
    while true do
        if offen then SendNUIMessage(status()) end
        Wait(2000)
    end
end)

---------------------------------------------------------------------------
-- Akku
---------------------------------------------------------------------------

local function akkuLeer()
    if telefoniert() or tel.rein then lib.callback.await('ds_handy:server:auflegen', false, 'alles') end
    schliessen()
    notify('Akku leer – das Handy hat sich ausgeschaltet.', 'error')
end

CreateThread(function()
    while true do
        Wait(60000)
        local h = aktivesHandy()
        if h then
            if akku == nil or h.metadata.imei ~= imei then akku = h.metadata.akku or 100 end
            local A = Config.Akku
            local verbrauch = A.standby + (offen and A.bildschirm or 0) + (tel.aktiv and (video and (A.video or A.anruf) or A.anruf) or 0) + (taschenlampe and 1.0 or 0)
            local laden, pbVerbrauch = 0, nil
            if hat('ladekabel') then
                if zuHause() then laden = A.ladenZuhause
                elseif cache.vehicle and GetIsVehicleEngineRunning(cache.vehicle) then laden = A.ladenAuto end
            end
            if laden == 0 and powerbankSlot then
                local pb
                for _, x in pairs(exports.ox_inventory:Search('slots', 'powerbank') or {}) do if x.slot == powerbankSlot then pb = x end end
                local rest = pb and (pb.metadata and pb.metadata.ladung or A.powerbankKapazitaet) or 0
                if rest <= 0 or akku >= 100 then
                    if pb and rest <= 0 then notify('Die Powerbank ist leer.') elseif pb then notify('Handy voll geladen – Powerbank abgesteckt.') end
                    powerbankSlot = nil
                else
                    laden = math.min(A.powerbank, rest)
                    pbVerbrauch = math.min(laden, 100 - akku + verbrauch)
                end
            end
            local alt = akku
            akku = math.max(0, math.min(100, akku - verbrauch + laden))
            if math.floor(alt * 10) ~= math.floor(akku * 10) then
                TriggerServerEvent('ds_handy:server:akku', h.slot, akku, pbVerbrauch and powerbankSlot, pbVerbrauch)
            end
            if alt > 20 and akku <= 20 and akku > 0 then notify('Akku schwach: 20 % verbleibend.', 'warning') end
            if akku <= 0 and alt > 0 then akkuLeer() end
        end
    end
end)

exports('powerbank', function(_, slot)
    if powerbankSlot then
        powerbankSlot = nil
        return notify('Powerbank abgesteckt.')
    end
    if not aktivesHandy() then return notify('Du hast kein Handy dabei.', 'error') end
    if ((slot.metadata or {}).ladung or Config.Akku.powerbankKapazitaet) <= 0 then return notify('Die Powerbank ist leer.', 'error') end
    powerbankSlot = slot.slot
    notify('Powerbank angesteckt – das Handy lädt.', 'success')
end)

exports('simEinlegen', function(_, slot)
    local ok, msg = lib.callback.await('ds_handy:server:simEinlegen', false, slot.slot)
    notify(msg or (ok and 'SIM eingelegt.' or 'Nicht möglich.'), ok and 'success' or 'error')
end)

---------------------------------------------------------------------------
-- Taschenlampe (Kontrollzentrum)
---------------------------------------------------------------------------

local function lampe(an)
    taschenlampe = an
    if not an then return end
    CreateThread(function()
        while taschenlampe do
            if not prop or not DoesEntityExist(prop) then propAn() end
            local c = GetOffsetFromEntityInWorldCoords(cache.ped, 0.0, 0.4, 0.2)
            local f = GetEntityForwardVector(cache.ped)
            DrawSpotLight(c.x, c.y, c.z, f.x, f.y, -0.15, 255, 250, 235, 18.0, 6.0, 0.0, 28.0, 30.0)
            if gesperrt() or (akku or 0) <= 0 then taschenlampe = false end
            Wait(0)
        end
        if haltungsModus() == 'weg' then propAus() end
        SendNUIMessage({ aktion = 'lampe', an = false })
    end)
end

---------------------------------------------------------------------------
-- Anrufe
---------------------------------------------------------------------------

-- Stummgeschaltete Gesprächspartner lokal über pma-voice ausblenden
local gemutet = {} -- [serverId] = true (von uns stummgeschaltet)
local function stummAbgleich()
    local soll, imGespraech = {}, {}
    for _, p in ipairs(tel.aktiv and tel.aktiv.teilnehmer or {}) do
        if p.stumm then soll[p.src] = true end
        if not p.gehalten then imGespraech[p.src] = true end
    end
    local pv = exports['pma-voice']
    for s in pairs(gemutet) do
        if not soll[s] then
            gemutet[s] = nil
            if pv:isPlayerMuted(s) then
                pv:toggleMutePlayer(s)
                -- toggleMutePlayer setzt die Lautstärke zurück: im Gespräch wieder auf Telefonlautstärke (nah dran hört man ihn direkt)
                local ply = GetPlayerFromServerId(s)
                local nah = ply ~= -1 and #(GetEntityCoords(GetPlayerPed(ply)) - GetEntityCoords(cache.ped)) <= 4.0
                if imGespraech[s] and not nah then MumbleSetVolumeOverrideByServerId(s, (pv:getCallVolume() or 60) / 100) end
            end
        end
    end
    for s in pairs(soll) do
        if not gemutet[s] and not pv:isPlayerMuted(s) then
            gemutet[s] = true
            pv:toggleMutePlayer(s)
        end
    end
end

-- Funkloch (Tunnel, Tiefgarage): nach 5 s ohne Netz bricht alles ab
local funkloch = false
local function funklochPruefen()
    if funkloch then return end
    funkloch = true
    CreateThread(function()
        local ohne = 0
        while telefoniert() do
            ohne = signal() == 0 and ohne + 1 or 0
            if ohne >= 5 then
                lib.callback.await('ds_handy:server:auflegen', false, 'alles')
                ohne = 0
            end
            Wait(1000)
        end
        funkloch = false
    end)
end

---------------------------------------------------------------------------
-- Videoanruf live: Die Oberfläche greift das fertige Spielbild ab (wie screenshot-basic) und schickt es per WebRTC
-- an den Partner. GTA berechnet nur ein Bild je Spieler, darum zwei Kameras:
--   rueck = dein normales Spielbild geht raus, du spielst normal weiter
--   front = GTA-Selfie-Ansicht (Handy-Kamera), dein Gesicht geht raus; solange ist das dein Bildschirm
---------------------------------------------------------------------------

local function videoAusSenden() lib.callback('ds_handy:server:video', false, function() end, false) end
local function selfieModus(an) Citizen.InvokeNative(0x2491A93618B7D838, an) end -- CELL_CAM_ACTIVATE_SELFIE_MODE

---Kamera des Videoanrufs setzen (nur bei offenem Handy, sonst aus)
videoKamera = function()
    local v = video
    local soll = v and offen and not kamera and v.kamera == 'front'
    if soll and not v.cellcam then
        CreateMobilePhone(0)
        CellCamActivate(true, true)
        selfieModus(true)
        propAus() -- im Selfie hält die Figur das Handy selbst (sonst doppelt)
        v.cellcam = true
    elseif not soll and v and v.cellcam then
        selfieModus(false)
        CellCamActivate(false, false)
        DestroyMobilePhone()
        v.cellcam = false
        haltung()
    end
    if v then SendNUIMessage({ aktion = 'videoSenden', an = offen and not kamera, kamera = v.kamera }) end
end

videoEnde = function()
    if not video then return end
    local v = video
    v.kamera = nil
    videoKamera()
    video = nil
    SendNUIMessage({ aktion = 'videoStop' })
    SendNUIMessage({ aktion = 'video', status = 'aus' })
end

local function videoStart(partner)
    if video and video.partner == partner then return end
    videoEnde()
    local v = { partner = partner, kamera = (Config.Telefon or {}).videoStart == 'rueck' and 'rueck' or 'front' }
    video = v
    SendNUIMessage({ aktion = 'video', status = 'verbinde' })
    CreateThread(function()
        local ice = lib.callback.await('ds_handy:server:videoIce', false)
        if video ~= v then return end
        -- Wer die kleinere Server-ID hat, baut die Verbindung auf (das Gegenüber antwortet)
        SendNUIMessage({ aktion = 'videoStart', ice = ice or {}, anrufer = cache.serverId < partner, fps = (Config.Telefon or {}).videoFps or 24 })
        videoKamera()
        while video == v do
            if (akku or 0) <= 0 or LocalPlayer.state.dead then
                videoAusSenden()
                videoEnde()
                break
            end
            if v.cellcam then HideHudAndRadarThisFrame() Wait(0) else Wait(500) end
        end
    end)
end

-- Oberfläche → Partner (Verbindungsdaten) bzw. Server (Notbetrieb: Einzelbilder)
RegisterNUICallback('rtc', function(d, cb)
    cb(1)
    if video and type(d) == 'table' then TriggerServerEvent('ds_handy:server:rtc', { typ = d.typ, daten = d.daten }) end
end)
RegisterNUICallback('videoBild', function(d, cb)
    cb(1)
    if video and offen and type(d.bild) == 'string' then TriggerLatentServerEvent('ds_handy:server:videoBild', 120000, d.bild) end
end)
RegisterNUICallback('kameraWechsel', function(_, cb)
    if video then
        video.kamera = video.kamera == 'front' and 'rueck' or 'front'
        videoKamera()
    end
    cb({ kamera = video and video.kamera })
end)
RegisterNetEvent('ds_handy:client:rtc', function(m) if video then SendNUIMessage({ aktion = 'rtc', typ = m.typ, daten = m.daten }) end end)
RegisterNetEvent('ds_handy:client:videoBild', function(b) if video then SendNUIMessage({ aktion = 'videoFremdbild', bild = b }) end end)

RegisterNetEvent('ds_handy:client:telefon', function(d)
    local alt = tel
    tel = { aktiv = d.aktiv, gehalten = d.gehalten, rein = d.rein, raus = d.raus }
    if tel.rein and (not alt.rein or alt.rein.id ~= tel.rein.id) and not tel.rein.anklopfen and not tel.rein.lautlos then
        TriggerServerEvent('ds_handy:server:klingeln', tel.rein.klingelton)
    end
    stummAbgleich()
    local partner = tel.aktiv and tel.aktiv.video and (tel.aktiv.teilnehmer or {})[1]
    if partner then videoStart(partner.src) else videoEnde() end
    if telefoniert() then funklochPruefen() end
    if haltungsModus() ~= letzteHaltung then haltung() end
    SendNUIMessage({ aktion = 'telefon', tel = d })
end)

-- Tastentöne der anderen im Gespräch
RegisterNetEvent('ds_handy:client:ton', function(z) SendNUIMessage({ aktion = 'ton', z = z }) end)

RegisterNetEvent('ds_handy:client:nachricht', function(n, stumm)
    SendNUIMessage({ aktion = 'nachricht', nachricht = n, stumm = stumm, offen = offen })
end)

-- Klingelton hörbar für alle in der Nähe (Lautstärke nach Entfernung)
local klingelnde = {}

RegisterNetEvent('ds_handy:client:klingeln', function(von, ton)
    klingelnde[von] = true
    SendNUIMessage({ aktion = 'klingeln', id = von, ton = ton, lautstaerke = 0 })
    CreateThread(function()
        local ende = GetGameTimer() + 35000
        while klingelnde[von] and GetGameTimer() < ende do
            local ply = GetPlayerFromServerId(von)
            local v = 0.0
            if von == cache.serverId then
                v = 1.0
            elseif ply ~= -1 then
                local d = #(GetEntityCoords(GetPlayerPed(ply)) - GetEntityCoords(cache.ped))
                v = math.max(0.0, 1.0 - d / 20.0) ^ 2
            end
            SendNUIMessage({ aktion = 'klingeln', id = von, ton = ton, lautstaerke = v })
            Wait(250)
        end
        klingelnde[von] = nil
        SendNUIMessage({ aktion = 'klingelnAus', id = von })
    end)
end)

RegisterNetEvent('ds_handy:client:klingelnAus', function(von) klingelnde[von] = nil end)

---------------------------------------------------------------------------
-- Brücke Oberfläche → Server (nur freigegebene Aufrufe)
---------------------------------------------------------------------------

local ERLAUBT = {
    einrichten = true, entsperren = true, aktualisieren = true, einstellung = true, codeAendern = true, simEntnehmen = true,
    kontakt = true, verlauf = true, senden = true, anrufen = true, annehmen = true, auflegen = true, notruf = true,
    halten = true, zusammenfuehren = true, stumm = true, lautsprecher = true, ton = true, video = true,
    datenpaket = true, aufladen = true, karteDaten = true,
    appLaden = true, appFertig = true, appLoeschen = true, appDaten = true, notizen = true, notiz = true, termine = true, termin = true, wecker = true,
    bankEmpfaenger = true, rechnungen = true, rechnungZahlen = true,
    mails = true, mailUngelesen = true, mailAktion = true, mailSenden = true,
    fotos = true, fotoBild = true, fotoVorschau = true, fotoLoeschen = true, fotoSichern = true, fotoSenden = true,
    orte = true, ortMerken = true, ortLoeschen = true,
    mailbox = true, mailboxListe = true, mailboxAktion = true, sperre = true, gruppeErstellen = true, gruppeAendern = true,
    -- Phase 3 (server/stadt.lua)
    medium = true, garage = true, garageOrten = true, arbeit = true,
    dienste = true, dienstStatus = true, dienstUebernehmen = true, dienstErledigt = true,
    taxi = true, taxiRufen = true, taxiStornieren = true,
    markt = true, marktAnzeige = true, marktLoeschen = true,
    birdy = true, birdyProfil = true, birdyPost = true, birdyLike = true, birdyLoeschen = true,
    news = true, newsSchreiben = true, newsLoeschen = true,
    -- Crew (server/crew.lua → ds_gangs)
    crew = true, crewAntrag = true, crewAntwort = true,
    -- Firmen (server/firmen.lua → ds_firmen)
    firmen = true, firmaProfil = true, firmaBewerben = true, firmaZurueckziehen = true, firmaApi = true,
}

RegisterNUICallback('server', function(d, cb)
    local name, args = d.name, d.args or {}
    if not ERLAUBT[name] then return cb({ false }) end
    local h = aktivesHandy()
    if name == 'einrichten' or name == 'entsperren' or name == 'simEntnehmen' then
        table.insert(args, 1, h and h.slot or -1)
    elseif name == 'notruf' then
        args[3] = strasse()
    elseif name == 'taxiRufen' then
        args[2] = strasse()
    end
    local res = table.pack(lib.callback.await('ds_handy:server:' .. name, false, table.unpack(args, 1, #args)))
    if name == 'simEntnehmen' and res[1] then
        SetTimeout(100, schliessen)
    elseif name == 'wecker' and res[1] then
        TriggerEvent('ds_handy:client:weckerSetzen', res[2], imei)
    elseif name == 'appLoeschen' and res[1] and args[1] == 'uhr' then
        TriggerEvent('ds_handy:client:weckerSetzen', {}, imei)
    end
    cb({ table.unpack(res, 1, res.n) })
end)

RegisterNUICallback('schliessen', function(_, cb) schliessen() cb(1) end)

RegisterNUICallback('tippen', function(d, cb)
    tippt = d.an == true
    if offen then SetNuiFocusKeepInput(not tippt) end
    cb(1)
end)

-- Karten-App: Position und Wegpunkt an die Oberfläche, solange die App offen ist
local karteAn, naviAn = false, false
RegisterNUICallback('navi', function(d, cb) naviAn = d.an == true cb(1) end)
RegisterNUICallback('karte', function(d, cb)
    cb(1)
    if d.an and not karteAn then
        karteAn = true
        CreateThread(function()
            while karteAn and (offen or naviAn) do -- Navigation läuft auch bei weggestecktem Handy weiter
                local c = GetEntityCoords(cache.ped)
                local blip = GetFirstBlipInfoId(8)
                local w = DoesBlipExist(blip) and GetBlipInfoIdCoord(blip) or nil
                SendNUIMessage({ aktion = 'karte', x = c.x, y = c.y, h = GetEntityHeading(cache.ped), wx = w and w.x, wy = w and w.y })
                Wait(500)
            end
            karteAn = false
        end)
    elseif not d.an then
        karteAn = false
    end
end)

RegisterNUICallback('wegpunkt', function(d, cb)
    cb(1)
    local x, y = tonumber(d.x), tonumber(d.y)
    if d.plz and GetResourceState('ds_karte') == 'started' then
        local m = exports.ds_karte:PlzMitte(d.plz)
        if m then x, y = m.x, m.y end
    end
    if x and y then SetNewWaypoint(x, y) end
end)

RegisterNUICallback('lampe', function(d, cb)
    lampe(d.an == true)
    cb(1)
end)

---------------------------------------------------------------------------
-- Kamera-App wie im Story-Modus: Vollbild-Sucher (iFruit-Oberfläche in der NUI), Selfie mit ↑.
-- Andere Spieler sehen die Figur das Handy hochhalten (Animation + Handy-Requisite, synchronisiert).
---------------------------------------------------------------------------

local function selfie(an) Citizen.InvokeNative(0x2491A93618B7D838, an) end -- CELL_CAM_ACTIVATE_SELFIE_MODE

-- Haltung beim Fotografieren für andere Spieler: erste vorhandene Animation nehmen
local FOTO_ANIMS = {
    { 'amb@world_human_tourist_mobile@male@base', 'base' }, -- Tourist fotografiert mit dem Handy
    { 'cellphone@', 'cellphone_photo_idle' },
    { 'cellphone@', 'cellphone_text_read_base' },
}
local MIMIK = { 'mood_normal_1', 'mood_happy_1', 'mood_angry_1', 'mood_stressed_1' }

local function fotoHaltung(an)
    if not an then
        for _, a in ipairs(FOTO_ANIMS) do StopAnimTask(cache.ped, a[1], a[2], 2.0) end
        return
    end
    for _, a in ipairs(FOTO_ANIMS) do
        if DoesAnimDictExist(a[1]) then
            local dict = lib.requestAnimDict(a[1])
            if GetAnimDuration(dict, a[2]) > 0 then
                TaskPlayAnim(cache.ped, dict, a[2], 3.0, 3.0, -1, 49, 0, false, false, false)
                RemoveAnimDict(dict)
                return
            end
            RemoveAnimDict(dict)
        end
    end
end

local function kameraUmschalten(selfieAn)
    kamera.selfie = selfieAn
    selfie(selfieAn)
    if selfieAn then
        -- Selfie: die Figur hält das Handy selbst (GTA-Selfie-Arm), eigene Requisite/Animation würden doppelt erscheinen
        fotoHaltung(false)
        propAus()
    else
        ClearFacialIdleAnimOverride(cache.ped)
        propAn()
        fotoHaltung(true)
    end
    SendNUIMessage({ aktion = 'kameraModus', an = true, selfie = selfieAn })
end

kameraEnde = function()
    if not kamera then return end
    kamera = nil
    LocalPlayer.state:set('ds_hudAus', false, false)
    selfie(false)
    CellCamActivate(false, false)
    DestroyMobilePhone()
    fotoHaltung(false)
    ClearFacialIdleAnimOverride(cache.ped)
    SendNUIMessage({ aktion = 'kameraModus', an = false })
    if offen then fokus(true) haltung() else propAus() end
end

local function fotoMachen()
    if kamera.blitz then return end
    kamera.blitz = true
    PlaySoundFrontend(-1, 'Camera_Shoot', 'Phone_Soundset_Franklin', true)
    SendNUIMessage({ aktion = 'kameraUI', sichtbar = false }) -- Sucher-Oberfläche nicht mit aufs Foto
    Wait(0) Wait(0)
    local ok, ergebnis = lib.callback.await('ds_handy:server:fotoAufnehmen', false, strasse())
    if not kamera then return end
    kamera.blitz = false
    SendNUIMessage({ aktion = 'kameraUI', sichtbar = true, blitz = ok == true })
    if ok then
        SendNUIMessage({ aktion = 'fotoNeu', id = ergebnis })
    elseif ergebnis then
        notify(ergebnis, 'error')
    end
end

local function kameraStart()
    if kamera or not offen then return end
    if video then return notify('Die Kamera ist gerade im Videoanruf.', 'error') end
    kamera = { selfie = false }
    LocalPlayer.state:set('ds_hudAus', true, false) -- qbx_hud (Override) blendet sich aus
    SetNuiFocus(false, false)
    CreateMobilePhone(0)
    CellCamActivate(true, true)
    kameraUmschalten(false)
    CreateThread(function()
        while kamera do
            HideHudAndRadarThisFrame()
            for _, c in ipairs({ 24, 25, 140, 141, 142, 257, 263, 37, 199, 200, 177, 157, 158, 160, 164 }) do DisableControlAction(0, c, true) end
            if IsControlJustPressed(0, 172) then -- Pfeil hoch: Selfie / Rückkamera
                kameraUmschalten(not kamera.selfie)
            elseif IsControlJustPressed(0, 176) or IsDisabledControlJustPressed(0, 24) then -- Enter / Linksklick
                CreateThread(fotoMachen)
            elseif IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 200) or gesperrt() or (akku or 0) <= 0 then
                kameraEnde()
            elseif kamera.selfie then
                -- Mimik beim Selfie: 1 neutral, 2 lächeln, 3 wütend, 4 gestresst
                for i, taste in ipairs({ 157, 158, 160, 164 }) do
                    if IsDisabledControlJustPressed(0, taste) then
                        SetFacialIdleAnimOverride(cache.ped, MIMIK[i], 0)
                        SendNUIMessage({ aktion = 'kameraMimik', index = i })
                    end
                end
            end
            Wait(0)
        end
    end)
end

RegisterNUICallback('kamera', function(_, cb) cb(1) kameraStart() end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if kamera then kameraEnde() end
    if video then videoEnde() end
    tel = {}
    stummAbgleich()
    if offen then SetNuiFocus(false, false) end
    propAus()
end)

RegisterNetEvent('qbx_core:client:playerLoggedOut', function()
    schliessen()
    if video then videoEnde() end
    tel = {}
    stummAbgleich()
    SendNUIMessage({ aktion = 'telefon', tel = {} })
    imei, akku, powerbankSlot, taschenlampe = nil, nil, nil, false
end)
