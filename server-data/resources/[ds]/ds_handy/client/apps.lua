-- Apps: Wecker (klingelt auch bei geschlossenem Handy), Mitteilungen der Apps, Wetterdaten für die Wetter-App

local wecker = {}      -- Wecker des aktiven Geräts
local weckerImei
local klingelt         -- { name, zeit } solange der Wecker läutet
local zuletzt = {}     -- [index] = 'Tag:h:m' (jede Weckzeit nur einmal je Spielminute)

local function eingeloggt() return LocalPlayer.state.isLoggedIn end

local function laden()
    local liste, imei = lib.callback.await('ds_handy:server:weckerListe', false, weckerImei)
    wecker, weckerImei = type(liste) == 'table' and liste or {}, imei or weckerImei
end

-- Vom Öffnen (client/main.lua) und nach dem Speichern in der Uhr-App
AddEventHandler('ds_handy:client:weckerSetzen', function(liste, imei)
    wecker = type(liste) == 'table' and liste or {}
    if imei then weckerImei = imei end
end)

RegisterNetEvent('qbx_core:client:playerLoaded', function() SetTimeout(5000, laden) end)
RegisterNetEvent('qbx_core:client:playerLoggedOut', function() wecker, weckerImei, klingelt = {}, nil, nil end)
CreateThread(function()
    while not eingeloggt() do Wait(1000) end
    laden()
end)

local function stoppen()
    if not klingelt then return end
    klingelt = nil
    TriggerServerEvent('ds_handy:server:weckerAus')
    SendNUIMessage({ aktion = 'weckerAus' })
end
RegisterNUICallback('weckerStopp', function(_, cb) stoppen() cb(1) end)

---Handy mit Akku im Inventar?
local function handyAn()
    for _, h in pairs(exports.ox_inventory:Search('slots', Config.GeraetItem) or {}) do
        if h.metadata and (not weckerImei or h.metadata.imei == weckerImei) then return (h.metadata.akku or 100) > 0 end
    end
    return false
end

-- Spieluhr prüfen (1 Spielminute = 2 s)
CreateThread(function()
    while true do
        Wait(1000)
        if #wecker > 0 and eingeloggt() then
            local h, m, tag = GetClockHours(), GetClockMinutes(), GetClockDayOfMonth()
            for i, w in ipairs(wecker) do
                local schluessel = ('%d:%d:%d'):format(tag, h, m)
                if w.an and w.h == h and w.m == m and zuletzt[i] ~= schluessel then
                    zuletzt[i] = schluessel
                    if handyAn() and not klingelt then
                        klingelt = { name = w.name, zeit = ('%02d:%02d'):format(h, m) }
                        TriggerServerEvent('ds_handy:server:weckerKlingeln')
                        SendNUIMessage({ aktion = 'wecker', name = w.name, zeit = klingelt.zeit })
                        SetTimeout(35000, function() if klingelt and klingelt.zeit == ('%02d:%02d'):format(h, m) then stoppen() end end)
                        if not w.taeglich then
                            w.an = false
                            TriggerServerEvent('ds_handy:server:weckerErledigt', weckerImei, i)
                        end
                    end
                end
            end
        end
    end
end)

-- Mitteilungen der Apps (z. B. Kalender-Erinnerung)
RegisterNetEvent('ds_handy:client:mitteilung', function(m)
    SendNUIMessage({ aktion = 'appMitteilung', mitteilung = m })
end)

-- Wetter-App: aktuelles Wetter (Renewed-Weathersync) und Vorhersage
RegisterNUICallback('wetter', function(_, cb)
    local w = GlobalState.weather or {}
    cb({
        wetter = w.weather or 'CLEAR', wind = w.windSpeed or 0, vorhersage = GlobalState.ds_wettervorhersage or {},
        h = GetClockHours(), m = GetClockMinutes(), monat = GetClockMonth(), ort = GetResourceState('ds_karte') == 'started' and exports.ds_karte:Adresse().kurz or nil,
    })
end)

-- Banking-App: Konten laden und überweisen über Renewed-Banking (vorher Netz/Daten über ds_handy prüfen)
RegisterNUICallback('bank', function(d, cb)
    local ok, fehler = lib.callback.await('ds_handy:server:appDaten', false, 'banking')
    if not ok then return cb({ ok = false, fehler = fehler }) end
    if GetResourceState('Renewed-Banking') ~= 'started' then return cb({ ok = false, fehler = 'Bank nicht erreichbar.' }) end
    if d.art == 'ueberweisen' then
        local betrag = math.floor(tonumber(d.betrag) or 0)
        if betrag < 1 then return cb({ ok = false, fehler = 'Bitte einen Betrag eingeben.' }) end
        local an = type(d.an) == 'string' and d.an:gsub('%s+', '') or ''
        if an:match('^%w+$') and an:find('%d') then an = an:upper() end -- Bürger-ID groß, Kontonamen (z. B. police) unverändert
        local konten = lib.callback.await('Renewed-Banking:server:transfer', false, {
            fromAccount = tostring(d.von or ''), amount = betrag, stateid = an,
            comment = type(d.zweck) == 'string' and d.zweck:sub(1, 120) or '',
        })
        if not konten then return cb({ ok = false, fehler = 'Überweisung nicht möglich (Kontostand, Empfänger oder Konto prüfen).' }) end
        return cb({ ok = true, konten = konten })
    end
    cb({ ok = true, konten = lib.callback.await('renewed-banking:server:initalizeBanking', false) or {} })
end)

-- Arbeit-App: Laufbahn und Bewerbungen kommen aus ds_karriere (Datenverbrauch über ds_handy)
RegisterNUICallback('karriere', function(d, cb)
    if GetResourceState('ds_karriere') ~= 'started' then return cb({ ok = false }) end
    if d.art == 'bewerben' then
        local ok, msg = lib.callback.await('ds_karriere:server:bewerben', false, tostring(d.job or ''), tostring(d.text or ''))
        return cb({ ok = ok == true, msg = msg })
    elseif d.art == 'zurueckziehen' then
        return cb({ ok = lib.callback.await('ds_karriere:server:zurueckziehen', false, tonumber(d.id)) == true })
    end
    cb({ ok = true, daten = lib.callback.await('ds_karriere:server:daten', false) })
end)

-- Taxi-App: ohne Fahrer im Dienst ein NPC-Taxi von Downtown Cab Co. (ds_nahverkehr) rufen
RegisterNUICallback('npcTaxi', function(_, cb)
    if GetResourceState('ds_nahverkehr') ~= 'started' then return cb({ ok = false, fehler = 'Kein Taxiunternehmen erreichbar.' }) end
    local ok, fehler = lib.callback.await('ds_nahverkehr:server:available', false, 'taxi')
    if not ok then return cb({ ok = false, fehler = fehler }) end
    cb({ ok = true })
    ExecuteCommand('taxi')
end)
