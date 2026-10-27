-- Dienst-Tablet (Client): öffnen mit F4, Tablet in der Hand, Brücken zu ds_billing / ds_vehicleshop / ds_immobilien, Taxameter

local offen = false
local prop
local function notify(msg, kind) lib.notify({ title = 'Dienst-Tablet', description = msg, type = kind or 'inform' }) end
local function job() local pd = exports.qbx_core:GetPlayerData() return pd and pd.job end
local function meinModul() local j = job() return j and Config.Jobs[j.name] end

local function animStart()
    local ped = cache.ped
    local ok = pcall(lib.requestAnimDict, 'amb@code_human_in_bus_passenger_idles@female@tablet@base', 2000)
    if ok then TaskPlayAnim(ped, 'amb@code_human_in_bus_passenger_idles@female@tablet@base', 'base', 3.0, 3.0, -1, 49, 0, false, false, false) end
    local hash = `prop_cs_tablet`
    if pcall(lib.requestModel, hash, 2000) then
        prop = CreateObject(hash, 0.0, 0.0, 0.0, true, true, false)
        AttachEntityToEntity(prop, ped, GetPedBoneIndex(ped, 60309), 0.03, 0.002, -0.0, 10.0, 160.0, 0.0, true, false, false, false, 2, true)
        SetModelAsNoLongerNeeded(hash)
    end
end

local function animStop()
    if prop and DoesEntityExist(prop) then DeleteEntity(prop) end
    prop = nil
    StopAnimTask(cache.ped, 'amb@code_human_in_bus_passenger_idles@female@tablet@base', 'base', 2.0)
end

local function schliessen()
    if not offen then return end
    offen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ aktion = 'schliessen' })
    animStop()
end

---Gehört der Spieler zu einer Spielerfirma (ds_firmen)? Dann gibt es das Firmen-Tablet
local function firmenMitglied()
    if GetResourceState('ds_firmen') ~= 'started' then return false end
    local ok, m = pcall(function() return exports.ds_firmen:Meine() end)
    return ok and m ~= nil and m.firmen ~= nil and #m.firmen > 0
end

local function firmaOeffnen() pcall(function() exports.ds_firmen:Oeffnen({}) end) end

local function oeffnen()
    if offen or IsPauseMenuActive() or LocalPlayer.state.dead then return end
    if not meinModul() then
        -- Kein Job-Modul: Firmen-Tablet (ds_firmen, Teilfunktionen; volle Verwaltung am Büro-PC)
        if firmenMitglied() then firmaOeffnen() end
        return
    end
    offen = true
    SetNuiFocus(true, true)
    SendNUIMessage({ aktion = 'oeffnen', firma = firmenMitglied() })
    if not cache.vehicle then animStart() end
end

lib.addKeybind({
    name = 'ds_diensttablet', description = 'Dienst-Tablet (Job-Module und Firmen-Tablet)', defaultKey = Config.Taste,
    onPressed = function() if offen then schliessen() else oeffnen() end end,
})
RegisterCommand('diensttablet', function() oeffnen() end, false)

RegisterNUICallback('schliessen', function(_, cb) schliessen() cb(1) end)

-- Wechsel zum Firmen-Tablet (Spielerfirma)
RegisterNUICallback('firma', function(_, cb)
    cb(1)
    schliessen()
    SetTimeout(150, firmaOeffnen)
end)

