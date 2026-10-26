-- Streife (Server): Kennzeichen-Abgleich für den Scanner und Verkehrskontrollen (Leitstelle, Status, Protokoll im MDT)

local function started(res) return GetResourceState(res) == 'started' end
local function isCop(src) return started('ds_police') and exports.ds_police:IsCop(src) end
local function norm(p) return (tostring(p or ''):gsub('^%s+', ''):gsub('%s+$', '')):upper() end

local function log(msg, opts)
    if started('ds_logs') then exports.ds_logs:Log('team', '[Streife] ' .. msg, opts) end
end

local function beamter(src)
    local p = exports.qbx_core:GetPlayer(src)
    if not p then return GetPlayerName(src) end
    local pd = p.PlayerData
    local cs = pd.metadata.callsign ~= 'NO CALLSIGN' and pd.metadata.callsign or nil
    return ('%s%s %s'):format(cs and (cs .. ' ') or '', pd.charinfo.firstname, pd.charinfo.lastname)
end

---------------------------------------------------------------------------
-- Abgleich eines Kennzeichens
---------------------------------------------------------------------------

---@return { plate: string, register: boolean, treffer: { code: string, text: string, stufe: string }[] }
local function pruefen(plate, netId)
    local treffer = {}
    local function add(code, text, stufe) treffer[#treffer + 1] = { code = code, text = text, stufe = stufe } end

    -- gestohlen (ds_vehiclekeys: Entity-State ds_gestohlen), gemeldet erst nach einer Weile
    local veh = tonumber(netId) and NetworkGetEntityFromNetworkId(tonumber(netId)) or 0
    if veh ~= 0 and DoesEntityExist(veh) then
        local g = Entity(veh).state.ds_gestohlen
        if type(g) == 'table' and g.zeit and os.time() - g.zeit >= (Config.Scanner.gestohlenNach[g.art] or 600) then
            add('gestohlen', 'Als gestohlen gemeldet', 'rot')
        end
    end

    if started('ds_mdt') then
        local w = exports.ds_mdt:GetActiveWarrant('fahrzeug', plate)
        if w then add('fahndung', ('Fahndung #%d: %s'):format(w.id, w.grund), 'rot') end
    end

    local owner = started('ds_zulassung') and exports.ds_zulassung:GetVehicleOwner(plate) or nil
    if owner then
        if started('ds_mdt') and exports.ds_mdt:GetActiveWarrant('person', owner.citizenid) then add('halter', 'Halter wird gesucht', 'orange') end
        local p = owner.papiere
        if p then
            if not p.zugelassen and not p.kurzzeit then add('zulassung', 'Nicht zugelassen', 'orange') end
            if not p.versicherung then add('versicherung', 'Ohne Versicherung', 'orange') end
            if not p.huGueltig then add('hu', ('HU abgelaufen (%s)'):format(p.hu or '–'), 'gelb') end
        end
    end
    return { plate = plate, register = owner ~= nil, treffer = treffer }
end

local zaehler = {} -- src -> { t, n }
local function drossel(src, n)
    local t = os.time()
    local z = zaehler[src]
    if not z or z.t ~= t then z = { t = t, n = 0 } zaehler[src] = z end
    z.n = z.n + (n or 1)
    return z.n <= Config.Scanner.maxProSekunde
end

-- liste = { { plate, netId }, … } (höchstens vorn + hinten)
lib.callback.register('ds_streife:server:scan', function(src, liste)
    if type(liste) ~= 'table' or #liste == 0 or #liste > 2 or not isCop(src) or not drossel(src, #liste) then return nil end
    local res = {}
    for i, e in ipairs(liste) do
        local plate = type(e) == 'table' and norm(e.plate) or ''
        if #plate >= 1 and #plate <= 8 then res[i] = pruefen(plate, e.netId) end
    end
    return res
end)

---------------------------------------------------------------------------
-- Verkehrskontrolle
---------------------------------------------------------------------------

local aktiv = {} -- src -> { id, plate, start }

lib.callback.register('ds_streife:server:kontrolle', function(src, d)
    if not isCop(src) or type(d) ~= 'table' then return false, 'Nur im Dienst.' end
    if aktiv[src] then return false, 'Es läuft schon eine Kontrolle.' end
    local plate = norm(d.plate)
    if #plate < 1 or #plate > 8 then return false, 'Kein Kennzeichen erkannt.' end
    local modell = tostring(d.modell or ''):sub(1, 60)
    local strasse = tostring(d.strasse or ''):sub(1, 120)
    local messung = type(d.messung) == 'string' and d.messung:sub(1, 80) or nil
    local ergebnis = pruefen(plate, d.netId)
    local id = started('ds_mdt') and exports.ds_mdt:KontrolleStart(src, plate, modell, strasse) or nil

    local hinweise = {}
    for _, t in ipairs(ergebnis.treffer) do hinweise[#hinweise + 1] = t.text end
    if messung then hinweise[#hinweise + 1] = messung end
    exports.ds_police:AddDispatch({
        type = 'kontrolle', title = 'Verkehrskontrolle',
        text = ('%s · %s%s'):format(plate, modell ~= '' and modell or 'Fahrzeug', #hinweise > 0 and (' · ' .. table.concat(hinweise, ', ')) or ''),
        caller = beamter(src), street = strasse, coords = GetEntityCoords(GetPlayerPed(src)), von = src,
    })
    exports.ds_police:SetStatus(src, 4)
    aktiv[src] = { id = id, plate = plate, start = os.time(), messung = messung }
    log(('%s startet eine Verkehrskontrolle: %s (%s)'):format(beamter(src), plate, strasse), { source = src })
    return true, ergebnis
end)

local function beenden(src, ergebnis, notiz)
    local k = aktiv[src]
    if not k then return false end
    aktiv[src] = nil
    if k.messung then notiz = notiz and ('%s · %s'):format(k.messung, notiz) or k.messung end
    if k.id and started('ds_mdt') then exports.ds_mdt:KontrolleEnde(k.id, ergebnis, notiz) end
    return true, k
end

lib.callback.register('ds_streife:server:kontrolleEnde', function(src, ergebnis, notiz)
    local gueltig = false
    for _, e in ipairs(Config.Kontrolle.ergebnisse) do if e == ergebnis then gueltig = true end end
    if not gueltig then return false end
    notiz = type(notiz) == 'string' and notiz:gsub('[%c]', ' '):sub(1, 500) or nil
    local ok, k = beenden(src, ergebnis, notiz ~= '' and notiz or nil)
    if not ok then return false end
    if isCop(src) then exports.ds_police:SetStatus(src, 1) end
    for _, o in ipairs(exports.ds_police:GetOfficers() or {}) do
        if o.source ~= src then
            lib.notify(o.source, { title = 'Leitstelle', description = ('Code 4 – Verkehrskontrolle %s beendet (%s).'):format(k.plate, ergebnis), type = 'inform', duration = 6000 })
        end
    end
    log(('%s beendet die Verkehrskontrolle %s: %s'):format(beamter(src), k.plate, ergebnis), { source = src })
    return true
end)

lib.callback.register('ds_streife:server:laeuft', function(src)
    local k = aktiv[src]
    return k and { plate = k.plate, start = k.start, jetzt = os.time() } or nil
end)

AddEventHandler('playerDropped', function()
    local src = source
    beenden(src, 'Abgebrochen', 'Beamter nicht mehr im Dienst (Verbindung getrennt)')
    zaehler[src] = nil
end)
