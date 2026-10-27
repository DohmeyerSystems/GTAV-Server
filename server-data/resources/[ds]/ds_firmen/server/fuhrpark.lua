-- Fuhrpark: Fahrzeuge aus player_vehicles, die der Firma gehören (Halter in Qbox = Inhaber der Firma).
-- Zugang: Autohaus „Auf Firma kaufen“ (ds_vehicleshop) oder eigenes Fahrzeug einbringen. Schlüssel: temporär beim Ausparken
-- am Firmenparkplatz (an das berechtigte Mitglied daneben) oder am Büro-PC.
Fuhrpark = { liste = {} } -- [fahrzeugId] = { fahrzeug, firma, kennzeichen, modell, bezeichnung, zugewiesen, zugewiesen_name, herkunft }
local F = Firmen
local API = F.API

local function keys() return FW.started('ds_vehiclekeys') end
local function norm(plate) return tostring(plate or ''):gsub('^%s+', ''):gsub('%s+$', ''):upper() end

function Fuhrpark.laden()
    Fuhrpark.liste = {}
    for _, r in ipairs(MySQL.query.await('SELECT * FROM ds_firmen_fahrzeuge') or {}) do
        if F.liste[r.firma] then Fuhrpark.liste[r.fahrzeug] = r end
    end
end