-- Server-Callbacks des Tablets (Whitelist)
local ERLAUBT = {
    start = true, dienst = true, status = true, brett = true, personen = true, einsaetze = true, einsatz = true, patientSuche = true, akte = true, akteEintrag = true, akteBearbeiten = true, akteVerlauf = true,
    untersuchen = true, fahrten = true, fahrtAktion = true, katalog = true, verkaeufe = true,
}
RegisterNUICallback('call', function(d, cb)
    if not ERLAUBT[d.name] then return cb({ false }) end
    local args = type(d.args) == 'table' and d.args or {}
    cb({ lib.callback.await('ds_dt:server:' .. d.name, false, table.unpack(args, 1, #args)) })
end)

---Spieler in der Nähe (Server-IDs) bzw. Mitfahrer im eigenen Fahrzeug
local function naheIds(radius)
    local l = {}
    for _, p in ipairs(lib.getNearbyPlayers(GetEntityCoords(cache.ped), radius, false)) do l[#l + 1] = GetPlayerServerId(p.id) end
    return l
end
local function mitfahrerIds()
    local l, veh = {}, cache.vehicle
    if not veh then return l end
    for seat = -1, GetVehicleMaxNumberOfPassengers(veh) - 1 do
        local ped = GetPedInVehicleSeat(veh, seat)
        if ped ~= 0 and ped ~= cache.ped and IsPedAPlayer(ped) then l[#l + 1] = GetPlayerServerId(NetworkGetPlayerIndexFromPed(ped)) end
    end
    return l
end

RegisterNUICallback('naehe', function(d, cb)
    local ids = d.mitfahrer and mitfahrerIds() or naheIds(tonumber(d.radius) or 6.0)
    local ok, l = lib.callback.await('ds_dt:server:personen', false, ids)
    cb(ok and l or {})
end)

RegisterNUICallback('wegpunkt', function(d, cb)
    cb(1)
    if tonumber(d.x) and tonumber(d.y) then
        SetNewWaypoint(tonumber(d.x) + 0.0, tonumber(d.y) + 0.0)
        notify('Wegpunkt gesetzt.', 'success')
    end
end)

-- Rechnungen (ds_billing)
RegisterNUICallback('rechnung', function(d, cb)
    if GetResourceState('ds_billing') ~= 'started' then return cb({ ok = false, msg = 'Rechnungen nicht verfügbar.' }) end
    if d.art == 'neu' then
        local ok, msg = lib.callback.await('ds_billing:server:create', false, tonumber(d.an), { amount = math.floor(tonumber(d.betrag) or 0), reason = tostring(d.grund or '') })
        return cb({ ok = ok == true, msg = msg })
    elseif d.art == 'storno' then
        return cb({ ok = lib.callback.await('ds_billing:server:cancel', false, tonumber(d.id)) == true })
    end
    local liste, ich, chef = lib.callback.await('ds_billing:server:getIssued', false)
    cb({ ok = true, liste = liste or {}, ich = ich, chef = chef })
end)

-- Autohaus: Verkauf an Kunden (Angebot erscheint beim Kunden)
RegisterNUICallback('verkaufen', function(d, cb)
    if GetResourceState('ds_vehicleshop') ~= 'started' then return cb({ ok = false, msg = 'Autohaus nicht verfügbar.' }) end
    local ok, msg = lib.callback.await('ds_vehicleshop:server:dealerSell', false, tonumber(d.an), tostring(d.model or ''), math.floor(tonumber(d.rabatt) or 0))
    cb({ ok = ok == true, msg = msg })
end)

-- Immobilien: Objektliste des Maklers
RegisterNUICallback('immobilien', function(_, cb)
    if GetResourceState('ds_immobilien') ~= 'started' then return cb({ ok = false }) end
    cb({ ok = true, liste = lib.callback.await('ds_immo:server:maklerListe', false) or {} })
end)

-- Untersuchung: nächster Spieler in 3 m
RegisterNUICallback('untersuchen', function(_, cb)
    local ids = naheIds(3.0)
    if #ids == 0 then return cb({ false, 'Kein Patient neben dir.' }) end
    local best, bestD
    for _, id in ipairs(ids) do
        local ped = GetPlayerPed(GetPlayerFromServerId(id))
        local dist = #(GetEntityCoords(ped) - GetEntityCoords(cache.ped))
        if not bestD or dist < bestD then best, bestD = id, dist end
    end
    cb({ lib.callback.await('ds_dt:server:untersuchen', false, best) })
end)

---------------------------------------------------------------------------
-- Taxameter: zählt gefahrene Strecke und Wartezeit, Anzeige auch bei geschlossenem Tablet
---------------------------------------------------------------------------

local meter -- { m, warten (s) }

local function meterSenden()
    local t = Config.Taxameter
    local km = meter and meter.m / 1000 or 0
    local w = meter and meter.warten / 60 or 0
    SendNUIMessage({ aktion = 'taxameter', an = meter ~= nil, km = km, warten = w, betrag = meter and math.floor(t.grund + km * t.proKm + w * t.proMinWarten + 0.5) or 0 })
end

RegisterNUICallback('taxameter', function(d, cb)
    if d.art == 'start' then
        if meter then return cb({ ok = false, msg = 'Läuft schon.' }) end
        local ok, msg = lib.callback.await('ds_dt:server:taxameterStart', false)
        if not ok then return cb({ ok = false, msg = msg }) end
        meter = { m = 0, warten = 0 }
        meterSenden()
        CreateThread(function()
            local letzte = GetGameTimer()
            while meter do
                Wait(500)
                local jetzt = GetGameTimer()
                local dt = (jetzt - letzte) / 1000
                letzte = jetzt
                local veh = cache.vehicle
                if veh and meter then
                    local v = GetEntitySpeed(veh)
                    if v < 2.8 then meter.warten = meter.warten + dt else meter.m = meter.m + v * dt end
                    meterSenden()
                end
            end
        end)
        return cb({ ok = true })
    elseif d.art == 'stopp' then
        if not meter then return cb({ ok = false, msg = 'Kein Taxameter aktiv.' }) end
        local km, w = meter.m / 1000, meter.warten / 60
        local ok, r = lib.callback.await('ds_dt:server:taxameterEnde', false, km, w, d.zahlung, tonumber(d.fahrgast))
        if not ok then return cb({ ok = false, msg = r }) end
        meter = nil
        meterSenden()
        return cb({ ok = true, ergebnis = r })
    elseif d.art == 'abbrechen' then
        meter = nil
        lib.callback.await('ds_dt:server:taxameterAbbruch', false)
        meterSenden()
        return cb({ ok = true })
    end
    cb({ ok = true, an = meter ~= nil })
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if offen then SetNuiFocus(false, false) animStop() end
end)
