-- Notfallversorgung (Server): Kreislauf jedes Bewusstlosen (Spieler 'p:<id>' oder Übungspuppe 'n:<netId>').
-- Herzrhythmus: sinus (normal) · tachy (Schock: schnell, schwach) · vf (Kammerflimmern) · pea (elektrische Aktivität ohne Puls) · asystolie
-- Der Rhythmus ist für Helfer nicht direkt sichtbar: Puls fühlen, Atmung prüfen, Defibrillator-EKG.
Kreislauf = {}

local N = Config.Notfall
local K = N.kreislauf
local ITEM = N.items
local P = {} -- [key] = Patient

local function jetzt() return os.time() end
local function log(msg, opts) Medical.log('medizin', msg, opts) end
local function notify(src, msg, art) lib.notify(src, { title = 'Notfall', description = msg, type = art or 'inform', duration = 7000 }) end
local function name(src)
    local p = Medical.getPlayer(src)
    return p and ('%s %s'):format(p.PlayerData.charinfo.firstname, p.PlayerData.charinfo.lastname) or GetPlayerName(src)
end

local STILLSTAND = { vf = true, pea = true, asystolie = true }
local BLUTGRUPPEN = { 'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-' }
local DROWNING = { [GetHashKey('WEAPON_DROWNING')] = true, [GetHashKey('WEAPON_DROWNING_IN_VEHICLE')] = true }
local STROM = { [GetHashKey('WEAPON_ELECTRIC_FENCE')] = true }

---------------------------------------------------------------------------
-- Patient: Körperdaten (Spieler: ds_koerper; Puppe: eigene, gleiches Format)
---------------------------------------------------------------------------

local function koerper(p)
    if p.src then
        local ok, z = pcall(function() return exports.ds_koerper:GetZustand(p.src) end)
        return ok and z or { z = {}, blut = 100 }
    end
    return p.koerper
end

local function blutet(z)
    for _, l in pairs(z.z or {}) do for _, v in ipairs(l) do if v.b then return true end end end
    return false
end

local function schwer(z, zone, art, stufe)
    for _, v in ipairs((z.z or {})[zone] or {}) do if v.a == art and v.s >= stufe then return true end end
    return false
end

local function ped(p)
    if p.src then return GetPlayerPed(p.src) end
    local e = NetworkGetEntityFromNetworkId(p.net)
    return e ~= 0 and DoesEntityExist(e) and e or nil
end

local function pulsWert(p, z)
    if p.rhythmus == 'sinus' then return p.basis end
    if p.rhythmus == 'tachy' then return math.min(165, math.floor(108 + math.max(0, K.blutSchock - z.blut) * 2.2 + (blutet(z) and 8 or 0))) end
    return 0
end

local function atmung(p, z)
    if STILLSTAND[p.rhythmus] then return 'keine' end
    if p.rhythmus == 'tachy' or schwer(z, 'kopf', 'schuss', 2) or schwer(z, 'brust', 'schuss', 2) then return 'flach' end
    return 'normal'
end

local function zustandSetzen(p)
    -- für Clients: ansprechbar (Aufhelfen / selbst aufstehen)
    if p.src then Player(p.src).state:set('ds_ansprechbar', p.ansprechbar == true, true)
    else local e = ped(p) if e then Entity(e).state:set('ds_puppe', { ansprechbar = p.ansprechbar == true }, true) end end
end

local function stillstand(p, r)
    p.rhythmus = r
    p.stillstandSeit = p.stillstandSeit or jetzt()
    p.roscSeit, p.stabilSeit, p.ohneHdm = nil, nil, 0
    if p.ansprechbar then p.ansprechbar = false zustandSetzen(p) end
end

local function rosc(p)
    p.rhythmus, p.roscSeit, p.stillstandSeit, p.ohneHdm = 'tachy', jetzt(), nil, 0
    p.letzterRosc = jetzt()
end

