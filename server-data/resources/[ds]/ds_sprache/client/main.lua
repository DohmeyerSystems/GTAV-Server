-- Sprache (Client, Sprecher-Seite): Reichweite und Klang der eigenen Stimme je nach Zustand.
--   stumm     – bewusstlos oder unter Wasser
--   geknebelt – nur gedämpftes Murmeln direkt daneben
--   laut      – Megafon im Einsatzfahrzeug oder Bühnen-Mikrofon (Taste halten)
-- Der Klang läuft über pma-voice: Spieler-State „submix“ wird bei allen Zuhörern angewendet.

local pma = exports['pma-voice']
SUBMIX = {} -- [Name] = lokale Submix-ID (auch für client/hoeren.lua)

local function notify(msg, kind) lib.notify({ title = 'Sprache', description = msg, type = kind or 'inform' }) end

---Funkfilter-Submix als Klangfarbe (FiveM bietet nur diesen Effekt): Bandpass + Verzerrung
local function submix(name, p)
    local id = CreateAudioSubmix(name)
    SetAudioSubmixEffectRadioFx(id, 0)
    SetAudioSubmixEffectParamInt(id, 0, GetHashKey('default'), 1)
    for k, v in pairs(p) do SetAudioSubmixEffectParamFloat(id, 0, GetHashKey(k), v) end
    SetAudioSubmixOutputVolumes(id, 0, 1.0, 1.0, 0.0, 0.0, 1.0, 1.0)
    AddAudioSubmixOutput(id, 0)
    SUBMIX[name] = id
    return id
end

submix('ds_megafon', { freq_low = 450.0, freq_hi = 3800.0, rm_mod_freq = 0.0, rm_mix = 0.12, fudge = 0.8, o_freq_lo = 300.0, o_freq_hi = 5000.0 })
submix('ds_knebel', { freq_low = 120.0, freq_hi = 650.0, rm_mod_freq = 0.0, rm_mix = 0.0, fudge = 0.0, o_freq_lo = 80.0, o_freq_hi = 700.0 })
submix('ds_gedaempft', { freq_low = 60.0, freq_hi = 900.0, rm_mod_freq = 0.0, rm_mix = 0.0, fudge = 0.0, o_freq_lo = 40.0, o_freq_hi = 1000.0 })

-- bei pma-voice anmelden, damit der Spieler-State „submix“ diese Namen kennt
local function anmelden()
    for _, name in ipairs({ 'ds_megafon', 'ds_knebel' }) do
        pma:registerCustomSubmix(function() return { name, SUBMIX[name] } end)
    end
end
anmelden()
AddEventHandler('pma-voice:registerCustomSubmixes', anmelden) -- pma-voice wurde neu gestartet

---------------------------------------------------------------------------
-- Megafon / Bühnen-Mikrofon
---------------------------------------------------------------------------

local gedrueckt = false
RegisterCommand('+ds_sprache_laut', function() gedrueckt = true end, false)
RegisterCommand('-ds_sprache_laut', function() gedrueckt = false end, false)
RegisterKeyMapping('+ds_sprache_laut', 'Megafon (Einsatzfahrzeug) / Bühnen-Mikrofon (halten)', 'keyboard', Config.Taste)

local function megafonFahrzeug()
    local veh = cache.vehicle
    if not veh or not Config.Megafon.klassen[GetVehicleClass(veh)] then return nil end
    local seat = cache.seat
    if seat ~= -1 and seat ~= 0 then return nil end
    return Config.Megafon.reichweite
end

local function buehneHier()
    local c = GetEntityCoords(cache.ped)
    for _, b in ipairs(GlobalState.ds_buehnen or {}) do
        if #(c - vec3(b.x, b.y, b.z)) <= (b.radius or Config.Buehne.radius) then return b end
    end
end

-- Hinweis auf der Bühne
CreateThread(function()
    local gezeigt = false
    while true do
        local b = not cache.vehicle and buehneHier()
        local soll = b and not gedrueckt
        if soll and not gezeigt then
            lib.showTextUI('[Bild↓] Ins Mikrofon sprechen (halten)', { icon = 'microphone', position = 'bottom-center' })
            gezeigt = true
        elseif not soll and gezeigt then
            local offen, txt = lib.isTextUIOpen()
            if offen and txt and txt:find('Mikrofon') then lib.hideTextUI() end
            gezeigt = false
        end
        Wait(b and 200 or 1000)
    end
end)

---------------------------------------------------------------------------
-- Zustand der eigenen Stimme
---------------------------------------------------------------------------

local aktuell = 'normal'
local function setzen(modus, reichweite, klang)
    if modus == aktuell then return end
    local laut = function(m) return m == 'megafon' or m == 'mikrofon' end
    if laut(modus) ~= laut(aktuell) then SendNUIMessage({ laut = laut(modus), klang = Config.Megafon.klang }) end
    aktuell = modus
    -- Modus zuerst setzen: client/kreis.lua liest ihn, wenn sich die Reichweite ändert
    LocalPlayer.state:set('ds_sprache', modus ~= 'normal' and modus or nil, true)
    LocalPlayer.state:set('submix', klang or nil, true)
    if reichweite then pma:overrideProximityRange(reichweite + 0.0, true) else pma:clearProximityOverride() end
end

