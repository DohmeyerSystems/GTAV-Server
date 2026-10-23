-- Ladenraub (Kasse, Tresor) und Fahrzeug-Hehler (Server)

local inv = exports.ox_inventory
local L, H = Config.Laden, Config.Hehler

local function schluessel(c) return ('%.1f:%.1f:%.1f'):format(c.x, c.y, c.z) end
local function nahAn(src, c, max) return #(Krimi.pos(src) - vec3(c.x, c.y, c.z)) <= (max or 2.5) end

---------------------------------------------------------------------------
-- Kasse und Tresor
---------------------------------------------------------------------------

local leer = {}    -- [schluessel] = wieder voll ab (os.time)
local laufend = {} -- [src] = { art, c, ab }

local function stillerAlarm(titel, c)
    local v = math.random(L.alarmVerzoegerung[1], L.alarmVerzoegerung[2]) * 1000
    SetTimeout(v, function() Krimi.alarm(titel, 'Stiller Alarm ausgelöst – Überfall auf ein Geschäft.', c) end)
end

lib.callback.register('ds_krimi:server:raubStart', function(src, art, c)
    if type(c) ~= 'table' or (art ~= 'kasse' and art ~= 'tresor') or laufend[src] then return false end
    if not nahAn(src, c) then return false, 'Zu weit weg.' end
    local ok, msg = Krimi.genugPolizei(art == 'kasse' and 'laden' or 'tresor')
    if not ok then return false, msg end
    local k = schluessel(c)
    if leer[k] and os.time() < leer[k] then return false, art == 'kasse' and 'Die Kasse ist leer.' or 'Der Tresor ist leer.' end
    if art == 'tresor' and (inv:Search(src, 'count', 'bohrer') or 0) < 1 then return false, 'Ohne Bohrmaschine bekommst du den nicht auf.' end
    leer[k] = os.time() + (art == 'kasse' and L.kasseSperre or L.tresorSperre)
    laufend[src] = { art = art, c = c, ab = GetGameTimer() }
    stillerAlarm(art == 'kasse' and 'Ladenüberfall' or 'Einbruch in Tresor', c)
    Krimi.log(('%s beginnt %s'):format(Krimi.name(src), art == 'kasse' and 'einen Kassenraub' or 'einen Tresoreinbruch'), { source = src })
    return true, art == 'kasse' and L.kasseDauer or L.tresorDauer
end)

lib.callback.register('ds_krimi:server:raubEnde', function(src, abbruch)
    local r = laufend[src]
    laufend[src] = nil
    if not r then return false end
    local dauer = r.art == 'kasse' and L.kasseDauer or L.tresorDauer
    if abbruch or GetGameTimer() - r.ab < dauer - 1500 or not nahAn(src, r.c, 3.0) then return false, 'Abgebrochen – die Beute ist weg.' end
    local von, bis = table.unpack(r.art == 'kasse' and L.kasseBeute or L.tresorBeute)
    local beute = math.random(von, bis)
    Krimi.schwarzgeld(src, beute)
    Krimi.log(('%s erbeutet $%d (%s)'):format(Krimi.name(src), beute, r.art), { source = src })
    return true, beute
end)

---------------------------------------------------------------------------
-- Fahrzeug-Hehler
---------------------------------------------------------------------------

local auftraege = {} -- [cid] = { model, label, wert, bis, abgabe }
local sperre = {}    -- [cid] = os.time()

local function katalog()
    if GetResourceState('ds_vehicleshop') ~= 'started' then return {} end
    local l, kat = {}, {}
    for _, k in ipairs(H.kategorien) do kat[k] = true end
    for _, e in pairs(exports.ds_vehicleshop:GetCatalog() or {}) do
        if kat[e.category] then l[#l + 1] = e end
    end
    return l
end

---Auftrag holen (am Hehler oder im Darknet). abgabe = Index des Hehler-Orts (optional)
function HehlerAuftrag(src, abgabe)
    local cid = Krimi.cid(src)
    if not cid then return false end
    local a = auftraege[cid]
    if a and os.time() < a.bis then a.rest = math.ceil((a.bis - os.time()) / 60) return true, a end
    if sperre[cid] and os.time() < sperre[cid] then return false, ('Komm in %d Minuten wieder.'):format(math.ceil((sperre[cid] - os.time()) / 60)) end
    local ok, msg = Krimi.genugPolizei('hehler')
    if not ok then return false, msg end
    local orte = Krimi.orte().hehler
    if #orte == 0 then return false, 'Gerade keine Abnehmer.' end
    local l = katalog()
    if #l == 0 then return false, 'Gerade keine Aufträge.' end
    local e = l[math.random(#l)]
    local wert = math.max(H.min, math.min(H.max, math.floor(e.price * H.anteil / 100) * 100))
    abgabe = tonumber(abgabe)
    if not abgabe or not orte[abgabe] then abgabe = math.random(#orte) end
    local o = orte[abgabe]
    a = { model = e.model, label = e.brand and (e.brand .. ' ' .. e.name) or e.name, wert = wert, bis = os.time() + H.minuten * 60, abgabe = abgabe, x = o.x, y = o.y }
    a.rest = H.minuten
    auftraege[cid] = a
    Krimi.log(('%s nimmt Hehler-Auftrag an: %s'):format(Krimi.name(src), a.label), { source = src })
    return true, a
end

lib.callback.register('ds_krimi:server:hehlerAuftrag', function(src, abgabe) return HehlerAuftrag(src, abgabe) end)

lib.callback.register('ds_krimi:server:hehlerMeiner', function(src)
    local a = auftraege[Krimi.cid(src) or '']
    if a and os.time() < a.bis then a.rest = math.ceil((a.bis - os.time()) / 60) return a end
end)

lib.callback.register('ds_krimi:server:hehlerAbliefern', function(src, abgabe)
    local cid = Krimi.cid(src)
    local a = cid and auftraege[cid]
    if not a or os.time() > a.bis then return false, 'Du hast keinen Auftrag (mehr).' end
    local o = Krimi.orte().hehler[tonumber(abgabe) or 0]
    if not o or not nahAn(src, o, 15.0) then return false, 'Hier nimmt niemand etwas an.' end
    local ped = GetPlayerPed(src)
    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 or GetPedInVehicleSeat(veh, -1) ~= ped then return false, 'Fahr das Fahrzeug selbst vor.' end
    if GetEntityModel(veh) ~= joaat(a.model) then return false, ('Das ist kein %s.'):format(a.label) end
    local kz = (GetVehicleNumberPlateText(veh) or ''):gsub('^%s+', ''):gsub('%s+$', '')
    if GetResourceState('qbx_vehicles') == 'started' and exports.qbx_vehicles:DoesPlayerVehiclePlateExist(kz) then
        return false, '„Der ist zugelassen und hat einen Besitzer – viel zu heiß. Bring mir einen von der Straße.“'
    end
    local zustand = math.max(0.3, math.min(1.0, (GetVehicleEngineHealth(veh) + GetVehicleBodyHealth(veh)) / 2000))
    local geld = math.floor(a.wert * zustand)
    TaskLeaveVehicle(ped, veh, 0)
    SetTimeout(2500, function() if DoesEntityExist(veh) then DeleteEntity(veh) end end)
    auftraege[cid] = nil
    sperre[cid] = os.time() + H.sperreMin * 60
    Krimi.schwarzgeld(src, geld)
    Krimi.log(('%s liefert %s beim Hehler ab ($%d)'):format(Krimi.name(src), a.label, geld), { source = src })
    return true, geld, math.floor(zustand * 100)
end)

AddEventHandler('playerDropped', function() laufend[source] = nil end)