local function hdmLaeuft(p) return p.hdm and jetzt() - p.hdm.zeit <= K.hdmWirkt and p.hdm.q >= K.hdmGut end
local function adrenalinWirkt(p) return p.adrenalin and jetzt() - p.adrenalin.zeit <= K.adrenalinMin * 60 end

---Neuer Patient (Spieler wird bewusstlos)
function Kreislauf.neu(src, info)
    local key = 'p:' .. src
    local z = koerper({ src = src })
    local r = 'sinus'
    local ursache = tonumber(info.cause)
    if z.blut < K.blutPea or (ursache and DROWNING[ursache]) then r = 'pea'
    elseif ursache and STROM[ursache] and math.random() < N.start.kfStrom then r = 'vf'
    elseif schwer(z, 'kopf', 'schuss', 3) and math.random() < N.start.kfKopfschuss then r = 'vf'
    elseif schwer(z, 'brust', 'schuss', 2) and math.random() < N.start.kfBrustschuss then r = 'vf'
    elseif z.blut < K.blutSchock or blutet(z) then r = 'tachy' end
    local alt = P[key] -- z. B. wach auf dem Behandlungsplatz: Befunde bleiben
    local p = { key = key, src = src, name = name(src), rhythmus = 'sinus', basis = math.random(68, 92), schocks = 0, ohneHdm = 0, befunde = alt and alt.befunde or {}, seit = jetzt() }
    if STILLSTAND[r] then stillstand(p, r) else p.rhythmus = r end
    P[key] = p
    zustandSetzen(p)
end

function Kreislauf.hat(key) return P[key] ~= nil end

---Wird gerade versorgt? (dann kein automatischer Krankenhaus-Respawn mitten in der Reanimation)
function Kreislauf.inBehandlung(src)
    local p = P['p:' .. src]
    return p ~= nil and p.behandelt ~= nil and jetzt() - p.behandelt < K.behandlungSek
end

function Kreislauf.entfernen(key)
    local p = P[key]
    if not p then return end
    if p.src and Player(p.src).state.ds_aufPlatz then
        -- liegt auf einem Behandlungsplatz: bleibt als wacher Patient (Befunde bleiben erhalten)
        p.wach, p.ansprechbar, p.rhythmus, p.stillstandSeit, p.roscSeit = true, true, 'sinus', nil, nil
        Player(p.src).state:set('ds_ansprechbar', false, true)
        return
    end
    P[key] = nil
    if p.src then Player(p.src).state:set('ds_ansprechbar', false, true) end
end

---------------------------------------------------------------------------
-- Verlauf
---------------------------------------------------------------------------

local function puppeBlutverlust(p, sek)
    local z = p.koerper
    local verlust = 0
    for _, l in pairs(z.z) do
        for _, v in ipairs(l) do if v.b then verlust = verlust + ((N.puppeVerlust or {})[v.a] or 0) * v.s end end
    end
    z.blut = math.max(0, z.blut - verlust * sek / 60)
end

local function schritt(p)
    local t = jetzt()
    local z = koerper(p)
    if not p.src then puppeBlutverlust(p, K.takt) end
    if not STILLSTAND[p.rhythmus] then
        if z.blut < K.blutPea then
            stillstand(p, 'pea')
        else
            -- Rückfall nach Wiederbelebung: Blutung nicht gestoppt und zu wenig Blut
            if p.roscSeit and blutet(z) and z.blut < K.blutSchock and t - p.roscSeit >= K.rueckfallSek then
                stillstand(p, 'pea')
                return
            end
            p.rhythmus = (z.blut < K.blutSchock or blutet(z) or (p.roscSeit and t - p.roscSeit < 120)) and 'tachy' or 'sinus'
            local stabil = not blutet(z) and z.blut >= K.aufwachenBlut
            if stabil then p.stabilSeit = p.stabilSeit or t else p.stabilSeit = nil end
            local an = stabil and t - p.stabilSeit >= K.aufwachenSek
            if an ~= (p.ansprechbar == true) then
                p.ansprechbar = an
                zustandSetzen(p)
                if an and p.src then notify(p.src, 'Du kommst langsam zu dir.', 'success') end
            end
        end
        return
    end
    -- Stillstand: ohne Herzdruckmassage verschlechtert es sich
    if not hdmLaeuft(p) then p.ohneHdm = (p.ohneHdm or 0) + K.takt end
    if p.rhythmus == 'vf' and p.ohneHdm >= K.kammerflimmernMin * 60 then p.rhythmus, p.ohneHdm = 'asystolie', 0
    elseif p.rhythmus == 'pea' and p.ohneHdm >= K.peaMin * 60 then p.rhythmus, p.ohneHdm = 'asystolie', 0 end
