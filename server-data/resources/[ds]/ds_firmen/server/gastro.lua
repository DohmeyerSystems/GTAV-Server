-- Gastronomie (Modul 'gastro'): Speisekarte (Artikel „auf der Karte“), Bons am Tisch, Küche, Servieren, Abrechnen.
-- Ablauf: Kellner nimmt auf (offen) → Küche bereitet zu (zubereitung) → fertig (Gerichte vom Koch oder aus dem Lager reserviert)
--         → Kellner serviert (Ware zum Gast) → Tisch abrechnen (Kasse oder Rechnung) → bezahlt/abgerechnet. Storno vor dem Servieren.
Gastro = {}
local F = Firmen
local API = F.API
local ox = exports.ox_inventory
local G = Config.Gastro

local function label(item) return ox:Items(item)?.label or item end

---Speisekarte der Firma (sortiert nach Kategorie)
function Gastro.karte(f)
    local reihenfolge = {}
    for i, k in ipairs(G.kategorien) do reihenfolge[k.key] = i end
    local l = {}
    for item, a in pairs(f.artikel or {}) do
        if a.karte and (tonumber(a.vk) or 0) > 0 then
            l[#l + 1] = { item = item, label = label(item), preis = a.vk, kategorie = a.kategorie or G.kategorien[1].key }
        end
    end
    table.sort(l, function(a, b)
        local ra, rb = reihenfolge[a.kategorie] or 99, reihenfolge[b.kategorie] or 99
        return ra == rb and a.label < b.label or ra < rb
    end)
    return l
end

---Fläche der Firma, an der der Spieler gerade arbeitet (nächste in Reichweite)
local function arbeitsort(src, f)
    local bester, abstand
    for _, s in ipairs(F.standorteVon(f)) do
        for _, p in pairs(s.punkte) do
            local d = #(FW.pos(src) - F.v3(p))
            if d <= G.radiusStandort and (not abstand or d < abstand) then bester, abstand = s, d end
        end
    end
    return bester
end
Gastro.arbeitsort = arbeitsort

local function imDienstVorOrt(src, f)
    if F.dienst[src] ~= f.id then return nil, 'Nur im Dienst.' end
    local s = arbeitsort(src, f)
    if not s then return nil, 'Nur in eurem Lokal.' end
    return s
end

local function bon(f, id)
    local b = MySQL.single.await('SELECT * FROM ds_firmen_bons WHERE id = ? AND firma = ?', { tonumber(id) or 0, f.id })
    if b then b.positionen, b.bereit = F.dec(b.positionen) or {}, F.dec(b.bereit) end
    return b
end

local function wechsel(b, von, nach, extra)
    local set, p = 'status = ?', { nach }
    for k, v in pairs(extra or {}) do set = set .. (', %s = ?'):format(k) p[#p + 1] = v end
    p[#p + 1], p[#p + 2] = b.id, von
    return MySQL.update.await(('UPDATE ds_firmen_bons SET %s WHERE id = ? AND status = ?'):format(set), p) == 1
end

---Personal im Dienst benachrichtigen, damit Küchenmonitor und Service neu laden
function Gastro.melden(f, text, nurRecht)
    for src, id in pairs(F.dienst) do
        if id == f.id then
            TriggerClientEvent('ds_firmen:client:gastro', src, f.id)
            if text and (not nurRecht or F.darf(src, f, nurRecht)) then FW.notify(src, text, 'inform') end
        end
    end
end

---------------------------------------------------------------------------
-- Aufnehmen
---------------------------------------------------------------------------

function Gastro.aufnehmen(src, f, d)
    local s, err = imDienstVorOrt(src, f)
    if not s then return false, err end
    local tisch = Validierung.zahl(d.tisch, 1, G.maxTisch)
    if not tisch then return false, ('Tischnummer 1–%d.'):format(G.maxTisch) end
    if type(d.positionen) ~= 'table' or #d.positionen == 0 then return false, 'Mindestens ein Gericht oder Getränk.' end
    if #d.positionen > G.maxPositionen then return false, ('Höchstens %d Positionen je Bon.'):format(G.maxPositionen) end
    local pos, summe = {}, 0
    for _, p in ipairs(d.positionen) do
        local item = type(p) == 'table' and type(p.item) == 'string' and p.item or nil
        local a = item and Lager.artikel(f, item)
        local menge = Validierung.zahl(type(p) == 'table' and p.menge, 1, 50)
        if not a or not a.karte or (tonumber(a.vk) or 0) <= 0 then return false, 'Das steht nicht auf der Speisekarte.' end
        if not menge then return false, 'Menge 1–50.' end
        pos[#pos + 1] = { item = item, label = label(item), menge = menge, preis = a.vk, notiz = Validierung.text(p.notiz, 1, 60) }
        summe = summe + menge * a.vk
    end
    local gastCid, gastName
    local gast = tonumber(d.gast)
    if gast then
        if gast == src or not FW.spieler(gast) or #(FW.pos(src) - FW.pos(gast)) > G.radiusGast then return false, 'Der Gast muss am Tisch sein.' end
        gastCid, gastName = FW.cid(gast), FW.name(gast)
    end
    local offen = MySQL.scalar.await("SELECT COUNT(*) FROM ds_firmen_bons WHERE firma = ? AND status IN ('offen', 'zubereitung', 'fertig')", { f.id }) or 0
    if offen >= G.maxOffen then return false, 'Zu viele offene Bons – erst abarbeiten.' end
    local id = MySQL.insert.await('INSERT INTO ds_firmen_bons (firma, standort, tisch, gast, gast_name, positionen, summe, kellner, kellner_name) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        { f.id, s.id, tisch, gastCid, gastName, json.encode(pos), summe, FW.cid(src), FW.name(src) })
    Gastro.melden(f, ('Neuer Bon #%d – Tisch %d (%s)'):format(id, tisch, s.name), 'gastro.kueche')
    Audit.log(f.id, src, 'gastro.bon', { id = id, name = ('Tisch %d'):format(tisch), betrag = summe })
    return true, ('Bon #%d für Tisch %d an die Küche (%s).'):format(id, tisch, F.money(summe)), id
end

---------------------------------------------------------------------------
-- Küche und Service
---------------------------------------------------------------------------

---Gerichte für einen Bon bereitstellen: zuerst aus dem Inventar des Kochs (frisch gekocht), Rest aus Lager/Regal der Fläche.
---Alles oder nichts. → bereit = { { item, menge, quelle = 'koch'|'lager'|'regal' } } | nil, fehler
local function bereitstellen(src, f, s, positionen)
    local bedarf = {}
    for _, p in ipairs(positionen) do bedarf[p.item] = (bedarf[p.item] or 0) + p.menge end
    local plan = {}
    for item, n in pairs(bedarf) do
        local rest = n
        local quellen = { { 'koch', src }, { 'lager', F.lagerId(f, s) } }
        if F.typVonStandort(s).regal then quellen[#quellen + 1] = { 'regal', F.regalId(f, s) } end
        for _, q in ipairs(quellen) do
            if rest > 0 then
                local da = math.min(rest, ox:Search(q[2], 'count', item) or 0)
                if da > 0 then plan[#plan + 1] = { item = item, menge = da, quelle = q[1], inv = q[2] } rest = rest - da end
            end
        end
        if rest > 0 then return nil, ('Es fehlt: %dx %s (erst zubereiten oder einlagern).'):format(rest, label(item)) end
    end
    local genommen = {}
    for _, x in ipairs(plan) do
        if not ox:RemoveItem(x.inv, x.item, x.menge) then
            for _, g in ipairs(genommen) do ox:AddItem(g.inv, g.item, g.menge) end
            return nil, 'Entnahme fehlgeschlagen – nichts wurde verbraucht.'
        end
        genommen[#genommen + 1] = x
    end
    local bereit = {}
    for _, x in ipairs(genommen) do bereit[#bereit + 1] = { item = x.item, menge = x.menge, quelle = x.quelle } end
    return bereit
end

---Reservierte Gerichte zurück ins Lager der Fläche (Storno nach „fertig“)
local function zuruecklegen(f, s, b, src)
    for _, x in ipairs(b.bereit or {}) do
        ox:AddItem(F.lagerId(f, s), x.item, x.menge)
        Lager.journal(f, s, x.item, x.menge, 'rueckgabe', ('Storno Bon #%d'):format(b.id), src)
    end
end

function Gastro.status(src, f, d)
    local b = bon(f, d.id)
    if not b then return false, 'NICHT_GEFUNDEN' end
    local s = F.standorte[b.standort]
    if not s then return false, 'Die Fläche gehört nicht mehr zur Firma.' end
    local nach = d.status
    if nach == 'zubereitung' or nach == 'fertig' then
        if not F.darf(src, f, 'gastro.kueche') then return false, 'KEIN_RECHT' end
        local ort, err = imDienstVorOrt(src, f)
        if not ort then return false, err end
        if nach == 'zubereitung' then
            if not wechsel(b, 'offen', 'zubereitung', { koch_name = FW.name(src) }) then return false, 'Der Bon ist nicht mehr offen.' end
            Gastro.melden(f)
            return true, ('Bon #%d in Zubereitung.'):format(b.id)
        end
        if b.status ~= 'offen' and b.status ~= 'zubereitung' then return false, 'Der Bon ist schon fertig.' end
        if ort.id ~= s.id then return false, ('Der Bon gehört zu %s.'):format(s.name) end
        local bereit, fehler = bereitstellen(src, f, s, b.positionen)
        if not bereit then return false, fehler end
        if not wechsel(b, b.status, 'fertig', { bereit = json.encode(bereit), koch_name = b.koch_name or FW.name(src) }) then
            for _, x in ipairs(bereit) do ox:AddItem(x.quelle == 'koch' and src or (x.quelle == 'regal' and F.regalId(f, s) or F.lagerId(f, s)), x.item, x.menge) end
            return false, 'Der Bon wurde inzwischen geändert.'
        end
        local ausRegal = false
        for _, x in ipairs(bereit) do
            if x.quelle ~= 'koch' then Lager.journal(f, s, x.item, -x.menge, 'verkauf', ('Bon #%d'):format(b.id), src) end
            if x.quelle == 'regal' then ausRegal = true end
        end
        if ausRegal then Lager.shopAktualisieren(f, s) end
        Gastro.melden(f, ('Bon #%d für Tisch %d ist fertig.'):format(b.id, b.tisch), 'gastro.bedienen')
        return true, ('Bon #%d fertig – an der Ausgabe.'):format(b.id)
    end
    if nach == 'serviert' then
        if not F.darf(src, f, 'gastro.bedienen') then return false, 'KEIN_RECHT' end
        local ort, err = imDienstVorOrt(src, f)
        if not ort then return false, err end
        if b.status ~= 'fertig' then return false, 'Der Bon ist noch nicht fertig.' end
        -- an den Gast (falls erfasst und am Tisch), sonst trägt der Kellner es selbst hin
        local ziel = src
        local g = b.gast and FW.srcVonCid(b.gast)
        if g and #(FW.pos(src) - FW.pos(g)) <= G.radiusGast then ziel = g end
        -- Ohne erfassten Gast landet die Ware beim Kellner: das ist eine Lagerentnahme und braucht dieses Recht
        if ziel == src and not b.gast and not F.darf(src, f, 'lager.entnehmen') then
            return false, 'Ohne erfassten Gast nur mit dem Recht „Lager entnehmen“ – den Gast am Bon erfassen.'
        end
        for _, x in ipairs(b.bereit or {}) do
            if not ox:CanCarryItem(ziel, x.item, x.menge) then return false, ziel == src and 'Du kannst das nicht alles tragen.' or 'Der Gast kann nicht mehr tragen.' end
        end
        if not wechsel(b, 'fertig', 'serviert') then return false, 'Der Bon wurde inzwischen geändert.' end
        for _, x in ipairs(b.bereit or {}) do ox:AddItem(ziel, x.item, x.menge) end
        if ziel ~= src then FW.notify(ziel, ('Guten Appetit! (Tisch %d, %s)'):format(b.tisch, f.name), 'success') end
        if ziel == src then Audit.log(f.id, src, 'gastro.selbstGetragen', { bon = b.id, tisch = b.tisch, summe = b.summe }) end
        Gastro.melden(f)
        return true, ziel == src and ('Bon #%d: Gerichte bei dir – an Tisch %d bringen.'):format(b.id, b.tisch) or ('Bon #%d an Tisch %d serviert.'):format(b.id, b.tisch)
    end
    if nach == 'storniert' then
        if not F.darf(src, f, 'gastro.bedienen') then return false, 'KEIN_RECHT' end
        if b.status ~= 'offen' and b.status ~= 'zubereitung' and b.status ~= 'fertig' then return false, 'Servierte Bons lassen sich nicht stornieren.' end
        if not wechsel(b, b.status, 'storniert') then return false, 'Der Bon wurde inzwischen geändert.' end
        if b.status == 'fertig' then zuruecklegen(f, s, b, src) end
        Audit.log(f.id, src, 'gastro.storno', { id = b.id, name = ('Tisch %d'):format(b.tisch), betrag = b.summe })
        Gastro.melden(f, ('Bon #%d (Tisch %d) storniert.'):format(b.id, b.tisch), 'gastro.kueche')
        return true, ('Bon #%d storniert.'):format(b.id)
    end
    return false, 'UNGUELTIG'
end

---------------------------------------------------------------------------
-- Abrechnen am Tisch: alle servierten Bons eines Tisches
---------------------------------------------------------------------------

function Gastro.abrechnen(src, f, d)
    local s, err = imDienstVorOrt(src, f)
    if not s then return false, err end
    local tisch = Validierung.zahl(d.tisch, 1, G.maxTisch)
    local gast = tonumber(d.gast)
    if not tisch then return false, 'Tisch wählen.' end
    if not gast or gast == src or not FW.spieler(gast) or #(FW.pos(src) - FW.pos(gast)) > G.radiusGast then return false, 'Der Gast muss am Tisch sein.' end
    local bons = MySQL.query.await("SELECT id, positionen, summe FROM ds_firmen_bons WHERE firma = ? AND standort = ? AND tisch = ? AND status = 'serviert' ORDER BY id", { f.id, s.id, tisch }) or {}
    if #bons == 0 then return false, ('An Tisch %d ist nichts offen.'):format(tisch) end
    local summe, ids, pos = 0, {}, {}
    for _, b in ipairs(bons) do
        summe = summe + b.summe
        ids[#ids + 1] = b.id
        for _, p in ipairs(F.dec(b.positionen) or {}) do pos[#pos + 1] = { text = p.label, menge = p.menge, preis = p.preis } end
    end
    local trinkgeld = Validierung.zahl(d.trinkgeld or 0, 0, math.floor(summe * G.maxTrinkgeld)) or 0
    local platzhalter = ('?, '):rep(#ids):sub(1, -3)
    -- Parameter ohne nil-Lücken aufbauen (eine Lücke würde alle folgenden Platzhalter verschieben)
    local function setzen(von, nach)
        local p = { nach }
        for i, id in ipairs(ids) do p[1 + i] = id end
        p[#ids + 2] = von
        return MySQL.update.await(('UPDATE ds_firmen_bons SET status = ? WHERE id IN (%s) AND status = ?'):format(platzhalter), p)
    end
    if d.art == 'rechnung' then
        if not FW.started('ds_billing') then return false, 'Das Rechnungssystem ist nicht gestartet.' end
        if setzen('serviert', 'abgerechnet') ~= #ids then setzen('abgerechnet', 'serviert') return false, 'Der Tisch wurde inzwischen geändert.' end
        local rid = exports.ds_billing:CreateBill({ recipient = FW.cid(gast), recipientName = FW.name(gast), issuer = FW.cid(src), issuerName = FW.name(src),
            job = F.konto(f), jobLabel = f.name, typ = 'rechnung', amount = summe, reason = ('Tisch %d, %s'):format(tisch, s.name), firma = f.id, positionen = pos })
        if not rid then setzen('abgerechnet', 'serviert') return false, 'Die Rechnung konnte nicht angelegt werden.' end
        local p = { rid }
        for i, id in ipairs(ids) do p[1 + i] = id end
        MySQL.update.await(('UPDATE ds_firmen_bons SET rechnung = ? WHERE id IN (%s)'):format(platzhalter), p)
        Audit.log(f.id, src, 'gastro.abrechnen', { name = ('Tisch %d'):format(tisch), kunde = FW.name(gast), betrag = summe, id = rid })
        Gastro.melden(f)
        return true, ('Rechnung #%d über %s an %s.'):format(rid, F.money(summe), FW.name(gast))
    end
    -- Kasse: Gast bestätigt (bar, sonst Karte), optional mit Trinkgeld für den Kellner
    if setzen('serviert', 'bezahlt') ~= #ids then setzen('bezahlt', 'serviert') return false, 'Der Tisch wurde inzwischen geändert.' end
    local gesamt = summe + trinkgeld
    local frage = ('%s – Tisch %d: %s%s. Bezahlen?'):format(f.name, tisch, F.money(summe), trinkgeld > 0 and (' + %s Trinkgeld'):format(F.money(trinkgeld)) or '')
    if not F.zustimmung(gast, frage) then setzen('bezahlt', 'serviert') return false, 'Der Gast hat nicht bezahlt.' end
    local ok, art = Finanzen.kasseZahlt(gast, gesamt, ('%s Tisch %d'):format(f.name, tisch))
    if not ok then setzen('bezahlt', 'serviert') return false, 'Der Gast kann nicht bezahlen.' end
    if not Finanzen.einnahme(f, summe, ('Tisch %d (%s)'):format(tisch, s.name), FW.name(gast), src) then
        FW.gutschreiben(gast, art == 'bar' and 'cash' or 'bank', gesamt, ('Erstattung %s'):format(f.name))
        setzen('bezahlt', 'serviert')
        return false, 'Buchung fehlgeschlagen – der Gast hat sein Geld zurück.'
    end
    if trinkgeld > 0 then FW.gutschreiben(src, art == 'bar' and 'cash' or 'bank', trinkgeld, ('Trinkgeld %s'):format(f.name)) end
    FW.notify(gast, ('%s bezahlt (%s). Danke für Ihren Besuch!'):format(F.money(gesamt), art), 'success')
    Bewertungen.anlass(FW.cid(gast), f, 'Restaurantbesuch')
    Audit.log(f.id, src, 'gastro.abrechnen', { name = ('Tisch %d'):format(tisch), kunde = FW.name(gast), betrag = summe, preis = trinkgeld })
    Gastro.melden(f)
    return true, ('Tisch %d bezahlt: %s%s.'):format(tisch, F.money(summe), trinkgeld > 0 and (' + %s Trinkgeld für dich'):format(F.money(trinkgeld)) or '')
end

---------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------

local function gastroFirma(f) return F.hatModul(f, 'gastro') end

API['gastro.daten'] = { fn = function(src, f)
    if not gastroFirma(f) then return false, 'Diese Branche hat keine Gastronomie.' end
    if not (F.darf(src, f, 'gastro.bedienen') or F.darf(src, f, 'gastro.kueche')) then return false, 'KEIN_RECHT' end
    local ort = arbeitsort(src, f)
    local rows = MySQL.query.await([[SELECT id, standort, tisch, gast_name, positionen, summe, status, kellner_name, koch_name, rechnung, UNIX_TIMESTAMP(erstellt) AS erstellt
        FROM ds_firmen_bons WHERE firma = ? AND (status IN ('offen', 'zubereitung', 'fertig', 'serviert') OR erstellt >= NOW() - INTERVAL 2 HOUR) ORDER BY id DESC LIMIT 120]], { f.id }) or {}
    local tische = {}
    for _, b in ipairs(rows) do
        b.positionen = F.dec(b.positionen) or {}
        local st = F.standorte[b.standort]
        b.flaeche = st and st.name or '–'
        if b.status == 'serviert' then
            local key = b.standort .. ':' .. b.tisch
            tische[key] = tische[key] or { standort = b.standort, flaeche = b.flaeche, tisch = b.tisch, summe = 0, bons = 0 }
            tische[key].summe, tische[key].bons = tische[key].summe + b.summe, tische[key].bons + 1
        end
    end
    local tl = {}
    for _, t in pairs(tische) do tl[#tl + 1] = t end
    table.sort(tl, function(a, b) return a.tisch < b.tisch end)
    return true, { karte = Gastro.karte(f), kategorien = G.kategorien, bons = rows, tische = tl, maxTisch = G.maxTisch, maxTrinkgeld = G.maxTrinkgeld,
        ort = ort and { id = ort.id, name = ort.name } or nil, dienst = F.dienst[src] == f.id }
end }

API['gastro.aufnehmen'] = { recht = 'gastro.bedienen', fn = function(src, f, d)
    if not gastroFirma(f) then return false, 'UNGUELTIG' end
    return Gastro.aufnehmen(src, f, d)
end }
API['gastro.status'] = { fn = function(src, f, d)
    if not gastroFirma(f) then return false, 'UNGUELTIG' end
    return Gastro.status(src, f, d)
end }
API['gastro.abrechnen'] = { recht = 'gastro.bedienen', schwer = true, fn = function(src, f, d)
    if not gastroFirma(f) then return false, 'UNGUELTIG' end
    return Gastro.abrechnen(src, f, d)
end }
