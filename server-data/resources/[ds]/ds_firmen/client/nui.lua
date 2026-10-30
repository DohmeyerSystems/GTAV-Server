-- Firmen-Oberfläche (Büro-PC und Tablet). Der Server entscheidet über Modus, Rechte und Daten (ds_firmen:server:api).
FirmaNUI = {}
local offen = false
local prop
local ANIM = 'amb@code_human_in_bus_passenger_idles@female@tablet@base'

local function animStart()
    if cache.vehicle then return end
    if pcall(lib.requestAnimDict, ANIM, 2000) then TaskPlayAnim(cache.ped, ANIM, 'base', 3.0, 3.0, -1, 49, 0, false, false, false) end
    local hash = `prop_cs_tablet`
    if pcall(lib.requestModel, hash, 2000) then
        prop = CreateObject(hash, 0.0, 0.0, 0.0, true, true, false)
        AttachEntityToEntity(prop, cache.ped, GetPedBoneIndex(cache.ped, 60309), 0.03, 0.002, -0.0, 10.0, 160.0, 0.0, true, false, false, false, 2, true)
        SetModelAsNoLongerNeeded(hash)
    end
end

local function animStop()
    if prop and DoesEntityExist(prop) then DeleteEntity(prop) end
    prop = nil
    StopAnimTask(cache.ped, ANIM, 'base', 2.0)
end

local function schliessen()
    if not offen then return end
    offen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ aktion = 'schliessen' })
    animStop()
end
FirmaNUI.schliessen = schliessen

-- Nachricht auch an die eingebettete Oberfläche im Tablet (Gastro-Bons, neu laden)
local function anTablet(m)
    if GetResourceState('ds_tablet') == 'started' then pcall(function() exports.ds_tablet:AnApp('firma', m) end) end
end

---@param opts { firma?: integer, gewerbeamt?: boolean }
function FirmaNUI.oeffnen(opts)
    if offen or IsPauseMenuActive() or LocalPlayer.state.dead or LocalPlayer.state.ds_cuffed then return end
    offen = true
    SetNuiFocus(true, true)
    SendNUIMessage({ aktion = 'oeffnen', firma = opts and opts.firma, gewerbeamt = opts and opts.gewerbeamt == true })
    CreateThread(function()
        while offen do
            if LocalPlayer.state.dead or LocalPlayer.state.ds_cuffed then schliessen() break end
            Wait(500)
        end
    end)
end

-- Gastronomie: neuer/geänderter Bon → Küchenmonitor und Service neu laden (nur wenn offen)
RegisterNetEvent('ds_firmen:client:gastro', function(firmaId)
    if GetInvokingResource() then return end
    if offen then SendNUIMessage({ aktion = 'gastro', firma = firmaId }) end
    anTablet({ aktion = 'gastro', firma = firmaId })
end)

-- Server hat Mitgliedschaften geändert → Oberfläche neu laden
function FirmaNUI.meineGeaendert()
    if offen then SendNUIMessage({ aktion = 'neuLaden' }) end
    anTablet({ aktion = 'neuLaden' })
end

---Firma öffnen: unterwegs als App „Firma“ im Tablet (ds_tablet), am Büro-PC/Gewerbeamt als eigene Oberfläche
function FirmaNUI.app(opts)
    opts = opts or {}
    if GetResourceState('ds_tablet') == 'started' and not opts.gewerbeamt then
        return exports.ds_tablet:Oeffnen('job_firma', { firma = opts.firma })
    end
    FirmaNUI.oeffnen(opts)
end
exports('Oeffnen', function(opts) FirmaNUI.app(opts) end)

RegisterNUICallback('schliessen', function(_, cb) schliessen() cb(1) end)

-- Tablet-Modus: Tablet in die Hand (Büro-PC: stehend am Rechner, keine Animation)
RegisterNUICallback('modus', function(d, cb)
    if d and d.modus == 'tablet' and not prop then animStart() elseif d and d.modus == 'buero' then animStop() end
    cb(1)
end)

-- Aufrufe der Oberfläche (eigene NUI am Büro-PC und eingebettet im Tablet über den Export NuiAufruf)
local H = {}

-- Alle Firmen-Aktionen gehen an einen Server-Endpunkt
H.api = function(d)
    if type(d.aktion) ~= 'string' then return { ok = false, fehler = 'UNGUELTIG', meldung = 'Ungültige Anfrage.' } end
    return lib.callback.await('ds_firmen:server:api', false, d.aktion, d.firma, type(d.daten) == 'table' and d.daten or {}) or { ok = false, meldung = 'Keine Antwort.' }
end

-- Personen in der Nähe (Einstellen, Kassieren, Verkaufen) – der Server prüft den Abstand erneut
H.nahe = function(d)
    local l = {}
    local hier = GetEntityCoords(cache.ped)
    for _, p in ipairs(lib.getNearbyPlayers(hier, tonumber(d.radius) or 5.0, false)) do
        l[#l + 1] = { id = GetPlayerServerId(p.id), abstand = math.floor(#(p.coords - hier) * 10 + 0.5) / 10 }
    end
    table.sort(l, function(a, b) return a.abstand < b.abstand end)
    return l
end

-- Klassische Menüs (Preise, Großhandel) – Oberfläche (bzw. Tablet) schließen, Kontextmenü öffnen
H.menue = function(d)
    schliessen()
    if GetResourceState('ds_tablet') == 'started' then exports.ds_tablet:Schliessen() end
    local id = tonumber(d.firma)
    if not id then return 1 end
    if d.menue == 'preise' then CreateThread(function() FirmaPreiseMenue(id) end)
    elseif d.menue == 'grosshandel' then CreateThread(function() FirmaGrosshandelMenue(id) end) end
    return 1
end

-- Eingebettet im Tablet: Nachricht zum Öffnen
H.__start = function(d) return { nachricht = { aktion = 'oeffnen', firma = tonumber(d.firma) } } end

H.wegpunkt = function(d)
    if tonumber(d.x) and tonumber(d.y) then SetNewWaypoint(tonumber(d.x) + 0.0, tonumber(d.y) + 0.0) end
    return 1
end

for name, fn in pairs(H) do
    RegisterNUICallback(name, function(d, cb) cb(fn(type(d) == 'table' and d or {})) end)
end

exports('NuiAufruf', function(name, d)
    local fn = H[name]
    if not fn then return nil end
    return fn(type(d) == 'table' and d or {})
end)

AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then schliessen() end end)
