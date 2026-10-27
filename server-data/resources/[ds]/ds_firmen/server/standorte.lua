-- Standorte (Gewerbeflächen), Gewerbeamt/Business-Center, Wochenpacht, Team-Verwaltung (/firmenadmin)
Standorte = { reserviert = {} } -- reserviert[standortId] = true während einer Gründung
local F = Firmen

---------------------------------------------------------------------------
-- Gewerbeamt (Ort per /gewerbeamtsetzen, sonst Config) = auch Business-Center
---------------------------------------------------------------------------

function Standorte.gewerbeamtOrt()
    local ok, v = pcall(json.decode, GetResourceKvpString('gewerbeamt') or '')
    if ok and type(v) == 'table' and v.x then return vec4(v.x, v.y, v.z, v.w or 0.0) end
    return Config.Gewerbeamt.npc.coords
end
do
    local o = Standorte.gewerbeamtOrt()
    GlobalState.ds_firmen_gewerbeamt = { x = o.x, y = o.y, z = o.z, w = o.w }
end

function Standorte.amGewerbeamt(src) return #(FW.pos(src) - Standorte.gewerbeamtOrt().xyz) <= 5.0 end

---Frei und freigegeben (Entwürfe aus der Inbetriebnahme sind noch nicht zu kaufen)
function Standorte.kaufbar(s) return s ~= nil and s.status ~= 'entwurf' and Standorte.frei(s) end

function Standorte.frei(s)
    if Standorte.reserviert[s.id] or (s.besitzer and F.liste[s.besitzer]) then return false end
    for _, f in pairs(F.liste) do if f.standort == s.id then return false end end
    return true
end

---Wochenpacht aller Flächen und übernommenen Betriebe einer Firma
function Standorte.pacht(f)
    local n = Betriebe.pacht(f)
    for _, s in ipairs(F.standorteVon(f)) do n = n + (s.pacht or 0) end
    return n
end

---Freie Gewerbeflächen, optional nur passende Typen
function Standorte.freie(typ)
    local list = {}
    for _, s in pairs(F.standorte) do
        if Standorte.kaufbar(s) and (not typ or s.typ == typ) then
            list[#list + 1] = { id = s.id, name = s.name, typ = s.typ, typLabel = (Config.Typen[s.typ] or {}).label or s.typ,
                preis = s.preis, pacht = s.pacht, coords = s.punkte.theke or s.punkte.buero }
        end
    end
    table.sort(list, function(a, b) return a.typLabel == b.typLabel and a.name < b.name or a.typLabel < b.typLabel end)
    return list
end

---------------------------------------------------------------------------
-- Wochenpacht / Gewerbesteuer (nur Firmen mit Gewerbefläche)
---------------------------------------------------------------------------

---Pachtrunde: jede Firma einzeln geschützt
function Standorte.pachtRunde()
    local jetzt = os.time()
    Takt.jeweils('Pacht', F.liste, function(f)
        if f.faellig <= jetzt then
            local pacht = Standorte.pacht(f)
            f.faellig = f.faellig + Config.PachtIntervallTage * 86400
            if Finanzen.abbuchen(f, pacht, 'Pacht & Gewerbesteuer', ('Woche bis %s'):format(os.date('%d.%m.', f.faellig)), 'Staatskasse', 'pacht') then
                Finanzen.anStaat(pacht, 'Pacht & Gewerbesteuer', f.name, f.name)
                f.rueckstand = 0
            else
                f.rueckstand = f.rueckstand + 1
                local inh = FW.srcVonCid(f.inhaber)
                if inh then FW.notify(inh, ('Pacht für „%s“ nicht bezahlt (%d/%d Wochen offen)!'):format(f.name, f.rueckstand, Config.Insolvenz), 'error') end
                FW.log(('„%s“: Pacht %s nicht bezahlt (%d/%d)'):format(f.name, F.money(pacht), f.rueckstand, Config.Insolvenz))
            end
            if f.rueckstand >= Config.Insolvenz then
                F.aufloesen(f, ('Insolvenz – %d Wochen Pacht offen'):format(f.rueckstand), false)
            else
                F.speichern(f)
            end
        end
    end)
