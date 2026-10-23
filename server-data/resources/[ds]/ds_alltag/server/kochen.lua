-- Kochen (Server): Zutaten prüfen und abziehen, Ergebnis des Minigames in Qualität umrechnen, Gericht ausgeben

local function notify(src, msg, kind) lib.notify(src, { title = 'Küche', description = msg, type = kind or 'inform', duration = 7000 }) end
local inv = exports.ox_inventory

local laufend = {} -- [src] = { key, portionen, ab, minDauer, zutaten }

---Mindestdauer eines Rezepts (ms) – schützt vor „sofort fertig“
local function minDauer(r)
    local d = 0
    for _, s in ipairs(r.schritte) do
        d = d + (s.dauer or (s.typ == 'schneiden' and (s.n or 4) * 700) or 800)
    end
    return d
end

---Qualität aus dem Minigame-Ergebnis: 0 = angebrannt, sonst 1–3 Sterne
local function bewerten(schritte, ergebnis)
    local summe, n = 0, 0
    for i = 1, #schritte do
        local v = tonumber(type(ergebnis) == 'table' and type(ergebnis.werte) == 'table' and ergebnis.werte[i]) or 0
        summe, n = summe + math.max(0, math.min(1, v)), n + 1
    end
    local schnitt = n > 0 and summe / n or 0
    local heiss = math.max(0, math.min(1, tonumber(type(ergebnis) == 'table' and ergebnis.heiss) or 0))
    if schnitt < Config.Kochen.verbrannt.schnitt or heiss > Config.Kochen.verbrannt.heiss then return 0 end
    return schnitt >= Config.Kochen.sterne[2] and 3 or schnitt >= Config.Kochen.sterne[1] and 2 or 1
end

local function sterne(q) return ('★'):rep(q) .. ('☆'):rep(3 - q) end

-- Für andere Resources (Gastro-Küchen in ds_firmen)
exports('Bewerten', bewerten)
exports('Mindestdauer', function(schritte) return minDauer({ schritte = schritte }) end)
exports('Sterne', sterne)

local function zutatenListe(r, portionen)
    local t = {}
    for item, n in pairs(r.zutaten) do t[item] = n * portionen end
    return t
end

local function zurueck(src, zutaten)
    for item, n in pairs(zutaten) do inv:AddItem(src, item, n) end
end

lib.callback.register('ds_alltag:server:kochenStart', function(src, key, portionen, geraet, ort)
    local r = Config.Rezepte[key]
    if not r or laufend[src] or not r.geraete[geraet] then return false end
    portionen = math.max(1, math.min(Config.Kochen.maxPortionen, math.floor(tonumber(portionen) or 1)))
    -- Gerät muss in Reichweite sein (Position kommt vom Ziel-Menü)
    if type(ort) ~= 'vector3' and type(ort) ~= 'table' then return false end
    if #(GetEntityCoords(GetPlayerPed(src)) - vec3(ort.x + 0.0, ort.y + 0.0, ort.z + 0.0)) > 4.0 then return false, 'Zu weit vom Gerät entfernt.' end
    local zutaten = zutatenListe(r, portionen)
    local fehlt = {}
    for item, n in pairs(zutaten) do
        local hat = inv:Search(src, 'count', item) or 0
        if hat < n then fehlt[#fehlt + 1] = ('%dx %s'):format(n - hat, (inv:Items(item) or {}).label or item) end
    end
    if #fehlt > 0 then return false, 'Es fehlt: ' .. table.concat(fehlt, ', ') end
    if not inv:CanCarryItem(src, r.item, r.menge * portionen) then return false, 'Du kannst das fertige Essen nicht mehr tragen.' end
    for item, n in pairs(zutaten) do
        if not inv:RemoveItem(src, item, n) then return false end
    end
    laufend[src] = { key = key, portionen = portionen, ab = GetGameTimer(), minDauer = minDauer(r), zutaten = zutaten }
    return true, r.schritte
end)

---ergebnis = { abbruch = bool, werte = { 0–1 je Schritt }, heiss = Anteil zu heiß (0–1) }
lib.callback.register('ds_alltag:server:kochenFertig', function(src, ergebnis)
    local l = laufend[src]
    laufend[src] = nil
    if not l or type(ergebnis) ~= 'table' then return false end
    local r = Config.Rezepte[l.key]
    local dauer = GetGameTimer() - l.ab
    if ergebnis.abbruch then
        if dauer < Config.Kochen.abbruchFrist then
            zurueck(src, l.zutaten)
            notify(src, 'Abgebrochen – die Zutaten hast du zurück.')
        else
            notify(src, 'Abgebrochen – die angefangenen Zutaten sind nicht mehr zu gebrauchen.', 'error')
        end
        return true
    end
    if dauer < l.minDauer * 0.8 then return false end

    local q = bewerten(r.schritte, ergebnis)
    local menge = r.menge * l.portionen

    if q == 0 then
        inv:AddItem(src, 'verkohltes_essen', menge)
        notify(src, ('%s ist angebrannt. Du hast %dx verkohltes Essen.'):format(r.label, menge), 'error')
        return true, 0
    end
    local p = exports.qbx_core:GetPlayer(src)
    local koch = p and p.PlayerData.charinfo and p.PlayerData.charinfo.firstname or 'dir'
    local ok = inv:AddItem(src, r.item, menge, {
        qualitaet = q,
        description = ('%s  Selbst gekocht von %s'):format(sterne(q), koch),
    })
    if not ok then
        notify(src, 'Kein Platz im Inventar – das Essen ist leider verloren.', 'error')
        return false
    end
    notify(src, ('%dx %s fertig – %s'):format(menge, r.label, ({ 'essbar.', 'lecker!', 'hervorragend!' })[q]), 'success')
    return true, q
end)

AddEventHandler('playerDropped', function()
    laufend[source] = nil -- Verbindung weg: angefangenes Essen verfällt
end)
