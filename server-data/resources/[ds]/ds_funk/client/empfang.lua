-- Funk (Client): Empfangsqualität je Sprecher.
-- Behördenkanäle (digital): Verbindung = schwächeres Netz von Sender und Empfänger → klar, abgehackt oder nichts.
-- Jedermannfunk (analog): Entfernung Gerät zu Gerät → klar, Rauschen, stark gestört oder nichts.
-- pma-voice setzt beim Sprechen Lautstärke und Funkfilter; wir passen sie danach je Sprecher an.

local aktiv = {}      -- [serverId] = true, solange jemand auf meinem Kanal spricht
local gesetzt = {}    -- [serverId] = { vol, stark } zuletzt gesetzt (nur bei Änderung neu setzen)
local D, A = Config.Digital, Config.Analog

-- Stärker verzerrter Funkfilter für schlechten Empfang
local starkId = CreateAudioSubmix('ds_funk_stark')
SetAudioSubmixEffectRadioFx(starkId, 0)
SetAudioSubmixEffectParamInt(starkId, 0, GetHashKey('default'), 1)
SetAudioSubmixEffectParamFloat(starkId, 0, GetHashKey('freq_low'), 700.0)
SetAudioSubmixEffectParamFloat(starkId, 0, GetHashKey('freq_hi'), 2300.0)
SetAudioSubmixEffectParamFloat(starkId, 0, GetHashKey('rm_mod_freq'), 0.0)
SetAudioSubmixEffectParamFloat(starkId, 0, GetHashKey('rm_mix'), 0.45)
SetAudioSubmixEffectParamFloat(starkId, 0, GetHashKey('o_freq_lo'), 600.0)
SetAudioSubmixEffectParamFloat(starkId, 0, GetHashKey('o_freq_hi'), 2600.0)
SetAudioSubmixOutputVolumes(starkId, 0, 1.0, 0.25, 0.0, 0.0, 1.0, 1.0)
AddAudioSubmixOutput(starkId, 0)

local function basis() return (LocalPlayer.state.radio or GetConvarInt('voice_defaultRadioVolume', 60)) / 100 end

---Verbindungsqualität 0–1 zu einem Sprecher
local function qualitaet(src, digital)
    local st = Player(src).state
    if digital then
        return math.min(LocalPlayer.state.funkSignal or FunkSignal(), st.funkSignal or 1)
    end
    if IsPedSwimmingUnderWater(cache.ped) then return 0 end
    local p = st.funkPos
    if not p then return 1 end
    local q = 1 - #(GetEntityCoords(cache.ped) - vec3(p.x, p.y, p.z)) / A.reichweite
    if GetInteriorFromEntity(cache.ped) ~= 0 then q = q - A.innenAbzug end
    if st.funkInnen then q = q - A.innenAbzug end
    return math.max(0, q)
end

---Lautstärke, Filter und Rauschpegel für eine Qualität
local function wirkung(q, digital)
    local b = basis()
    if digital then
        if q >= D.klar then return b, false, 0 end
        if q >= D.abgehackt then return (math.random() < 0.6) and b or 0.0, false, 0 end -- abgehackt
        return 0.0, false, 0
    end
    if q >= A.klar then return b, false, 0.06 end
    if q >= A.rauschen then return b * 0.85, false, 0.12 + (A.klar - q) / (A.klar - A.rauschen) * 0.35 end
    if q >= A.weg then return b * 0.55, true, 0.65 end
    return 0.0, false, 0.4 -- nur noch Rauschen
end

local function anwenden(src, vol, stark)
    local g = gesetzt[src]
    if g and g.vol == vol and g.stark == stark then return end
    gesetzt[src] = { vol = vol, stark = stark }
    MumbleSetVolumeOverrideByServerId(src, vol)
    if stark then MumbleSetSubmixForServerId(src, starkId) end
end

local laeuft = false
local function schleife()
    if laeuft then return end
    laeuft = true
    CreateThread(function()
        local pegelAlt = -1
        while next(aktiv) do
            local nr = LocalPlayer.state.radioChannel or 0
            local digital = FunkDigital(nr)
            local pegel, rx = 0, {}
            local hier = GetEntityCoords(cache.ped)
            for src in pairs(aktiv) do
                local ped = GetPlayerPed(GetPlayerFromServerId(src))
                -- Wer direkt neben mir steht, ist ohnehin über die Nähe zu hören (pma-voice lässt die ebenfalls in Ruhe)
                if ped == 0 or #(hier - GetEntityCoords(ped)) > 4.0 then
                    local q = qualitaet(src, digital)
                    local vol, stark, rauschen = wirkung(q, digital)
                    anwenden(src, vol, stark)
                    if rauschen > pegel then pegel = rauschen end
                    if digital and q >= D.abgehackt then rx[#rx + 1] = Player(src).state.funkName or ('#' .. src) end
                end
            end
            if math.abs(pegel - pegelAlt) >= 0.04 then
                SendNUIMessage({ aktion = 'rauschen', pegel = pegel })
                pegelAlt = pegel
            end
            SendNUIMessage({ aktion = 'rx', namen = rx, kanal = nr, geschuetzt = Config.Geschuetzt })
            Wait(digital and 140 or 250)
        end
        SendNUIMessage({ aktion = 'rauschen', pegel = 0 })
        SendNUIMessage({ aktion = 'rx', namen = {} })
        laeuft = false
    end)
end

RegisterNetEvent('pma-voice:setTalkingOnRadio', function(src, an)
    if src == cache.serverId then return end
    if an then
        aktiv[src] = true
        gesetzt[src] = nil
        SetTimeout(30, schleife) -- nach pma-voice (setzt Lautstärke/Filter beim Start selbst)
    else
        aktiv[src] = nil
        gesetzt[src] = nil
        if not FunkDigital(LocalPlayer.state.radioChannel or 0) then SendNUIMessage({ aktion = 'rauschschwanz' }) end -- Rauschen beim Loslassen (analog)
    end
end)