end

Takt.neu('Pacht', 30 * 60000, Standorte.pachtRunde, { sofort = true })

---------------------------------------------------------------------------
-- Team: Standorte anlegen/bearbeiten, Firmen entziehen
---------------------------------------------------------------------------

lib.callback.register('ds_firmen:server:adminListe', function(src)
    if not FW.istAdmin(src) then return end
    local list = {}
    for _, s in pairs(F.standorte) do
        local o = F.oeffentlich(s)
        o.typLabel = (Config.Typen[s.typ] or {}).label or s.typ
        o.notiz = s.notiz
        o.pruefung = Inbetrieb.pruefen(s)
        list[#list + 1] = o
    end
    -- Entwürfe zuerst (Arbeitsliste der Inbetriebnahme), dann nach Name
    table.sort(list, function(a, b)
        if (a.status == 'entwurf') ~= (b.status == 'entwurf') then return a.status == 'entwurf' end
        return a.name < b.name
    end)
    local typen = {}
    for k, t in pairs(Config.Typen) do typen[#typen + 1] = { value = k, label = t.label, preis = t.preis, pacht = t.pacht } end
    table.sort(typen, function(a, b) return a.label < b.label end)
    return { standorte = list, typen = typen, vorlagenNeu = #Inbetrieb.neueVorlagen(), vorlagenAlt = #Inbetrieb.veralteteVorlagen() }
end)

local function gewerbeamtSetzen(src)
    local ped = GetPlayerPed(src)
    local c = GetEntityCoords(ped)
    local o = { x = c.x, y = c.y, z = c.z, w = GetEntityHeading(ped) }
    SetResourceKvp('gewerbeamt', json.encode(o))
    GlobalState.ds_firmen_gewerbeamt = o
    Audit.log(nil, src, 'team.gewerbeamt', o)
    FW.log(('%s verlegt das Gewerbeamt nach %.1f, %.1f, %.1f'):format(GetPlayerName(src), o.x, o.y, o.z), { source = src })
    return true, 'Gewerbeamt hierher verlegt (Mitarbeiter schaut in deine Blickrichtung).'
end

lib.callback.register('ds_firmen:server:adminGewerbeamt', function(src)
    if not FW.istAdmin(src) then return false, 'Nicht erlaubt.' end
    return gewerbeamtSetzen(src)
end)

lib.addCommand('gewerbeamtsetzen', { help = 'Gewerbeamt (NPC) an deine Position stellen, Blick in deine Richtung (Team)' }, function(src)
    if not FW.istAdmin(src) then return FW.notify(src, 'Nicht erlaubt.', 'error') end
    local ok, msg = gewerbeamtSetzen(src)
    FW.notify(src, msg, ok and 'success' or 'error')
end)

lib.callback.register('ds_firmen:server:adminAnlegen', function(src, d)
    if not FW.istAdmin(src) or type(d) ~= 'table' or not Config.Typen[d.typ] then return false, 'Nicht erlaubt.' end
    local name = tostring(d.name or ''):sub(1, 100)
    if #name < 3 then return false, 'Namen angeben.' end
    local c = FW.pos(src)
    local p = { x = c.x, y = c.y, z = c.z }
    local punkte = { theke = p, lager = p, buero = p }
    if Config.Typen[d.typ].station then punkte.station = p end
    local preis, pacht = math.max(0, math.floor(tonumber(d.preis) or 0)), math.max(0, math.floor(tonumber(d.pacht) or 0))
    local id = MySQL.insert.await("INSERT INTO ds_firmen_standorte (name, typ, preis, pacht, punkte, status) VALUES (?, ?, ?, ?, ?, 'entwurf')", { name, d.typ, preis, pacht, F.enc(punkte) })
    F.standorte[id] = { id = id, name = name, typ = d.typ, preis = preis, pacht = pacht, punkte = punkte, status = 'entwurf' }
    F.senden(F.standorte[id])
    Audit.log(nil, src, 'team.standort.anlegen', { id = id, name = name, typ = d.typ, preis = preis, pacht = pacht })
    FW.log(('%s legt Standort „%s“ an (%s)'):format(FW.name(src), name, d.typ), { source = src })
    return true, 'Entwurf angelegt – alle Punkte stehen hier. Einzeln setzen (Theke, Lager, Büro …), dann „Freigeben“.', id
end)

---------------------------------------------------------------------------
-- Punkte der eigenen Fläche verschieben (Recht „Filialen kaufen und zurückgeben“, /firmenflaeche)
---------------------------------------------------------------------------

local VERSCHIEBBAR = { theke = true, lager = true, buero = true, station = true, garage = true, garageSpawn = true }
local MAX_VERSCHIEBEN = 30.0   -- vom bisherigen Punkt
local MAX_NEU = 40.0           -- neuer Punkt (z. B. Parkplatz) vom nächsten vorhandenen Punkt

function Standorte.punktVerschieben(src, s, key)
    local f = s and F.firmaVonStandort(s)
    if not f or not F.darf(src, f, 'standorte.verwalten') then return false, 'Punkte verschiebt, wer bei der Firma Filialen verwalten darf.' end
    if s.shop then return false, 'Bei übernommenen Läden der Stadt bleiben die Punkte, wie sie sind.' end
    if not VERSCHIEBBAR[key] then return false, 'Unbekannter Punkt.' end
    local t = Config.Typen[s.typ] or {}
    if key == 'station' and not t.station then return false, 'Diese Fläche hat keinen Arbeitsplatz.' end
    if (key == 'garage' or key == 'garageSpawn') and not t.garage and not s.punkte.garage then return false, 'Diese Fläche hat keinen Firmenparkplatz.' end
    if not F.drossel(src, 'punktVerschieben', 2000) then return false, 'Einen Moment …' end
    local ped = GetPlayerPed(src)
    local ent = ped
    if key == 'garageSpawn' then
        local veh = GetVehiclePedIsIn(ped, false)
        if veh == 0 then return false, 'Für den Ausparkplatz im Fahrzeug sitzen (Blickrichtung zählt).' end
        ent = veh
    end
    local c = GetEntityCoords(ent)
    local neu = { x = c.x, y = c.y, z = c.z, w = GetEntityHeading(ent) }
    local alt = s.punkte[key]
    if alt then
        local d = #(F.v3(alt) - c)
        if d > MAX_VERSCHIEBEN then return false, ('Höchstens %.0f m vom bisherigen Punkt (hier %.0f m).'):format(MAX_VERSCHIEBEN, d) end
    else
        local best
        for _, p in pairs(s.punkte) do
            if type(p) == 'table' and tonumber(p.x) then local d = #(F.v3(p) - c) if not best or d < best then best = d end end
        end
        if not best or best > MAX_NEU then return false, ('Höchstens %.0f m von der Fläche entfernt.'):format(MAX_NEU) end
    end
    s.punkte[key] = neu
    local pr = Inbetrieb.pruefen(s)
    if #pr.fehler > 0 then
        s.punkte[key] = alt
        return false, pr.fehler[1]
    end
    F.standortSpeichern(s)
    Lager.einrichtenStandort(f, s) -- Shop an der Theke, Firmenparkplatz neu anmelden
    F.senden(s)
    Audit.log(f.id, src, 'standort.punkt', { name = s.name, punkt = key })
    FW.log(('%s verschiebt Punkt „%s“ von „%s“ (%s)'):format(FW.name(src), key, s.name, f.name), { source = src })
    return true, 'Punkt verschoben.'
end

lib.callback.register('ds_firmen:server:punktVerschieben', function(src, id, key)
    return Standorte.punktVerschieben(src, F.standorte[tonumber(id) or 0], tostring(key or ''))
end)

lib.callback.register('ds_firmen:server:adminBearbeiten', function(src, id, feld, wert)
    local s = F.standorte[tonumber(id) or 0]
    if not FW.istAdmin(src) or not s then return false, 'Nicht erlaubt.' end
    local c = FW.pos(src)
    local hier = { x = c.x, y = c.y, z = c.z, w = GetEntityHeading(GetPlayerPed(src)) }
    if feld == 'punkt' and ({ theke = 1, lager = 1, buero = 1, station = 1, garage = 1, garageSpawn = 1 })[wert] then
        if wert == 'garageSpawn' then
            local veh = GetVehiclePedIsIn(GetPlayerPed(src), false)
            if veh ~= 0 then local vc = GetEntityCoords(veh) hier = { x = vc.x, y = vc.y, z = vc.z, w = GetEntityHeading(veh) } end
        end
        s.punkte[wert] = hier
    elseif feld == 'punktEntfernen' and (wert == 'station' or wert == 'garage' or wert == 'garageSpawn') then
        s.punkte[wert] = nil
    elseif feld == 'name' and type(wert) == 'string' and #wert >= 3 then
        s.name = wert:sub(1, 100)
    elseif (feld == 'preis' or feld == 'pacht') and tonumber(wert) then
        s[feld] = math.max(0, math.floor(tonumber(wert)))
    elseif feld == 'loeschen' then
        if not Standorte.frei(s) then return false, 'Erst die Firma entziehen.' end
        if s.shop then return false, 'NPC-Läden können nicht gelöscht werden.' end
        MySQL.query.await('DELETE FROM ds_firmen_standorte WHERE id = ?', { s.id })
        F.standorte[s.id] = nil
        TriggerClientEvent('ds_firmen:client:standortWeg', -1, s.id)
        Audit.log(nil, src, 'team.standort.loeschen', { id = s.id, name = s.name })
        return true, 'Standort gelöscht.'
    else
        return false, 'Unbekanntes Feld.'
    end
    F.standortSpeichern(s)
    local f = F.firmaVonStandort(s)
    if f then Lager.shopAktualisieren(f, s) Lager.garageRegistrieren(f, s) end
    F.senden(s)
    Audit.log(nil, src, 'team.standort.bearbeiten', { id = s.id, feld = feld, wert = type(wert) == 'string' and wert or nil })
    return true, 'Gespeichert.'
end)

lib.callback.register('ds_firmen:server:adminEntziehen', function(src, id)
    local s = F.standorte[tonumber(id) or 0]
    if not FW.istAdmin(src) or not s then return false, 'Nicht erlaubt.' end
    local f = F.firmaVonStandort(s)
    if not f then return false, 'Keine Firma an diesem Standort.' end
    if not F.istHauptsitz(f, s) then
        Standorte.filialeEntfernen(f, s, src, ('vom Team entzogen (%s)'):format(FW.name(src)))
        FW.log(('%s entzieht „%s“ die Filiale %s'):format(FW.name(src), f.name, s.name), { source = src })
        return true, 'Filiale entzogen (Lager und Regal geräumt). Die Firma besteht weiter.'
    end
    F.aufloesen(f, ('vom Team entzogen (%s)'):format(FW.name(src)), true, src)
    FW.log(('%s entzieht Firma „%s“'):format(FW.name(src), f.name), { source = src })
    return true, 'Firma entzogen. Restguthaben ging an den Inhaber.'
end)

---------------------------------------------------------------------------
-- Filialen: weitere Gewerbeflächen einer Firma (Kauf vom Firmenkonto, Rückgabe an die Stadt)
---------------------------------------------------------------------------

---Passende freie Flächen für eine Firma (Typ der Branche)
function Standorte.freieFuer(f)
    return Standorte.freie(F.branche(f).standortTyp)
end

function Standorte.filialeKaufen(src, f, standortId, key)
    local s = F.standorte[tonumber(standortId) or 0]
    if not s or s.typ ~= F.branche(f).standortTyp then return false, 'Diese Gewerbefläche passt nicht zur Branche.' end
    if not Standorte.kaufbar(s) then return false, 'Diese Gewerbefläche ist schon vergeben.' end
    local max = F.branche(f).limits.standorte or 3
    if #F.standorteVon(f) >= max then return false, ('Höchstens %d Gewerbeflächen für diese Branche.'):format(max) end
    Standorte.reserviert[s.id] = true
    local ok, err = Buchhaltung.zahlung(src, f, s.preis, function()
        local gebucht, fehler = Finanzen.buchen({ firma = f, richtung = 'aus', betrag = s.preis, kategorie = 'standort', zweck = ('Kauf Gewerbefläche %s'):format(s.name),
            gegen = { typ = 'staat', name = 'Stadt Los Santos' }, akteur = src, schluessel = key })
        if not gebucht then return false, fehler == 'DOPPELT' and 'Schon gekauft.' or fehler end
        Finanzen.anStaat(s.preis, 'Gewerbefläche', ('%s kauft %s'):format(f.name, s.name), f.name)
        F.besitzerSetzen(s, f)
        if not f.standort and F.branche(f).standortTyp == s.typ and #F.standorteVon(f) == 1 and f.sitzArt ~= 'immobilie' then
            -- Firma ohne Fläche: erste Fläche wird Hauptsitz (Lager, Büro-PC)
            f.standort, f.sitzArt = s.id, 'standort'
            F.speichern(f)
        end
        Lager.einrichtenStandort(f, s)
        return true
    end)
    Standorte.reserviert[s.id] = nil
    if not ok then return false, err end
    F.senden(s)
    F.mitgliederSenden(f)
    Audit.log(f.id, src, 'standorte.kaufen', { name = s.name, betrag = s.preis })
    FW.log(('„%s“ kauft die Gewerbefläche %s für %s (%s)'):format(f.name, s.name, F.money(s.preis), FW.name(src)), { source = src })
    return true, ('%s gehört jetzt zu „%s“. Pacht %s pro Woche.'):format(s.name, f.name, F.money(s.pacht))
end

---Filiale räumen und freigeben (ohne Erstattung – Team/Insolvenz) bzw. mit Rückkauf
function Standorte.filialeEntfernen(f, s, src, grund)
    local ox = exports.ox_inventory
    ox:ClearInventory(F.lagerId(f, s))
    if F.typVonStandort(s).regal then ox:ClearInventory(F.regalId(f, s)) end
    if s.shop then F.uebernommen[s.shop] = nil end
    F.besitzerSetzen(s, nil)
    F.senden(s)
    F.mitgliederSenden(f)
    Audit.log(f.id, src, 'standorte.entfernen', { name = s.name, grund = grund })
end

function Standorte.filialeZurueckgeben(src, f, standortId, key)
    local s = F.standortDerFirma(f, standortId)
    if not s then return false, 'NICHT_GEFUNDEN' end
    if F.istHauptsitz(f, s) then return false, 'Den Hauptsitz gibst du nur mit der ganzen Firma auf.' end
    local b = Lager.bestand(f, s)
    if next(b) then return false, 'Erst Lager und Regal dieser Filiale leeren.' end
    local erloes = math.floor((s.preis or 0) * Config.RueckkaufStadt)
    Standorte.filialeEntfernen(f, s, src, 'zurückgegeben')
    if erloes > 0 then
        Finanzen.buchen({ firma = f, richtung = 'ein', betrag = erloes, kategorie = 'standort', zweck = ('Rückgabe %s'):format(s.name),
            gegen = { typ = 'staat', name = 'Stadt Los Santos' }, akteur = src, schluessel = key })
    end
    FW.log(('„%s“ gibt die Filiale %s zurück (%s)'):format(f.name, s.name, FW.name(src)), { source = src })
    return true, erloes > 0 and ('%s zurückgegeben – %s Rückkauf aufs Firmenkonto.'):format(s.name, F.money(erloes)) or ('%s zurückgegeben.'):format(s.name)
end
