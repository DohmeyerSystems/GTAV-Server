-- Haustiere: kaufen (Korb an der eigenen Position, drinnen oder auf dem Grundstück), füttern, streicheln, Gassi gehen,
-- abgeben. Gespeichert in ds_immobilien.upgrades.haustiere. Hungrige Tiere holt nach einigen Tagen das Tierheim.

local I = ImmoIntern
local H = Config.Haustiere
local money = I.money
local inv = exports.ox_inventory

local ARTEN = {}
for _, a in ipairs(H.arten) do ARTEN[a.id] = a end

local function ob(id) return I.objekte[tonumber(id) or 0] end
local function tiere(o) o.upgrades = o.upgrades or {} o.upgrades.haustiere = o.upgrades.haustiere or {} return o.upgrades.haustiere end
local function finde(o, tid)
    for i, t in ipairs(tiere(o)) do if t.id == tonumber(tid) then return t, i end end
end

local unterwegs = {} -- src -> { immo, tid }

function HaustiereOeffentlich(o)
    local l = o.upgrades and o.upgrades.haustiere
    if not l or #l == 0 then return nil end
    local out = {}
    for _, t in ipairs(l) do
        local a = ARTEN[t.art] or {}
        out[#out + 1] = { id = t.id, art = t.art, tier = a.art, model = a.model, name = t.name, korb = t.korb, satt = math.floor(t.satt or 0), unterwegs = t.unterwegs ~= nil }
    end
    return out
end

local function geaendert(o) I.speichern(o) I.senden(o) end

lib.callback.register('ds_immo:server:tierKaufen', function(src, id, art, name)
    local o = ob(id)
    local a = ARTEN[art]
    if not o or not a or not I.istBewohner(src, o) then return false, 'Nur wer dort wohnt.' end
    if #tiere(o) >= H.max then return false, ('Höchstens %d Haustiere.'):format(H.max) end
    name = type(name) == 'string' and name:gsub('[<>]', ''):sub(1, 24) or a.label
    if #name < 2 then name = a.label end
    local c = I.pedPos(src)
    local bereich
    if I.drinnen[src] == o.id then
        if a.nurGarten then return false, ('Ein %s gehört nach draußen in den Garten.'):format(a.label) end
        bereich = 'innen'
    elseif o.garten and Grenze.enthaelt(o.garten, c) then
        bereich = 'garten'
    else
        return false, 'Stell dich drinnen oder auf deinem Grundstück an die Stelle für den Korb.'
    end
    if not I.bankAbbuchen(src, a.preis, ('%s gekauft'):format(a.label)) then return false, ('Dein Konto reicht nicht (%s).'):format(money(a.preis)) end
    local l = tiere(o)
    local neu = 1
    for _, t in ipairs(l) do neu = math.max(neu, t.id + 1) end
    l[#l + 1] = { id = neu, art = art, name = name, satt = 100, korb = { x = c.x, y = c.y, z = c.z, w = GetEntityHeading(GetPlayerPed(src)), bereich = bereich } }
    geaendert(o)
    I.log(('%s holt %s „%s“ nach %s (#%d)'):format(I.charName(src), a.label, name, o.name, o.id), { source = src })
    return true, ('%s ist eingezogen. Futter gibt es im 24/7.'):format(name)
end)

local function darfTier(src, o) return I.hatSchluessel(src, o) or (GastZugang and GastZugang(src, o)) end

lib.callback.register('ds_immo:server:tierFuettern', function(src, id, tid)
    local o = ob(id)
    local t = o and finde(o, tid)
    if not t or not darfTier(src, o) then return false, 'Nicht dein Tier.' end
    if (t.satt or 0) >= 95 then return false, ('%s ist satt.'):format(t.name) end
    if not inv:RemoveItem(src, H.futter, 1) then return false, 'Du hast kein Haustierfutter (24/7).' end
    t.satt = math.min(100, (t.satt or 0) + H.futterPlus)
    t.leerSeit = nil
    geaendert(o)
    return true, ('%s frisst. Sattheit %d %%.'):format(t.name, math.floor(t.satt))
end)

local gestreichelt = {}
lib.callback.register('ds_immo:server:tierStreicheln', function(src, id, tid)
    local o = ob(id)
    local t = o and finde(o, tid)
    if not t then return false end
    local k = ('%d:%d:%d'):format(src, o.id, t.id)
    if gestreichelt[k] and gestreichelt[k] > os.time() then return true end
    gestreichelt[k] = os.time() + H.streicheln.pauseSek
    local p = I.getPlayer(src)
    if p then p.Functions.SetMetaData('stress', math.max(0, (p.PlayerData.metadata.stress or 0) - H.streicheln.stress)) end
    return true
end)

lib.callback.register('ds_immo:server:tierGassi', function(src, id, tid, an)
    local o = ob(id)
    local t = o and finde(o, tid)
    if not t or not I.hatSchluessel(src, o) then return false, 'Nicht dein Tier.' end
    if an then
        if t.unterwegs then return false, ('%s ist schon unterwegs.'):format(t.name) end
        t.unterwegs = I.cidOf(src)
        unterwegs[src] = { immo = o.id, tid = t.id }
    else
        t.unterwegs = nil
        unterwegs[src] = nil
    end
    I.senden(o)
    return true
end)

lib.callback.register('ds_immo:server:tierVerwalten', function(src, id, tid, aktion, wert)
    local o = ob(id)
    local t, i = o and finde(o, tid)
    if not t or not I.istBewohner(src, o) then return false, 'Nur wer dort wohnt.' end
    if aktion == 'name' then
        wert = type(wert) == 'string' and wert:gsub('[<>]', ''):sub(1, 24) or ''
        if #wert < 2 then return false, 'Name zu kurz.' end
        t.name = wert
    elseif aktion == 'korb' then
        local c = I.pedPos(src)
        local a = ARTEN[t.art] or {}
        if I.drinnen[src] == o.id and not a.nurGarten then t.korb = { x = c.x, y = c.y, z = c.z, w = GetEntityHeading(GetPlayerPed(src)), bereich = 'innen' }
        elseif o.garten and Grenze.enthaelt(o.garten, c) then t.korb = { x = c.x, y = c.y, z = c.z, w = GetEntityHeading(GetPlayerPed(src)), bereich = 'garten' }
        else return false, 'Drinnen oder auf dem Grundstück hinstellen.' end
    elseif aktion == 'abgeben' then
        table.remove(tiere(o), i)
        I.log(('%s gibt %s im Tierheim ab (%s #%d)'):format(I.charName(src), t.name, o.name, o.id), { source = src })
    else
        return false
    end
    geaendert(o)
    return true, aktion == 'abgeben' and ('%s ist jetzt im Tierheim.'):format(t.name) or 'Gespeichert.'
end)

AddEventHandler('playerDropped', function()
    local u = unterwegs[source]
    unterwegs[source] = nil
    local o = u and I.objekte[u.immo]
    local t = o and finde(o, u.tid)
    if t then t.unterwegs = nil I.senden(o) end
end)

-- Hunger (stündlich), Tierheim nach weglaufenTage bei 0 %
CreateThread(function()
    while true do
        Wait(3600000)
        local jetzt = os.time()
        for _, o in pairs(I.objekte) do
            local l = o.upgrades and o.upgrades.haustiere
            if l and #l > 0 then
                local aenderung = false
                for i = #l, 1, -1 do
                    local t = l[i]
                    local alt = math.floor((t.satt or 0) / 10)
                    t.satt = math.max(0, (t.satt or 0) - H.hungerProTag / 24)
                    if t.satt <= 0 then
                        t.leerSeit = t.leerSeit or jetzt
                        if jetzt - t.leerSeit > H.weglaufenTage * 86400 then
                            table.remove(l, i)
                            local b = I.bewohnerCid(o)
                            if b then I.mail(b, 'Tierheim Los Santos', ('%s ist bei uns'):format(t.name),
                                ('%s wurde tagelang nicht gefüttert und ist aus %s weggelaufen. Wir haben das Tier aufgenommen und vermitteln es weiter.'):format(t.name, o.name)) end
                            aenderung = true
                        end
                    end
                    if math.floor(t.satt / 10) ~= alt then aenderung = true end
                end
                if aenderung then I.speichern(o) I.senden(o) end
            end
        end
    end
end)
