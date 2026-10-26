-- Funk (Client): Funkgerät-Oberfläche, Netz über die Funkmasten, Sendeposition für den Jedermannfunk,
-- Sperre bei Handschellen/Bewusstlosigkeit. Empfangseffekte: client/empfang.lua

local pma = exports['pma-voice']
local offen = false
local prop
local SPERRE = 1 << 4 -- eigenes Bit in pma-voice „disableRadio“

local function notify(msg, kind) lib.notify({ title = 'Funk', description = msg, type = kind or 'inform' }) end

---Ist das ein Behördenkanal (digital)?
function FunkDigital(nr) return nr and nr > 0 and nr <= Config.Geschuetzt end

---Empfang über die Funkmasten, 0–1 (gleiche Masten wie das Handy-Netz)
function FunkSignal()
    local ped = cache.ped
    if IsPedSwimmingUnderWater(ped) then return 0 end
    local c = GetEntityCoords(ped)
    local best = 0
    for _, m in ipairs(Funkmasten or {}) do
        local q = 1 - #(vec2(c.x, c.y) - vec2(m[1], m[2])) / m[3]
        if q > best then best = q end
    end
    if GetInteriorFromEntity(ped) ~= 0 then best = best - Config.Digital.innenAbzug end
    return math.max(0, math.min(1, best))
end

local function rund(v) return math.floor(v * 100 + 0.5) / 100 end

-- Eigenes Netz und „drinnen“ für die anderen Funkteilnehmer bereitstellen
CreateThread(function()
    local letzterS, letzterI
    while true do
        local s = rund(FunkSignal())
        local innen = GetInteriorFromEntity(cache.ped) ~= 0 or IsPedSwimmingUnderWater(cache.ped)
        if not letzterS or math.abs(s - letzterS) >= 0.03 then LocalPlayer.state:set('funkSignal', s, true) letzterS = s end
        if innen ~= letzterI then LocalPlayer.state:set('funkInnen', innen, true) letzterI = innen end
        Wait(2000)
    end
end)

-- Beim Senden die eigene Position mitteilen (Jedermannfunk: Reichweite Gerät zu Gerät)
local sendet = false
AddEventHandler('pma-voice:radioActive', function(an)
    sendet = an
    SendNUIMessage({ aktion = 'tx', an = an, kanal = LocalPlayer.state.radioChannel or 0, geschuetzt = Config.Geschuetzt })
    if not an then return end
    local nr = LocalPlayer.state.radioChannel or 0
    if FunkDigital(nr) and FunkSignal() < Config.Digital.abgehackt then
        SendNUIMessage({ aktion = 'keinNetz' })
    end
    CreateThread(function()
        while sendet do
            local c = GetEntityCoords(cache.ped)
            LocalPlayer.state:set('funkPos', { x = rund(c.x), y = rund(c.y), z = rund(c.z) }, true)
            Wait(1000)
        end
    end)
end)

-- Gefesselt oder bewusstlos: kein Funk
CreateThread(function()
    local gesperrt = false
    while true do
        local soll = LocalPlayer.state.ds_cuffed == true or LocalPlayer.state.dead == true
        if soll ~= gesperrt then
            gesperrt = soll
            if soll then pma:addRadioDisableBit(SPERRE) else pma:removeRadioDisableBit(SPERRE) end
        end
        Wait(500)
    end
end)

---------------------------------------------------------------------------
-- Funkgerät (Oberfläche)
---------------------------------------------------------------------------

local function propAn()
    if prop and DoesEntityExist(prop) then return end
    local model = lib.requestModel(`prop_cs_hand_radio`)
    prop = CreateObject(model, 0.0, 0.0, 0.0, true, true, false)
    AttachEntityToEntity(prop, cache.ped, GetPedBoneIndex(cache.ped, 28422), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(model)
    if not cache.vehicle then
        lib.requestAnimDict('cellphone@')
        TaskPlayAnim(cache.ped, 'cellphone@', 'cellphone_text_read_base', 3.0, 3.0, -1, 49, 0, false, false, false)
    end
end

local function propAus()
    if prop and DoesEntityExist(prop) then DeleteEntity(prop) end
    prop = nil
    StopAnimTask(cache.ped, 'cellphone@', 'cellphone_text_read_base', 1.0)
end

local function zustand()
    local nr = LocalPlayer.state.radioChannel or 0
    return { signal = FunkSignal(), kanal = nr, digital = FunkDigital(nr), lautstaerke = LocalPlayer.state.radio or GetConvarInt('voice_defaultRadioVolume', 60) }
end

local function schliessen()
    if not offen then return end
    offen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ aktion = 'schliessen' })
    propAus()
end

local function oeffnen()
    if offen then return schliessen() end
    if LocalPlayer.state.ds_cuffed or LocalPlayer.state.dead then return end
    local d = lib.callback.await('ds_funk:server:daten', false)
    if not d then return end
    if not d.hatGeraet then return notify('Du hast kein Funkgerät dabei.', 'error') end
    offen = true
    d.zustand = zustand()
    SetNuiFocus(true, true)
    SendNUIMessage({ aktion = 'oeffnen', daten = d })
    propAn()
    CreateThread(function()
        while offen do
            Wait(1000)
            if not offen then break end
            if LocalPlayer.state.ds_cuffed or LocalPlayer.state.dead then schliessen() break end
            SendNUIMessage({ aktion = 'zustand', zustand = zustand() })
        end
    end)
end

exports('benutzen', function() oeffnen() end) -- ox_inventory: Item benutzen
RegisterCommand('funk', oeffnen, false)
RegisterKeyMapping('funk', 'Funkgerät öffnen', 'keyboard', Config.Taste)

RegisterNUICallback('schliessen', function(_, cb) schliessen() cb(true) end)

RegisterNUICallback('kanal', function(data, cb)
    local ok, info = lib.callback.await('ds_funk:server:kanal', false, tonumber(data.nr))
    cb({ ok = ok, info = info, zustand = zustand() })
end)

RegisterNUICallback('aus', function(_, cb)
    lib.callback.await('ds_funk:server:aus', false)
    cb({ ok = true, zustand = zustand() })
end)

RegisterNUICallback('lautstaerke', function(data, cb)
    local v = math.max(0, math.min(100, math.floor(tonumber(data.wert) or 60)))
    pma:setRadioVolume(v)
    cb({ ok = true })
end)

RegisterNUICallback('status', function(data, cb)
    cb({ ok = lib.callback.await('ds_funk:server:status', false, tonumber(data.nr)) == true })
end)

RegisterNUICallback('notruf', function(_, cb)
    local strasse = GetResourceState('ds_karte') == 'started' and exports.ds_karte:Adresse().kurz or ''
    TriggerServerEvent('ds_funk:server:notruf', strasse)
    PlaySoundFrontend(-1, 'TIMER_STOP', 'HUD_MINI_GAME_SOUNDSET', true)
    cb({ ok = true })
end)

RegisterNUICallback('teilnehmer', function(_, cb)
    cb({ liste = lib.callback.await('ds_funk:server:teilnehmer', false) or {} })
end)

RegisterNetEvent('ds_funk:client:akku', function(akku, laden)
    SendNUIMessage({ aktion = 'akku', akku = akku, laden = laden })
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if offen then SetNuiFocus(false, false) end
    propAus()
    pma:removeRadioDisableBit(SPERRE)
end)