end

CreateThread(function()
    while true do
        Wait(K.takt * 1000)
        for key, p in pairs(P) do
            if p.src then
                if not Medical.getPlayer(p.src) or (not p.wach and not Medical.isDowned(p.src)) then P[key] = nil
                elseif not p.wach then schritt(p) end
            elseif not ped(p) then
                P[key] = nil
            else
                schritt(p)
            end
        end
    end
end)

---------------------------------------------------------------------------
-- Prüfungen für Helfer
---------------------------------------------------------------------------

local function darf(src, aktion)
    local r = N.rechte[aktion]
    if r == 'alle' then return true end
    return Medical.isEmsOnDuty(src) or Player(src).state.ds_medtest == true
end

---Patient in Reichweite, Helfer darf die Aktion → p oder nil, Grund
local function patient(src, key, aktion)
    local p = P[tostring(key or '')]
    if not p then return nil, 'Kein Patient.' end
    if p.src == src and not Player(src).state.ds_medtest then return nil, 'Nicht an dir selbst.' end
    local e = ped(p)
    if not e or #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(e)) > N.reichweite + 1.5 then return nil, 'Zu weit entfernt.' end
    if aktion and not darf(src, aktion) then return nil, 'Nur Rettungsdienst/Krankenhaus im Dienst.' end
    if aktion then p.behandelt = jetzt() end
    return p
end

local function menge(src, item)
    local ok, n = pcall(function() return exports.ds_koerper:ItemMenge(src, item) end)
    return ok and tonumber(n) or 0
end
local function nehmen(src, item)
    local ok, r = pcall(function() return exports.ds_koerper:ItemNehmen(src, item) end)
    return ok and r
end

local drossel = {}
local function zuSchnell(src, art, ms)
    local k = src .. art
    local t = GetGameTimer()
    if drossel[k] and t - drossel[k] < ms then return true end
    drossel[k] = t
    return false
end