CreateThread(function()
    while true do
        local st = LocalPlayer.state
        if st.dead == true or IsPedSwimmingUnderWater(cache.ped) then
            setzen('stumm', Config.Stumm.reichweite)
        elseif st.ds_geknebelt then
            setzen('geknebelt', Config.Knebel.reichweite, 'ds_knebel')
        elseif gedrueckt and (megafonFahrzeug() or (not cache.vehicle and buehneHier())) then
            local b = not cache.vehicle and buehneHier()
            setzen(b and 'mikrofon' or 'megafon', b and (b.reichweite or Config.Buehne.reichweite) or megafonFahrzeug(), 'ds_megafon')
        else
            setzen('normal')
        end
        Wait(150)
    end
end)

AddStateBagChangeHandler('ds_geknebelt', ('player:%s'):format(cache.serverId), function(_, _, wert)
    notify(wert and 'Du bist geknebelt – du kannst nur noch murmeln.' or 'Der Knebel ist ab.', wert and 'error' or 'success')
end)

---------------------------------------------------------------------------
-- Knebel (ox_target an gefesselten Personen)
---------------------------------------------------------------------------

local function stateOf(ped) return Player(GetPlayerServerId(NetworkGetPlayerIndexFromPed(ped))).state end

exports.ox_target:addGlobalPlayer({
    { name = 'ds_sprache_knebel', icon = 'fa-solid fa-comment-slash', label = 'Knebeln', distance = 1.5,
      canInteract = function(e) local s = stateOf(e) return s.ds_cuffed == true and not s.ds_geknebelt end,
      onSelect = function(d)
          if not lib.progressBar({ duration = 2500, label = 'Knebeln …', canCancel = true, disable = { move = true, combat = true } }) then return end
          local ok, msg = lib.callback.await('ds_sprache:server:knebel', false, GetPlayerServerId(NetworkGetPlayerIndexFromPed(d.entity)), true)
          if not ok then notify(msg or 'Nicht möglich.', 'error') end
      end },
    { name = 'ds_sprache_knebel_ab', icon = 'fa-solid fa-comment', label = 'Knebel abnehmen', distance = 1.5,
      canInteract = function(e) return stateOf(e).ds_geknebelt == true end,
      onSelect = function(d)
          lib.callback.await('ds_sprache:server:knebel', false, GetPlayerServerId(NetworkGetPlayerIndexFromPed(d.entity)), false)
      end },
})

---------------------------------------------------------------------------
-- Team: Bühnen-Mikrofone (/buehne)
---------------------------------------------------------------------------

local function buehnenMenue()
    local c = GetEntityCoords(cache.ped)
    local opts = {
        { title = 'Mikrofon hier aufstellen', description = 'Dort, wo man beim Sprechen steht (Rednerpult, Bühnenmitte).', icon = 'plus', onSelect = function()
            local r = lib.inputDialog('Bühnen-Mikrofon', {
                { type = 'input', label = 'Name', placeholder = 'z. B. Rathaus Rednerpult', required = true, max = 40 },
                { type = 'number', label = 'Reichweite (Meter)', default = Config.Buehne.reichweite, min = 10, max = 120 },
                { type = 'number', label = 'Stehbereich (Meter)', default = Config.Buehne.radius, min = 1, max = 10, precision = 1, step = 0.5 },
            })
            if not r then return buehnenMenue() end
            local ok, msg = lib.callback.await('ds_sprache:server:buehne', false, 'neu', nil, { name = r[1], reichweite = r[2], radius = r[3] })
            notify(msg or (ok and 'Gespeichert.' or 'Nicht möglich.'), ok and 'success' or 'error')
            Wait(300)
            buehnenMenue()
        end },
    }
    for i, b in ipairs(GlobalState.ds_buehnen or {}) do
        opts[#opts + 1] = { title = b.name, description = ('%.0f m entfernt · Reichweite %d m · Stehbereich %.1f m'):format(#(c - vec3(b.x, b.y, b.z)), b.reichweite, b.radius),
            icon = 'microphone', arrow = true, onSelect = function()
                lib.registerContext({ id = 'ds_sprache_buehne', title = b.name, menu = 'ds_sprache_buehnen', options = {
                    { title = 'Hinteleportieren', icon = 'person-walking-arrow-right', onSelect = function() SetEntityCoords(cache.ped, b.x, b.y, b.z - 0.9, false, false, false, false) end },
                    { title = 'Löschen', icon = 'trash', iconColor = '#ff6b78', onSelect = function()
                        if lib.alertDialog({ header = 'Mikrofon löschen?', content = b.name, centered = true, cancel = true }) ~= 'confirm' then return buehnenMenue() end
                        lib.callback.await('ds_sprache:server:buehne', false, 'loeschen', i)
                        Wait(300)
                        buehnenMenue()
                    end },
                } })
                lib.showContext('ds_sprache_buehne')
            end }
    end
    lib.registerContext({ id = 'ds_sprache_buehnen', title = 'Bühnen-Mikrofone', options = opts })
    lib.showContext('ds_sprache_buehnen')
end
RegisterNetEvent('ds_sprache:client:buehnen', buehnenMenue)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if aktuell ~= 'normal' then pma:clearProximityOverride() end
    SendNUIMessage({ laut = false })
    LocalPlayer.state:set('submix', nil, true)
    LocalPlayer.state:set('ds_sprache', nil, true)
end)
