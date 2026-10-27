-- Lieferkette (Phase 8): Für die eigenen Rezepte – was ist im Lager, wie oft reicht es, wo gibt es die Zutaten
-- (Großhandel, Firmen mit Firmenpreis, Firmen, die sie herstellen)? Und umgekehrt: wer braucht die eigenen Waren?
Kette = {}
local F = Firmen
local ox = exports.ox_inventory
local API = F.API

local function label(item) return (ox:Items(item) or {}).label or item end

local function lager(f, item)
    local n = 0
    for _, s in ipairs(F.standorteVon(f)) do n = n + (ox:Search(F.lagerId(f, s), 'count', item) or 0) end
    return n
end

---Rezeptliste eines Firmentyps
local function rezepte(typ) return Config.Rezepte[(Config.Typen[typ] or {}).rezepte or ''] or {} end

---Welche Typen stellen ein Item her bzw. brauchen es?
local hersteller, verbraucher = {}, {}
for typ in pairs(Config.Typen) do
    for _, r in ipairs(rezepte(typ)) do
        hersteller[r.item] = hersteller[r.item] or {}
        hersteller[r.item][typ] = true
        for z in pairs(r.zutaten) do
            verbraucher[z] = verbraucher[z] or {}
            verbraucher[z][typ] = true
        end
    end
end

local function firmenMitTyp(set, ausser)
    local l = {}
    for _, x in pairs(F.liste) do
        if x.id ~= ausser and set and set[x.typ] then l[#l + 1] = { id = x.id, name = x.name, branche = F.branche(x).label } end
    end
    table.sort(l, function(a, b) return a.name < b.name end)
    return l
end

---Großhandelspreis je Stück im eigenen Katalog (nil, wenn es das dort nicht gibt)
local function grosshandel(f, item)
    for _, k in ipairs(Config.Grosshandel[F.typOf(f).katalog or ''] or {}) do
        if k.item == item then return k.preis / k.menge end
    end
end

function Kette.daten(f)
    local angebote = {}
    for _, a in ipairs(Einkauf.lieferanten(f, '')) do
        angebote[a.item] = angebote[a.item] or {}
        table.insert(angebote[a.item], { firma = a.firma, name = a.firmaName, preis = a.preis, lager = a.lager })
    end
    local zutaten, rz = {}, {}
    for i, r in ipairs(rezepte(f.typ)) do
        local moeglich = math.huge
        local z = {}
        for item, n in pairs(r.zutaten) do
            local bestand = lager(f, item)
            moeglich = math.min(moeglich, math.floor(bestand / n))
            z[#z + 1] = { item = item, label = label(item), je = n, bestand = bestand }
            zutaten[item] = true
        end
        table.sort(z, function(a, b) return a.label < b.label end)
        rz[#rz + 1] = { index = i, label = r.label, item = r.item, itemLabel = label(r.item), menge = r.menge, zutaten = z, moeglich = moeglich == math.huge and 0 or moeglich }
    end
    local quellen = {}
    for item in pairs(zutaten) do
        local fa = angebote[item] or {}
        table.sort(fa, function(a, b) return a.preis < b.preis end)
        while #fa > 3 do fa[#fa] = nil end
        quellen[#quellen + 1] = { item = item, label = label(item), bestand = lager(f, item), grosshandel = grosshandel(f, item), angebote = fa,
            hersteller = firmenMitTyp(hersteller[item], f.id) }
    end
    table.sort(quellen, function(a, b) return a.label < b.label end)
    local abnehmer = {}
    local eigene = {}
    for _, r in ipairs(rezepte(f.typ)) do eigene[r.item] = true end
    for item in pairs(eigene) do
        local l = firmenMitTyp(verbraucher[item], f.id)
        if #l > 0 then
            local a = Lager.artikel(f, item)
            abnehmer[#abnehmer + 1] = { item = item, label = label(item), bestand = lager(f, item), b2b = a and a.b2b or nil, firmen = l }
        end
    end
    table.sort(abnehmer, function(a, b) return a.label < b.label end)
    return { rezepte = rz, quellen = quellen, abnehmer = abnehmer, flaechen = #F.standorteVon(f) }
end

API['kette.daten'] = { fn = function(src, f)
    if not (F.darf(src, f, 'lager.ansehen') or F.darf(src, f, 'einkauf.bestellen')) then return false, 'KEIN_RECHT' end
    return true, Kette.daten(f)
end }
