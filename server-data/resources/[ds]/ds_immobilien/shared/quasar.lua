-- Quasar-Möbel: Katalog aus qs-housing (shared/quasar_katalog.lua, aus dessen config/furniture.lua erzeugt) und die
-- Möbelpakete in [mlo]/[dlc], die sich über exports['qs-housing']:AddFurniture anmelden (Brücke in server/main.lua).
-- Wandelt Quasar-Einträge in Einträge von Config.Moebel um. Texte: QuasarTexte (shared/quasar_texte.lua).

local KAT = {
    washingmachine = 'bad', toilet = 'bad', toiletpaper = 'bad', toiletbrush = 'bad', shower = 'bad', mirror = 'bad', handtowel = 'bad',
    chair = 'stuhl', table = 'tisch', ['pc-table'] = 'tisch', couchtable = 'tisch', bed = 'bett', bedsidetable = 'bett',
    cooker = 'kueche', dishwasher = 'kueche', fridge = 'kueche', hangingcaninets = 'kueche', hotplate = 'kueche', kitchenetteleft = 'kueche',
    kitchenetteright = 'kueche', knifeblockset = 'kueche', microwave = 'kueche', oven = 'kueche', sink = 'kueche',
    carpet = 'deko', decals = 'deko', wallart = 'deko', doors = 'deko', mirror2 = 'deko',
    climate = 'technik', laptop = 'technik', cleaning = 'technik', tv = 'technik',
    wardrobe = 'lager', sofa = 'sofa', couch = 'sofa', camera = 'sicherheit', light = 'licht', lamp = 'licht',
    bush = 'pflanze', tree = 'pflanze', plant = 'pflanze',
}
local FUNKTION = { shower = 'dusche', toilet = 'toilette', sink = 'waschbecken', cooker = 'herd', oven = 'herd', hotplate = 'herd' }
local GARTEN = { bush = true, tree = true }
-- Drogenlabor, Geld und Ähnliches aus der Deko: eigene Kategorie (Polizei kann es bei Durchsuchungen finden)
local ILLEGAL = { 'kokain', 'meth', 'weed', 'gras', 'coke', 'geld', 'cash', 'money', 'bong', 'drug' }

local function text(s)
    if type(s) ~= 'string' then return '' end
    return (QuasarTexte and QuasarTexte[s]) or s
end

local function illegal(...)
    for _, s in ipairs({ ... }) do
        local l = type(s) == 'string' and s:lower() or ''
        for _, w in ipairs(ILLEGAL) do if l:find(w, 1, true) then return true end end
    end
    return false
end

local function lager(e)
    if type(e) ~= 'table' or e.type ~= 'stash' then return nil end
    local s = type(e.stash) == 'table' and e.stash or {}
    return { slots = math.max(1, math.min(50, math.floor(tonumber(s.slots) or 10))), gewicht = math.max(1000, math.min(500000, math.floor(tonumber(s.maxweight) or 30000))) }
end

---Ein Quasar-Möbel (mit Farbvarianten) → Liste von Config.Moebel-Einträgen
---@param cat string Quasar-Kategorie
---@param item table Quasar-Eintrag { object, price, label, colorlabel, colors, type, stash, img, ... }
---@param nav number|nil Quasar-Navigation (5 = Garten)
---@param bild string|nil Bildpfad/-URL für den Katalog
function QuasarUmwandeln(cat, item, nav, bild)
    if type(item) ~= 'table' or type(item.object) ~= 'string' then return {} end
    local name = text(item.label)
    local kat = KAT[cat] or 'deko'
    if cat == 'decals' and illegal(item.label, name, item.object) then kat = 'hinterzimmer' end
    local garten = GARTEN[cat] or nav == 5 or nil
    local funktion = FUNKTION[cat]
    if cat == 'shower' and item.bath then funktion = 'badewanne' end
    local erstes = name:lower():match('^%S+') or ''
    local function titel(farbe)
        if not farbe or farbe == '' then return name end
        local f = text(farbe)
        -- Variante ist schon ein eigener Name („Kleiner Baum 08“): ohne Dopplung
        if erstes ~= '' and f:lower():find(erstes, 1, true) then return f end
        return ('%s – %s'):format(name, f)
    end
    local function eintrag(obj, preis, farbe, quelle)
        local l = lager(quelle) or lager(item)
        return {
            key = 'qs_' .. obj:lower(), label = titel(farbe), kat = kat,
            model = obj, preis = math.max(1, math.floor(tonumber(preis) or tonumber(item.price) or 100)), img = bild, garten = garten,
            lager = l, kleiderschrank = (quelle.type == 'wardrobe' or item.type == 'wardrobe') or nil, funktion = funktion,
            klima = (cat == 'climate' and not obj:lower():find('fireplace', 1, true)) or nil, kamin = obj:lower():find('fireplace', 1, true) and true or nil,
            teleskop = obj:lower():find('telescope', 1, true) and true or nil, roboter = item.isCleanerRobot or nil, liegen = (item.lieOffset or cat == 'bed') and true or nil, quasar = true,
        }
    end
    local list = {}
    local farben = type(item.colors) == 'table' and item.colors or {}
    list[1] = eintrag(item.object, item.price, #farben > 0 and item.colorlabel or nil, item)
    for _, f in ipairs(farben) do
        if type(f) == 'table' and type(f.object) == 'string' then list[#list + 1] = eintrag(f.object, f.price, f.label, f) end
    end
    return list
end

---Bild aus qs-housing (IMG/…/datei.png) → in html/moebel/ mitgeliefert
local function bildPfad(img)
    if type(img) ~= 'string' then return nil end
    if img:find('^https://') then return img end
    local datei = img:match('([^/]+%.png)$') or img:match('([^/]+%.webp)$')
    return datei and ('moebel/' .. datei) or nil
end

-- Katalog aus qs-housing in Config.Moebel übernehmen (doppelte Modelle nur einmal)
do
    local da = {}
    for _, m in ipairs(Config.Moebel) do if m.model then da[m.model:lower()] = true end end
    for _, k in ipairs(QuasarKatalog or {}) do
        for _, item in ipairs(k.items or {}) do
            for _, e in ipairs(QuasarUmwandeln(k.cat, item, k.nav, bildPfad(item.img))) do
                if not da[e.model:lower()] then
                    da[e.model:lower()] = true
                    Config.Moebel[#Config.Moebel + 1] = e
                end
            end
        end
    end
    QuasarKatalog = nil -- Rohdaten nicht im Speicher halten
end

QuasarBildPfad = bildPfad