function Fuhrpark.vonFirma(f)
    local l = {}
    for _, v in pairs(Fuhrpark.liste) do if v.firma == f.id then l[#l + 1] = v end end
    table.sort(l, function(a, b) return a.fahrzeug < b.fahrzeug end)
    return l
end

function Fuhrpark.registrieren(f, fahrzeug, kennzeichen, modell, bezeichnung, herkunft)
    MySQL.insert.await([[INSERT INTO ds_firmen_fahrzeuge (fahrzeug, firma, kennzeichen, modell, bezeichnung, herkunft) VALUES (?, ?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE firma = VALUES(firma), zugewiesen = NULL, zugewiesen_name = NULL]], { fahrzeug, f.id, norm(kennzeichen):sub(1, 12), tostring(modell):sub(1, 60),
        bezeichnung and tostring(bezeichnung):sub(1, 100) or nil, herkunft })
    Fuhrpark.liste[fahrzeug] = { fahrzeug = fahrzeug, firma = f.id, kennzeichen = norm(kennzeichen), modell = modell, bezeichnung = bezeichnung, herkunft = herkunft }
end

local function entfernen(id)
    MySQL.query.await('DELETE FROM ds_firmen_fahrzeuge WHERE fahrzeug = ?', { id })
    Fuhrpark.liste[id] = nil
end

---Firma aufgelöst: Fahrzeuge bleiben beim (bisherigen) Inhaber, nur die Firmenzuordnung fällt weg
function Fuhrpark.aufloesen(f)
    for _, v in ipairs(Fuhrpark.vonFirma(f)) do entfernen(v.fahrzeug) end
end

---Inhaberwechsel (Firmenverkauf): Halter aller Firmenfahrzeuge umschreiben
function Fuhrpark.inhaberWechsel(f, neu)
    if not FW.started('qbx_vehicles') then return end
    for _, v in ipairs(Fuhrpark.vonFirma(f)) do pcall(function() exports.qbx_vehicles:SetPlayerVehicleOwner(v.fahrzeug, neu) end) end
end

---Darf src dieses Firmenfahrzeug fahren? (Recht „nutzen“; zugewiesene Fahrzeuge nur die Person selbst oder „verwalten“)
function Fuhrpark.darfFahren(src, f, v)
    if F.darf(src, f, 'fuhrpark.verwalten') then return true end
    if not F.darf(src, f, 'fuhrpark.nutzen') then return false end
    return not v.zugewiesen or v.zugewiesen == FW.cid(src)
end

local function vehicleInfo(id)
    if not FW.started('qbx_vehicles') then return nil end
    local ok, v = pcall(function() return exports.qbx_vehicles:GetPlayerVehicle(id) end)
    return ok and v or nil
end

local function modellLabel(modell)
    local ok, alle = pcall(function() return exports.qbx_core:GetVehiclesByName() end)
    local v = ok and alle and alle[modell]
    return v and (v.brand and ('%s %s'):format(v.brand, v.name) or v.name) or modell
end

---------------------------------------------------------------------------
-- Schlüssel beim Ausparken am Firmenparkplatz
---------------------------------------------------------------------------

AddEventHandler('qbx_garages:server:vehicleSpawned', function(veh)
    if not veh or not DoesEntityExist(veh) or not keys() then return end
    local id = Entity(veh).state.vehicleid
    local v = id and Fuhrpark.liste[id]
    local f = v and F.liste[v.firma]
    if not f then return end
    -- Alle berechtigten Mitglieder am Parkplatz bekommen den Schlüssel (wer ausgeparkt hat, meldet die Garage nicht)
    local pos = GetEntityCoords(veh)
    for _, sid in ipairs(GetPlayers()) do
        local p = tonumber(sid)
        if #(GetEntityCoords(GetPlayerPed(p)) - pos) <= Config.Fuhrpark.schluesselRadius and F.istMitglied(FW.cid(p), f) then
            if Fuhrpark.darfFahren(p, f, v) then
                exports.ds_vehiclekeys:GiveTempKey(p, v.kennzeichen)
                FW.notify(p, ('Firmenwagen %s – Schlüssel erhalten.'):format(v.kennzeichen), 'success')
            else
                FW.notify(p, ('Firmenwagen %s: kein Schlüssel – zugewiesen an %s oder dir fehlt das Recht.'):format(v.kennzeichen, v.zugewiesen_name or 'jemand anderen'), 'error')
            end
        end
    end
end)

---------------------------------------------------------------------------
-- Autohaus (ds_vehicleshop): Kauf auf Firmenkosten
---------------------------------------------------------------------------

---Kauf bezahlen. → ok, fehler, buchungId, halterCid
function Fuhrpark.kaufBezahlen(src, firmaId, preis, bezeichnung, key)
    local f = F.firmaFuer(src, firmaId)
    if not f then return false, 'Du gehörst nicht zu dieser Firma.' end
    if not F.darf(src, f, 'fuhrpark.verwalten') then return false, 'Dafür fehlt dir das Recht (Fuhrpark verwalten).' end
    if #Fuhrpark.vonFirma(f) >= Config.Fuhrpark.max then return false, ('Höchstens %d Firmenfahrzeuge.'):format(Config.Fuhrpark.max) end
    preis = math.floor(tonumber(preis) or 0)
    if preis < 1 then return false, 'Ungültiger Preis.' end
    local buchung
    local ok, err = Buchhaltung.zahlung(src, f, preis, function()
        local o, e, id = Finanzen.buchen({ firma = f, richtung = 'aus', betrag = preis, kategorie = 'fahrzeug', zweck = ('Kauf %s'):format(bezeichnung or 'Fahrzeug'),
            gegen = { typ = 'extern', name = 'Autohaus' }, akteur = src, schluessel = key })
        buchung = id
        return o, e
    end)
    if not ok then return false, err == 'DOPPELT' and 'Dieser Kauf wurde schon bezahlt.' or err end
    return true, nil, buchung, f.inhaber
end

function Fuhrpark.kaufErstatten(firmaId, buchung, preis)
    local f = F.liste[tonumber(firmaId) or 0]
    if f and buchung then Finanzen.zurueck(f, buchung, preis) end
end

function Fuhrpark.kaufRegistrieren(src, firmaId, fahrzeug, kennzeichen, modell, bezeichnung)
    local f = F.liste[tonumber(firmaId) or 0]
    if not f then return false end
    Fuhrpark.registrieren(f, fahrzeug, kennzeichen, modell, bezeichnung, 'kauf')
    Audit.log(f.id, src, 'fuhrpark.kauf', { name = bezeichnung, item = kennzeichen })
    FW.log(('„%s“ kauft %s (%s) – %s'):format(f.name, bezeichnung or modell, kennzeichen, FW.name(src)), { source = src })
    return true
end

---------------------------------------------------------------------------
-- Büro-PC
---------------------------------------------------------------------------

API['fuhrpark.liste'] = { modus = 'buero', fn = function(src, f)
    if not (F.darf(src, f, 'fuhrpark.nutzen') or F.darf(src, f, 'fuhrpark.verwalten')) then return false, 'KEIN_RECHT' end
    local l = {}
    for _, v in ipairs(Fuhrpark.vonFirma(f)) do
        local info = vehicleInfo(v.fahrzeug)
        l[#l + 1] = { fahrzeug = v.fahrzeug, kennzeichen = v.kennzeichen, bezeichnung = v.bezeichnung or modellLabel(v.modell), zugewiesen = v.zugewiesen,
            zugewiesenName = v.zugewiesen_name, herkunft = v.herkunft, zustand = info and info.state,
            garage = info and info.garage and (tostring(info.garage):match('^firma_') and 'Firmenparkplatz' or info.garage) or nil,
            darfFahren = Fuhrpark.darfFahren(src, f, v) }
    end
    local eigene = {}
    if FW.started('qbx_vehicles') then
        local ok, rows = pcall(function() return exports.qbx_vehicles:GetPlayerVehicles({ citizenid = FW.cid(src) }) end)
        for _, v in ipairs(ok and rows or {}) do
            if not Fuhrpark.liste[v.id] then eigene[#eigene + 1] = { fahrzeug = v.id, kennzeichen = v.props and v.props.plate, bezeichnung = modellLabel(v.modelName) } end
        end
    end
    local personen = { { cid = f.inhaber, name = f.inhaberName } }
    for _, m in ipairs(Personal.liste(f)) do personen[#personen + 1] = { cid = m.cid, name = m.name } end
    return true, { fahrzeuge = l, eigene = eigene, personen = F.darf(src, f, 'fuhrpark.verwalten') and personen or nil, max = Config.Fuhrpark.max,
        halter = f.inhaberName }
end }

API['fuhrpark.einbringen'] = { recht = 'fuhrpark.nutzen', modus = 'buero', schwer = true, fn = function(src, f, d)
    local id = tonumber(d.fahrzeug)
    if not id or Fuhrpark.liste[id] then return false, 'Dieses Fahrzeug gehört schon zu einem Fuhrpark.' end
    if #Fuhrpark.vonFirma(f) >= Config.Fuhrpark.max then return false, ('Höchstens %d Firmenfahrzeuge.'):format(Config.Fuhrpark.max) end
    local v = vehicleInfo(id)
    if not v or v.citizenid ~= FW.cid(src) then return false, 'Das Fahrzeug gehört dir nicht.' end
    if v.citizenid ~= f.inhaber then
        local ok, erfolg = pcall(function() return exports.qbx_vehicles:SetPlayerVehicleOwner(id, f.inhaber) end)
        if not ok or erfolg == false then return false, 'Halterwechsel fehlgeschlagen.' end
    end
    local bez = modellLabel(v.modelName)
    Fuhrpark.registrieren(f, id, v.props and v.props.plate or '?', v.modelName, bez, 'einlage')
    Audit.log(f.id, src, 'fuhrpark.einbringen', { name = bez, item = v.props and v.props.plate })
    FW.log(('%s bringt %s (%s) in „%s“ ein'):format(FW.name(src), bez, v.props and v.props.plate or '?', f.name), { source = src })
    return true, ('%s gehört jetzt zum Fuhrpark (Halter: %s).'):format(bez, f.inhaberName)
end }

API['fuhrpark.zuweisen'] = { recht = 'fuhrpark.verwalten', modus = 'buero', fn = function(src, f, d)
    local v = Fuhrpark.liste[tonumber(d.fahrzeug) or 0]
    if not v or v.firma ~= f.id then return false, 'NICHT_GEFUNDEN' end
    local cid = d.cid and d.cid ~= '' and tostring(d.cid) or nil
    local name
    if cid then
        if not F.istMitglied(cid, f) then return false, 'Die Person gehört nicht zur Firma.' end
        name = cid == f.inhaber and f.inhaberName or F.mitglieder[f.id][cid].name
    end
    MySQL.update.await('UPDATE ds_firmen_fahrzeuge SET zugewiesen = ?, zugewiesen_name = ? WHERE fahrzeug = ?', { cid, name, v.fahrzeug })
    v.zugewiesen, v.zugewiesen_name = cid, name
    Audit.log(f.id, src, 'fuhrpark.zuweisen', { item = v.kennzeichen, name = name or '–' })
    return true, name and ('%s fährt jetzt %s.'):format(name, v.kennzeichen) or ('%s ist wieder für alle frei.'):format(v.kennzeichen)
end }

API['fuhrpark.schluessel'] = { modus = 'buero', fn = function(src, f, d)
    local v = Fuhrpark.liste[tonumber(d.fahrzeug) or 0]
    if not v or v.firma ~= f.id then return false, 'NICHT_GEFUNDEN' end
    if not keys() then return false, 'Das Schlüsselsystem ist nicht gestartet.' end
    if not Fuhrpark.darfFahren(src, f, v) then return false, 'Das Fahrzeug ist jemand anderem zugewiesen oder dir fehlt das Recht.' end
    exports.ds_vehiclekeys:GiveTempKey(src, v.kennzeichen)
    Audit.log(f.id, src, 'fuhrpark.schluessel', { item = v.kennzeichen })
    return true, ('Schlüssel für %s aus dem Schlüsselkasten genommen (bis zum nächsten Einloggen).'):format(v.kennzeichen)
end }

API['fuhrpark.herausnehmen'] = { recht = 'fuhrpark.verwalten', modus = 'buero', fn = function(src, f, d)
    local v = Fuhrpark.liste[tonumber(d.fahrzeug) or 0]
    if not v or v.firma ~= f.id then return false, 'NICHT_GEFUNDEN' end
    entfernen(v.fahrzeug)
    Audit.log(f.id, src, 'fuhrpark.herausnehmen', { item = v.kennzeichen, name = v.bezeichnung })
    return true, ('%s ist kein Firmenfahrzeug mehr (bleibt bei %s).'):format(v.kennzeichen, f.inhaberName)
end }
