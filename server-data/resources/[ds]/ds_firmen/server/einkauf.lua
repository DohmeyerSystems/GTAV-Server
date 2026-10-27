-- Einkauf: Großhandel (NPC, Lieferung ins Firmenlager, Firmenkonto)
local F = Firmen
local ox = exports.ox_inventory

lib.callback.register('ds_firmen:server:katalog', function(src, firmaId)
    local f = F.firmaFuer(src, firmaId)
    if not f then return end
    local list = {}
    for i, k in ipairs(Config.Grosshandel[F.typOf(f).katalog or ''] or {}) do
        list[#list + 1] = { index = i, item = k.item, label = ox:Items(k.item)?.label or k.item, menge = k.menge, preis = k.preis }
    end
    return { katalog = list, konto = Finanzen.kontostand(f), aufschlag = Config.LieferungAufschlag, min = Config.LieferungMin }
end)

lib.callback.register('ds_firmen:server:bestellen', function(src, firmaId, index, gebinde)
    local f = F.firmaFuer(src, firmaId)
    if not f or not F.darf(src, f, 'einkauf.bestellen') then return false, 'Dafür fehlt dir das Recht.' end
    if not F.standortVon(f) then return false, 'Ohne Gewerbefläche gibt es kein Lager.' end
    local k = (Config.Grosshandel[F.typOf(f).katalog or ''] or {})[tonumber(index) or 0]
    gebinde = F.clamp(math.floor(tonumber(gebinde) or 1), 1, 50)
    if not k or not ox:Items(k.item) then return false end
    local anzahl = k.menge * gebinde
    if not ox:CanCarryItem(F.lagerId(f), k.item, anzahl) then return false, 'Dafür ist im Lager kein Platz.' end
    local ware = k.preis * gebinde
    local lieferung = math.max(Config.LieferungMin, math.floor(ware * Config.LieferungAufschlag))
    local label = ox:Items(k.item).label
    if not Finanzen.abbuchen(f, ware + lieferung, 'Großhandel', ('%dx %s + Lieferung'):format(anzahl, label), 'Großhandel Los Santos', 'einkauf', { akteur = src }) then
        return false, ('Das Firmenkonto reicht nicht (%s).'):format(F.money(ware + lieferung))
    end
    ox:AddItem(F.lagerId(f), k.item, anzahl)
    Audit.log(f.id, src, 'einkauf.bestellen', { item = k.item, anzahl = anzahl, betrag = ware + lieferung })
    FW.log(('„%s“ bestellt %dx %s für %s (%s)'):format(f.name, anzahl, label, F.money(ware + lieferung), FW.name(src)), { source = src })
    return true, ('%dx %s ins Lager geliefert (%s inkl. Lieferung).'):format(anzahl, label, F.money(ware + lieferung))
end)
