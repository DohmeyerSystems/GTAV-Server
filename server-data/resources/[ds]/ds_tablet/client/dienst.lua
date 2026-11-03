-- Dienst-Apps im Tablet (html/apps/dienst.js): Brücke zu den Server-Callbacks aus ds_diensttablet (ds_dt:server:*),
-- zu ds_billing, ds_vehicleshop, ds_immobilien und das Taxameter (läuft auch bei weggelegtem Tablet).

local function notify(msg, kind) lib.notify({ title = 'Dienst', description = msg, type = kind or 'inform' }) end

-- Server-Callbacks der Dienst-Apps (Whitelist; Rechte prüft der Server)
local ERLAUBT = {
    start = true, dienst = true, status = true, brett = true, einsaetze = true, einsatz = true, patientSuche = true, akte = true, akteEintrag = true,
    akteBearbeiten = true, akteVerlauf = true, fahrten = true, fahrtAktion = true, katalog = true, verkaeufe = true,
}
RegisterNUICallback('dtCall', function(d, cb)
    if type(d) ~= 'table' or not ERLAUBT[d.name] then return cb({ false }) end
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

RegisterNUICallback('dtNaehe', function(d, cb)
    local ids = d and d.mitfahrer and mitfahrerIds() or naheIds(6.0)
    local ok, l = lib.callback.await('ds_dt:server:personen', false, ids)
    cb(ok and l or {})
end)

RegisterNUICallback('dtWegpunkt', function(d, cb)
    cb(true)
    if d and tonumber(d.x) and tonumber(d.y) then SetNewWaypoint(tonumber(d.x) + 0.0, tonumber(d.y) + 0.0) end
end)

-- Rechnungen (ds_billing)
RegisterNUICallback('dtRechnung', function(d, cb)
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

-- Autohaus: Angebot an einen Kunden in der Nähe
RegisterNUICallback('dtVerkaufen', function(d, cb)
    if GetResourceState('ds_vehicleshop') ~= 'started' then return cb({ ok = false, msg = 'Autohaus nicht verfügbar.' }) end
    local ok, msg = lib.callback.await('ds_vehicleshop:server:dealerSell', false, tonumber(d.an), tostring(d.model or ''), math.floor(tonumber(d.rabatt) or 0))
    cb({ ok = ok == true, msg = msg })
end)

-- Immobilien: Objektliste des Maklers
RegisterNUICallback('dtImmobilien', function(_, cb)
    if GetResourceState('ds_immobilien') ~= 'started' then return cb({ ok = false }) end
    cb({ ok = true, liste = lib.callback.await('ds_immo:server:maklerListe', false) or {} })
end)

-- Untersuchung: nächster Spieler in 3 m
RegisterNUICallback('dtUntersuchen', function(_, cb)
    local best, bestD
    for _, id in ipairs(naheIds(3.0)) do
        local dist = #(GetEntityCoords(GetPlayerPed(GetPlayerFromServerId(id))) - GetEntityCoords(cache.ped))
        if not bestD or dist < bestD then best, bestD = id, dist end
    end
    if not best then return cb({ false, 'Kein Patient neben dir.' }) end
    cb({ lib.callback.await('ds_dt:server:untersuchen', false, best) })
end)

---------------------------------------------------------------------------
-- Taxameter: zählt Strecke und Wartezeit, Anzeige rechts am Bildschirm (auch bei weggelegtem Tablet)
---------------------------------------------------------------------------

local meter -- { m, warten (s), tarif }

local function meterSenden()
    local t = meter and meter.tarif or {}
    local km = meter and meter.m / 1000 or 0
    local w = meter and meter.warten / 60 or 0
    SendNUIMessage({ action = 'taxameter', an = meter ~= nil, km = km, warten = w,
        betrag = meter and math.floor((t.grund or 0) + km * (t.proKm or 0) + w * (t.proMinWarten or 0) + 0.5) or 0 })
end

RegisterNUICallback('dtTaxameter', function(d, cb)
    if d.art == 'start' then
        if meter then return cb({ ok = false, msg = 'Läuft schon.' }) end
        local ok, msg = lib.callback.await('ds_dt:server:taxameterStart', false)
        if not ok then return cb({ ok = false, msg = msg }) end
        meter = { m = 0, warten = 0, tarif = type(d.tarif) == 'table' and d.tarif or {} }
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
        notify('Fahrt abgebrochen.')
        return cb({ ok = true })
    end
    cb({ ok = true, an = meter ~= nil })
end)

---------------------------------------------------------------------------
-- Werkstatt-App (html/apps/werkstatt.js): Logik und Daten in ds_mechaniker (Export TabletApi)
---------------------------------------------------------------------------

RegisterNUICallback('ws', function(d, cb)
    if type(d) ~= 'table' or type(d.name) ~= 'string' or GetResourceState('ds_mechaniker') ~= 'started' then return cb(false) end
    local ok, r = pcall(function() return exports.ds_mechaniker:TabletApi(d.name, d.daten) end)
    cb(ok and r or false)
end)

---------------------------------------------------------------------------
-- Eingebettete Apps (html/apps/einbettung.js): Firma, MDT, Admin. Aufrufe gehen an den Export NuiAufruf der Resource,
-- die selbst prüft, was erlaubt ist (dieselben Handler wie ihre eigene NUI).
---------------------------------------------------------------------------

local EINBETTBAR = { ds_firmen = true, ds_mdt = true, ds_admin = true }
RegisterNUICallback('einbettung', function(d, cb)
    if type(d) ~= 'table' or not EINBETTBAR[d.res] or type(d.name) ~= 'string' or GetResourceState(d.res) ~= 'started' then return cb(false) end
    local ok, r = pcall(function() return exports[d.res]:NuiAufruf(d.name, type(d.data) == 'table' and d.data or {}) end)
    if not ok then print(('[ds_tablet] %s:NuiAufruf(%s): %s'):format(d.res, d.name, r)) end
    cb(ok and r ~= nil and r or false)
end)

---Nachricht an eine eingebettete App (z. B. ds_firmen: Gastro-Bons, neu laden)
exports('AnApp', function(app, m) SendNUIMessage({ action = 'anApp', app = app, m = m }) end)

---------------------------------------------------------------------------
-- Crew-App (html/apps/crew.js): Daten und Rechte in ds_gangs (Export TabletApi)
---------------------------------------------------------------------------

RegisterNUICallback('crew', function(d, cb)
    if type(d) ~= 'table' or type(d.name) ~= 'string' or GetResourceState('ds_gangs') ~= 'started' then return cb(false) end
    local ok, r = pcall(function() return exports.ds_gangs:TabletApi(d.name, d.daten) end)
    cb(ok and r or false)
end)

---------------------------------------------------------------------------
-- Immobilien-App (html/apps/immobilien.js): Portal und Fernzugriff in ds_immobilien (Export PortalApi)
---------------------------------------------------------------------------

RegisterNUICallback('immo', function(d, cb)
    if type(d) ~= 'table' or type(d.name) ~= 'string' or GetResourceState('ds_immobilien') ~= 'started' then return cb(false) end
    local ok, r = pcall(function() return exports.ds_immobilien:PortalApi(d.name, d.daten) end)
    cb(ok and r or false)
end)