---Was Umstehende sehen können (kein Rhythmus, keine Zahlen ohne Messung)
local function sichtbar(p)
    local z = koerper(p)
    local zonen = {}
    for zone, l in pairs(z.z or {}) do
        local max, b = 0, false
        for _, v in ipairs(l) do max = math.max(max, v.s) if v.b then b = true end end
        zonen[zone] = { stufe = max, blutet = b, anzahl = #l }
    end
    return { zonen = zonen, blutet = blutet(z), ansprechbar = p.ansprechbar == true, befunde = p.befunde,
        tot = p.rhythmus == 'asystolie' and p.stillstandSeit and jetzt() - p.stillstandSeit >= K.todNachMin * 60 or false }
end

---Daten für Menü und Patientenansicht
lib.callback.register('ds_medical:server:notfallInfo', function(src, key)
    local p, grund = patient(src, key)
    if not p then return nil, grund end
    local info = sichtbar(p)
    info.name = p.src and p.name or 'Übungspuppe'
    info.puppe = p.src == nil
    info.wach = p.wach == true
    info.blutgruppe = p.befunde.blutgruppe and p.befunde.blutgruppe.wert or nil
    info.rechte = {}
    for aktion in pairs(N.rechte) do info.rechte[aktion] = darf(src, aktion) end
    info.material = {}
    for k, item in pairs(ITEM) do info.material[k] = menge(src, item) end
    -- Verletzungen mit passenden Behandlungen (nur Personal: genaue Liste)
    if darf(src, 'behandeln') then
        local z = koerper(p)
        local ok, beh = pcall(function() return exports.ds_koerper:BehandlungenFuer(src, p.src) end)
        info.verletzungen = {}
        for zone, l in pairs(z.z or {}) do
            for i, v in ipairs(l) do info.verletzungen[#info.verletzungen + 1] = { zone = zone, index = i, art = v.a, stufe = v.s, blutet = v.b, versorgt = v.v, gips = v.g,
                projektil = v.p == true and v.r == true or nil, geroentgt = v.r == true } end
        end
        info.behandlungen = ok and beh or {}
    end
    if Kreislauf.infoErweitern then Kreislauf.infoErweitern(src, p, info) end
    return info
end)

---------------------------------------------------------------------------
-- Puls und Atmung (Erste Hilfe)
---------------------------------------------------------------------------

lib.callback.register('ds_medical:server:pulsDaten', function(src, key)
    local p, grund = patient(src, key, 'puls')
    if not p then return nil, grund end
    local z = koerper(p)
    local puls = pulsWert(p, z)
    -- Handgelenk: bei Schock nicht tastbar; Stärke für die Kurve unter den Fingern
    return { puls = puls, carotis = puls > 0, radialis = puls > 0 and z.blut >= K.blutRadialis,
        staerke = puls == 0 and 0 or math.max(0.25, math.min(1, z.blut / 100)) }
end)

lib.callback.register('ds_medical:server:pulsBefund', function(src, key, wert, ort)
    local p = patient(src, key, 'puls')
    if not p then return false end
    wert = math.max(0, math.min(250, math.floor(tonumber(wert) or 0)))
    p.befunde.puls = { wert = wert, ort = ort == 'radialis' and 'Handgelenk' or 'Halsschlagader', zeit = jetzt(), von = name(src) }
    return true
end)

lib.callback.register('ds_medical:server:atmungDaten', function(src, key)
    local p, grund = patient(src, key, 'atmung')
    if not p then return nil, grund end
    local a = atmung(p, koerper(p))
    return { atmung = a, frequenz = a == 'normal' and math.random(12, 18) or a == 'flach' and math.random(24, 32) or 0 }
end)

lib.callback.register('ds_medical:server:atmungBefund', function(src, key, wert)
    local p = patient(src, key, 'atmung')
    if not p or (wert ~= 'normal' and wert ~= 'flach' and wert ~= 'keine') then return false end
    p.befunde.atmung = { wert = wert, zeit = jetzt(), von = name(src) }
    return true
end)

---------------------------------------------------------------------------
-- Blutung stillen (Erste Hilfe, Verband)
---------------------------------------------------------------------------

local blutungLaeuft = {} -- [src] = { key, zone, start }

lib.callback.register('ds_medical:server:blutungStart', function(src, key)
    local p, grund = patient(src, key, 'blutung')
    if not p then return nil, grund end
    if menge(src, ITEM.verband) < 1 then return nil, 'Du brauchst einen Verband.' end
    local z = koerper(p)
    local best, stufe
    for zone, l in pairs(z.z or {}) do
        for _, v in ipairs(l) do
            if v.b and (not stufe or v.s > stufe) then best, stufe = zone, v.s end
        end
    end
    if not best then return nil, 'Es blutet nirgends stark.' end
    blutungLaeuft[src] = { key = p.key, zone = best, start = GetGameTimer() }
    return { zone = best, stufe = stufe }
end)

lib.callback.register('ds_medical:server:blutungFertig', function(src, key, erfolg)
    local b = blutungLaeuft[src]
    blutungLaeuft[src] = nil
    local p = patient(src, key, 'blutung')
    if not b or not p or b.key ~= p.key then return false end
    if GetGameTimer() - b.start < 2500 then return false end
    if not erfolg then return true, false end
    if not nehmen(src, ITEM.verband) then return false, 'Kein Verband mehr.' end
    if p.src then
        exports.ds_koerper:BlutungStoppen(p.src, b.zone)
    else
        for _, v in ipairs(p.koerper.z[b.zone] or {}) do v.b = false end
    end
    log(('%s stillt eine Blutung (%s) bei %s'):format(name(src), b.zone, p.name or 'Puppe'), { source = src, target = p.src })
    return true, true
end)

---------------------------------------------------------------------------
-- Herzdruckmassage (Erste Hilfe): je Zyklus (30:2) eine Qualität 0–1
---------------------------------------------------------------------------

lib.callback.register('ds_medical:server:hdmZyklus', function(src, key, q)
    local p, grund = patient(src, key, 'hdm')
    if not p then return false, grund end
    if zuSchnell(src, 'hdm', 11000) then return false end
    q = math.max(0, math.min(1, tonumber(q) or 0))
    p.hdm = { zeit = jetzt(), q = q, von = src }
    local z = koerper(p)
    if q >= K.hdmGut then
        local ursacheBehoben = z.blut >= K.blutSchock and not blutet(z)
        if p.rhythmus == 'pea' and ursacheBehoben then
            if math.random() < (adrenalinWirkt(p) and K.peaRosc or K.ohneAdrenalin) then rosc(p) end
        elseif p.rhythmus == 'asystolie' and adrenalinWirkt(p) then
            local r = math.random()
            if r < K.asysRosc and ursacheBehoben then rosc(p)
            elseif r < K.asysRosc + K.asysZuKf then p.rhythmus = 'vf' end
        end
        if p.roscSeit and p.roscSeit == jetzt() then
            log(('Herzdruckmassage: Kreislauf wieder da (%s)'):format(p.name or 'Puppe'), { source = src, target = p.src })
        end
    end
    -- Rückmeldung an den Helfer: Kreislauf zurück bzw. gar kein Stillstand → Massage beenden
    return true, { q = q, rosc = p.roscSeit ~= nil and p.roscSeit == jetzt(), stillstand = STILLSTAND[p.rhythmus] == true }
end)

---------------------------------------------------------------------------
-- Defibrillator, Adrenalin, Infusion (Rettungsdienst)
---------------------------------------------------------------------------

local EKG_FREQ = { pea = 38 }

lib.callback.register('ds_medical:server:defiAnalyse', function(src, key)
    local p, grund = patient(src, key, 'defi')
    if not p then return nil, grund end
    if menge(src, ITEM.defi) < 1 then return nil, 'Kein Defibrillator dabei (oder im Rucksack).' end
    local z = koerper(p)
    local hf = pulsWert(p, z)
    return { rhythmus = p.rhythmus, frequenz = hf > 0 and hf or (EKG_FREQ[p.rhythmus] or 0), schock = p.rhythmus == 'vf',
        seit = p.stillstandSeit and jetzt() - p.stillstandSeit or 0, schocks = p.schocks }
end)

lib.callback.register('ds_medical:server:defiSchock', function(src, key, energie)
    local p, grund = patient(src, key, 'defi')
    if not p then return nil, grund end
    if menge(src, ITEM.defi) < 1 then return nil, 'Kein Defibrillator dabei.' end
    if zuSchnell(src, 'schock', 8000) then return nil, 'Gerät lädt noch.' end
    p.schocks = p.schocks + 1
    if p.rhythmus == 'vf' then
        local minuten = p.stillstandSeit and (jetzt() - p.stillstandSeit) / 60 or 0
        local chance = K.schock + (hdmLaeuft(p) and K.schockHdm or 0) + (adrenalinWirkt(p) and K.schockAdrenalin or 0)
            - math.max(0, minuten - 6) * K.schockJeMinute + ((tonumber(energie) or 150) >= 200 and 0.05 or 0)
        if math.random() < math.max(0.08, math.min(0.85, chance)) then
            rosc(p)
            log(('%s defibrilliert %s erfolgreich (%d. Schock)'):format(name(src), p.name or 'Puppe', p.schocks), { source = src, target = p.src })
            if p.src and GetResourceState('ds_karriere') == 'started' then exports.ds_karriere:Aufgabe(src, 'einsatz') end
        end
    end
    -- Schock auf nicht schockbaren Rhythmus: keine Wirkung (wie in echt; das Gerät hatte davon abgeraten)
    local z = koerper(p)
    local hf = pulsWert(p, z)
    return { rhythmus = p.rhythmus, frequenz = hf > 0 and hf or (EKG_FREQ[p.rhythmus] or 0), schock = p.rhythmus == 'vf', schocks = p.schocks }
end)

lib.callback.register('ds_medical:server:adrenalin', function(src, key)
    local p, grund = patient(src, key, 'adrenalin')
    if not p then return false, grund end
    if p.adrenalin and jetzt() - p.adrenalin.zeit < K.adrenalinAbstand then
        return false, ('Letzte Gabe vor %d s – frühestens alle 3–5 Minuten.'):format(jetzt() - p.adrenalin.zeit)
    end
    if not STILLSTAND[p.rhythmus] and (p.befunde.puls == nil or (p.befunde.puls.wert or 0) > 0) then
        -- bei tastbarem Puls kein Reanimations-Adrenalin (würde ein echter Notfallsanitäter nicht geben)
        return false, 'Adrenalin 1 mg gibt es nur bei Herz-Kreislauf-Stillstand. Erst Puls prüfen.'
    end
    if not nehmen(src, ITEM.adrenalin) then return false, 'Kein Adrenalin dabei.' end
    p.adrenalin = { zeit = jetzt(), anzahl = (p.adrenalin and p.adrenalin.anzahl or 0) + 1 }
    log(('%s gibt %s Adrenalin (%d. Gabe)'):format(name(src), p.name or 'Puppe', p.adrenalin.anzahl), { source = src, target = p.src })
    return true, ('Adrenalin 1 mg gegeben (%d. Gabe).'):format(p.adrenalin.anzahl)
end)

lib.callback.register('ds_medical:server:infusion', function(src, key)
    local p, grund = patient(src, key, 'infusion')
    if not p then return false, grund end
    if not nehmen(src, ITEM.infusion) then return false, 'Keine Infusion dabei.' end
    local menge_ = 35
    if p.src then exports.ds_koerper:Blut(p.src, menge_) else p.koerper.blut = math.min(100, p.koerper.blut + menge_) end
    log(('%s gibt %s eine Infusion'):format(name(src), p.name or 'Puppe'), { source = src, target = p.src })
    return true, 'Infusion läuft: Volumen ersetzt.'
end)

---------------------------------------------------------------------------
-- Behandlung einzelner Verletzungen (Personal), Aufhelfen, Leichensack
---------------------------------------------------------------------------

lib.callback.register('ds_medical:server:behandeln', function(src, key, beh, zone, index)
    local p, grund = patient(src, key, 'behandeln')
    if not p then return false, grund end
    if p.src then return exports.ds_koerper:Behandeln(src, p.src, beh, zone, index) end
    -- Puppe: vereinfacht – Material wird verbraucht, Verletzung gilt als versorgt
    local liste = p.koerper.z[zone]
    local v = liste and liste[tonumber(index) or 0]
    if not v then return false, 'Diese Verletzung gibt es nicht mehr.' end
    local ok, beh_ = pcall(function() return exports.ds_koerper:BehandlungenFuer(src, nil) end)
    local item
    for _, b in ipairs(ok and beh_ or {}) do if b.key == beh then item = b.item end end
    if not item or not nehmen(src, item) then return false, 'Material fehlt.' end
    v.v, v.b = true, false
    return true, 'Versorgt.'
end)

local function aufwecken(p, helfer)
    if p.src then
        Medical.revive(p.src)
        notify(p.src, helfer and ('%s hilft dir auf.'):format(name(helfer)) or 'Du stehst langsam auf.', 'success')
        log(helfer and ('%s hilft %s auf'):format(name(helfer), p.name) or ('%s steht selbst auf'):format(p.name), { source = helfer, target = p.src })
        if helfer and Medical.isEmsOnDuty(helfer) and GetResourceState('ds_karriere') == 'started' then exports.ds_karriere:Aufgabe(helfer, 'einsatz') end
    else
        P[p.key] = nil
        TriggerClientEvent('ds_medical:client:puppeAuf', -1, p.net)
        local e = ped(p)
        SetTimeout(20000, function() if e and DoesEntityExist(e) then DeleteEntity(e) end end)
    end
end

lib.callback.register('ds_medical:server:aufhelfen', function(src, key)
    local p, grund = patient(src, key, 'aufhelfen')
    if not p then return false, grund end
    if p.wach then return false, 'Der Patient ist wach – vom Platz nehmen.' end
    if not p.ansprechbar then return false, 'Der Patient reagiert nicht – erst Kreislauf und Blutung versorgen.' end
    aufwecken(p, src)
    return true
end)

RegisterNetEvent('ds_medical:server:aufstehen', function()
    local src = source
    local p = P['p:' .. src]
    if p and p.ansprechbar then aufwecken(p, nil) end
end)

lib.callback.register('ds_medical:server:leichensack', function(src, key)
    local p, grund = patient(src, key, 'leichensack')
    if not p then return false, grund end
    if not sichtbar(p).tot then return false, ('Tod erst feststellbar nach %d Minuten Asystolie ohne Erfolg der Reanimation.'):format(K.todNachMin) end
    if not nehmen(src, ITEM.leichensack) then return false, 'Kein Leichensack dabei.' end
    log(('%s stellt den Tod von %s fest (Leichensack)'):format(name(src), p.name or 'Puppe'), { source = src, target = p.src })
    TriggerClientEvent('ds_medical:client:leichensack', -1, p.src and ('p:' .. p.src) or ('n:' .. p.net), p.src and NetworkGetNetworkIdFromEntity(GetPlayerPed(p.src)) or p.net)
    if p.src then
        local s = p.src
        P[p.key] = nil
        SetTimeout(6000, function() if Medical.isDowned(s) then Medical.respawnKrankenhaus(s, 'Tod festgestellt') end end)
    else
        local e = ped(p)
        P[p.key] = nil
        SetTimeout(30000, function() if e and DoesEntityExist(e) then DeleteEntity(e) end end)
    end
    return true
end)

---------------------------------------------------------------------------
-- Übungspuppe (Team): /notfallpuppe <szenario> | weg
---------------------------------------------------------------------------

local puppeAnfrage = {} -- [src] = szenario

lib.addCommand('notfallpuppe', {
    help = 'Übungspatient vor dir: stabil, blutung, kammerflimmern, pea, asystolie – oder „weg“',
    params = { { name = 'szenario', type = 'string', help = 'stabil | blutung | kammerflimmern | pea | asystolie | weg', optional = true } },
    restricted = N.puppe.recht,
}, function(src, args)
    local s = args.szenario or 'blutung'
    if s == 'weg' then
        for key, p in pairs(P) do
            if p.net and p.ersteller == src then local e = ped(p) if e then DeleteEntity(e) end P[key] = nil end
        end
        return notify(src, 'Deine Übungspuppen sind weg.')
    end
    if not N.szenarien[s] then return notify(src, 'Unbekanntes Szenario.', 'error') end
    puppeAnfrage[src] = s
    TriggerClientEvent('ds_medical:client:puppe', src, N.puppe.model)
end)

lib.callback.register('ds_medical:server:puppeAnmelden', function(src, net)
    local s = puppeAnfrage[src]
    puppeAnfrage[src] = nil
    local sz = s and N.szenarien[s]
    local e = sz and NetworkGetEntityFromNetworkId(tonumber(net) or 0)
    if not e or e == 0 or not DoesEntityExist(e) then return false end
    local z = { z = {}, blut = sz.blut }
    for _, v in ipairs(sz.verletzungen) do
        z.z[v[1]] = z.z[v[1]] or {}
        table.insert(z.z[v[1]], { a = v[2], s = v[3], b = v[2] == 'schuss' or v[2] == 'schnitt', v = false, t = jetzt(), p = v[2] == 'schuss' or nil })
    end
    local p = { key = 'n:' .. net, net = net, ersteller = src, koerper = z, rhythmus = 'sinus', basis = math.random(68, 92), schocks = 0, ohneHdm = 0,
        befunde = {}, seit = jetzt(), name = 'Übungspuppe', blutgruppe = BLUTGRUPPEN[math.random(#BLUTGRUPPEN)] }
    if STILLSTAND[sz.rhythmus] then stillstand(p, sz.rhythmus) else p.rhythmus = sz.rhythmus end
    P[p.key] = p
    zustandSetzen(p)
    notify(src, ('Übungspuppe: %s.'):format(sz.label), 'success')
    return true
end)

---Übungspatient an einem Ort (ds_uebung): src erzeugt den Ped, der Server führt ihn als Patient
---@param ziel vector3?
exports('PuppeAnfordern', function(src, szenario, ziel)
    if not N.szenarien[szenario] then return false end
    puppeAnfrage[src] = szenario
    TriggerClientEvent('ds_medical:client:puppe', src, N.puppe.model, ziel)
    return true
end)

exports('PuppenSzenarien', function()
    local l = {}
    for k, v in pairs(N.szenarien) do l[k] = v.label end
    return l
end)

AddEventHandler('playerDropped', function()
    local src = source
    blutungLaeuft[src], puppeAnfrage[src] = nil, nil
    for k in pairs(drossel) do if k:find('^' .. src .. '%a') then drossel[k] = nil end end
end)

exports('Kreislauf', function(src) local p = P['p:' .. src] return p and { rhythmus = p.rhythmus, ansprechbar = p.ansprechbar } end)

---------------------------------------------------------------------------
-- Für die Klinik (server/klinik.lua): wache Patienten am Behandlungsplatz, Vitalwerte, Helfer
---------------------------------------------------------------------------

---Wacher Spieler liegt auf einem Behandlungsplatz → wird als Patient geführt (Sinus, ansprechbar)
function Kreislauf.wach(src)
    local key = 'p:' .. src
    if P[key] then return P[key] end
    P[key] = { key = key, src = src, name = name(src), rhythmus = 'sinus', basis = math.random(68, 92), schocks = 0, ohneHdm = 0,
        befunde = {}, seit = jetzt(), wach = true, ansprechbar = true }
    return P[key]
end

function Kreislauf.wachEnde(src)
    local p = P['p:' .. src]
    if p and p.wach then P['p:' .. src] = nil end
end

---Vitalwerte für Monitor/OP: Herzfrequenz, SpO2, Blutdruck (geschätzt aus Rhythmus und Blutvolumen)
function Kreislauf.vital(p)
    local z = koerper(p)
    local hf = pulsWert(p, z)
    if STILLSTAND[p.rhythmus] then return { hf = 0, spo2 = 0, sys = 0, dia = 0, rhythmus = p.rhythmus, blut = z.blut } end
    local b = z.blut
    local sys = math.floor(math.max(60, math.min(135, 62 + b * 0.62)) + 0.5)
    local spo2 = math.floor(math.max(78, math.min(99, 80 + b * 0.19)) + 0.5)
    return { hf = hf, spo2 = spo2, sys = sys, dia = math.floor(sys * 0.62 + 0.5), rhythmus = p.rhythmus, blut = b }
end

Kreislauf._ = {
    P = P, koerper = koerper, patient = patient, darf = darf, menge = menge, nehmen = nehmen, name = name, log = log,
    notify = notify, ped = ped, stillstand = STILLSTAND, jetzt = jetzt, adrenalinWirkt = adrenalinWirkt,
}
