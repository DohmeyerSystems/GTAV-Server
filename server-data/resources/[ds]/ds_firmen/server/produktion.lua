-- Herstellung (Zutaten aus dem eigenen Inventar, Mindestzeit serverseitig, Gastro mit Koch-Minispiel aus ds_alltag)
local F = Firmen
local ox = exports.ox_inventory
local herstellung = {} -- [src] = { firma, index, anzahl, start, ab, spiel }

local function rezeptVon(f, index) return (Config.Rezepte[F.typOf(f).rezepte or ''] or {})[tonumber(index) or 0] end

local function genugZutaten(src, r, anzahl)
    for item, n in pairs(r.zutaten) do
        if (ox:Search(src, 'count', item) or 0) < n * anzahl then return false, item end
    end
    return true
end

lib.callback.register('ds_firmen:server:herstellenStart', function(src, firmaId, index, anzahl)
    local f = F.firmaFuer(src, firmaId)
    local r = f and rezeptVon(f, index)
    anzahl = F.clamp(math.floor(tonumber(anzahl) or 1), 1, Config.MaxProDurchgang)
    if not r or not F.darf(src, f, 'produktion.herstellen') then return false, 'Dafür fehlt dir das Recht.' end
    if F.dienst[src] ~= f.id then return false, 'Nur im Dienst.' end
    if not F.nahAnPunkt(src, F.standortVon(f), 'station', 4.0) then return false, 'Nur am Arbeitsplatz.' end
    local ok, fehlt = genugZutaten(src, r, anzahl)
    if not ok then return false, ('Dir fehlt: %s (Lager → ins eigene Inventar nehmen).'):format(ox:Items(fehlt)?.label or fehlt) end
    local spiel = r.schritte ~= nil and FW.started('ds_alltag')
    herstellung[src] = { firma = f.id, index = tonumber(index), anzahl = anzahl, start = os.time(), ab = GetGameTimer(), spiel = spiel }
    return true, r.dauer * anzahl, spiel and r.schritte or nil
end)

lib.callback.register('ds_firmen:server:herstellen', function(src, ergebnis)
    local h = herstellung[src]
    herstellung[src] = nil
    local f = h and F.liste[h.firma]
    local r = f and rezeptVon(f, h.index)
    if not r then return false end
    if h.spiel then
        if type(ergebnis) ~= 'table' or ergebnis.abbruch then return false, 'Abgebrochen – die Zutaten hast du noch.' end
        local min = exports.ds_alltag:Mindestdauer(r.schritte) * 0.8 + (h.anzahl - 1) * 800
        if GetGameTimer() - h.ab < min then return false, 'Zu schnell.' end
    elseif os.time() - h.start < (r.dauer * h.anzahl) / 1000 - 2 then return false, 'Zu schnell.' end
    if not F.nahAnPunkt(src, F.standortVon(f), 'station', 5.0) then return false, 'Du hast den Arbeitsplatz verlassen.' end
    local ok, fehlt = genugZutaten(src, r, h.anzahl)
    if not ok then return false, ('Dir fehlt: %s.'):format(ox:Items(fehlt)?.label or fehlt) end
    local menge = r.menge * h.anzahl
    if not ox:CanCarryItem(src, r.item, menge) then return false, 'Du kannst das nicht mehr tragen.' end
    for item, n in pairs(r.zutaten) do ox:RemoveItem(src, item, n * h.anzahl) end
    if h.spiel then
        local q = exports.ds_alltag:Bewerten(r.schritte, ergebnis)
        if q == 0 then
            ox:AddItem(src, 'verkohltes_essen', menge)
            return false, ('Angebrannt – %dx verkohltes Essen. Die Zutaten sind weg.'):format(menge)
        end
        ox:AddItem(src, r.item, menge, { qualitaet = q, description = ('%s  Zubereitet bei %s'):format(exports.ds_alltag:Sterne(q), f.name) })
        return true, ('%dx %s – %s'):format(menge, ox:Items(r.item)?.label or r.item, ({ 'essbar.', 'gut.', 'hervorragend!' })[q])
    end
    ox:AddItem(src, r.item, menge)
    return true, ('%dx %s hergestellt.'):format(menge, ox:Items(r.item)?.label or r.item)
end)

AddEventHandler('playerDropped', function() herstellung[source] = nil end)
