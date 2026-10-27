-- Logistik (Modul 'logistik'): Frachtaufträge zwischen Firmen mit physischer Frachtkiste.
-- Ablauf: Lieferant „versendet“ eine Bestellung per Spedition (angefragt) → Spedition nimmt an (angenommen) → Fahrer holt am
-- Lager des Lieferanten ab (Ware → versiegelte Kiste im Inventar, abgeholt) → gibt am Lager des Käufers ab (zugestellt):
-- Ware ins Käuferlager, Rechnung Lieferant → Käufer, Rechnung Spedition → Lieferant. Wer die Kiste aufbricht, bekommt den
-- Inhalt (aufgebrochen) – die Bestellung gilt dann als verloren.
Logistik = {}
local F = Firmen
local API = F.API
local ox = exports.ox_inventory
local L = Config.Logistik

local function label(item) return ox:Items(item)?.label or item end

local function fracht(id)
    return MySQL.single.await('SELECT * FROM ds_firmen_fracht WHERE id = ?', { tonumber(id) or 0 })
end
Logistik.fracht = fracht

local function wechsel(fr, von, nach, extra)
    local set, p = 'status = ?', { nach }
    for k, v in pairs(extra or {}) do set = set .. (', %s = ?'):format(k) p[#p + 1] = v end
    p[#p + 1], p[#p + 2] = fr.id, von
    return MySQL.update.await(('UPDATE ds_firmen_fracht SET %s WHERE id = ? AND status = ?'):format(set), p) == 1
end

local function lagerPunkt(s) return s and s.punkte and (s.punkte.lager or s.punkte.theke) end

---Firmen mit Logistik (aktiv), außer `ausser`
function Logistik.speditionen(ausser)
    local l = {}
    for _, x in pairs(F.liste) do
        if x.id ~= ausser and F.hatModul(x, 'logistik') then l[#l + 1] = { id = x.id, name = x.name, branche = F.branche(x).label } end
    end
    table.sort(l, function(a, b) return a.name < b.name end)
    return l
end

---------------------------------------------------------------------------
-- Lieferant: Bestellung per Spedition versenden
---------------------------------------------------------------------------

function Logistik.versenden(src, f, d)
    if not FW.started('ds_billing') then return false, 'Das Rechnungssystem ist nicht gestartet.' end
    local b = Einkauf.bestellung(d.id)
    if not b or b.lieferant ~= f.id then return false, 'NICHT_GEFUNDEN' end
    if b.status ~= 'offen' and b.status ~= 'angenommen' then return false, 'Die Bestellung ist schon unterwegs oder erledigt.' end
    local sp = F.liste[tonumber(d.spedition) or 0]
    if not sp or sp.id == f.id or not F.hatModul(sp, 'logistik') then return false, 'Spedition wählen (andere Firma mit Logistik).' end
    local preis = Validierung.zahl(d.preis, L.minPreis, L.maxPreis)
    if not preis then return false, ('Frachtpreis %s bis %s.'):format(F.money(L.minPreis), F.money(L.maxPreis)) end
    local qs = Einkauf.lieferflaeche(f, d.standort)
    if not qs or not lagerPunkt(qs) then return false, 'Wähle das Lager, aus dem abgeholt wird.' end
    local k = F.liste[b.kaeufer]
    local ks = k and F.standortDerFirma(k, b.kaeufer_standort)
    if not ks or not lagerPunkt(ks) then return false, 'Der Käufer hat diese Fläche nicht mehr – Bestellung ablehnen.' end
    for _, p in ipairs(b.positionen) do
        if (ox:Search(F.lagerId(f, qs), 'count', p.item) or 0) < p.menge then return false, ('Im Lager %s fehlt: %dx %s.'):format(qs.name, p.menge, p.label) end
    end
    if not Einkauf.statusWechsel(b, b.status, 'versand') then return false, 'Die Bestellung wurde inzwischen geändert.' end
    local id = MySQL.insert.await('INSERT INTO ds_firmen_fracht (bestellung, lieferant, quelle, kaeufer, ziel, spedition, preis) VALUES (?, ?, ?, ?, ?, ?, ?)',
        { b.id, f.id, qs.id, k.id, ks.id, sp.id, preis })
    Einkauf.benachrichtigen(sp, 'logistik.disponieren', ('Neuer Frachtauftrag #%d von „%s“ (%s).'):format(id, f.name, F.money(preis)))
    FW.mail(sp.inhaber, f.name, ('Frachtauftrag #%d'):format(id), ('„%s“ möchte Bestellung #%d von %s nach %s (%s) transportieren lassen.\n\nFrachtpreis: %s\n\nAnnehmen im Büro-PC oder Tablet unter Logistik.'):format(
        f.name, b.id, qs.name, ks.name, k.name, F.money(preis)))
    Audit.log(f.id, src, 'logistik.versenden', { id = id, kunde = sp.name, betrag = preis })
    return true, ('Frachtauftrag #%d an „%s“ gesendet.'):format(id, sp.name)
end

---Lieferant zieht den Auftrag zurück (vor der Abholung)
function Logistik.zurueckziehen(src, f, id)
    local fr = fracht(id)
    if not fr or fr.lieferant ~= f.id then return false, 'NICHT_GEFUNDEN' end
    if not (wechsel(fr, 'angefragt', 'storniert') or wechsel(fr, 'angenommen', 'storniert')) then return false, 'Die Fracht ist schon abgeholt.' end
    MySQL.update.await("UPDATE ds_firmen_bestellungen SET status = 'angenommen' WHERE id = ? AND status = 'versand'", { fr.bestellung })
    local sp = F.liste[fr.spedition]
    if sp then Einkauf.benachrichtigen(sp, 'logistik.disponieren', ('Frachtauftrag #%d wurde zurückgezogen.'):format(fr.id)) end
    Audit.log(f.id, src, 'logistik.zurueckziehen', { id = fr.id })
    return true, ('Frachtauftrag #%d zurückgezogen – die Bestellung ist wieder offen zum Liefern.'):format(fr.id)
end

---------------------------------------------------------------------------
-- Spedition
---------------------------------------------------------------------------

function Logistik.annehmen(src, f, id)
    local fr = fracht(id)
    if not fr or fr.spedition ~= f.id then return false, 'NICHT_GEFUNDEN' end
    if not wechsel(fr, 'angefragt', 'angenommen') then return false, 'Der Auftrag ist nicht mehr offen.' end
    local l = F.liste[fr.lieferant]
    if l then Einkauf.benachrichtigen(l, 'bestellungen.bearbeiten', ('„%s“ übernimmt Frachtauftrag #%d.'):format(f.name, fr.id)) end
    Audit.log(f.id, src, 'logistik.annehmen', { id = fr.id, betrag = fr.preis })
    return true, ('Frachtauftrag #%d angenommen.'):format(fr.id)
end

function Logistik.ablehnen(src, f, id)
    local fr = fracht(id)
    if not fr or fr.spedition ~= f.id then return false, 'NICHT_GEFUNDEN' end
    if not (wechsel(fr, 'angefragt', 'abgelehnt') or wechsel(fr, 'angenommen', 'abgelehnt')) then return false, 'Die Fracht ist schon abgeholt.' end
    MySQL.update.await("UPDATE ds_firmen_bestellungen SET status = 'angenommen' WHERE id = ? AND status = 'versand'", { fr.bestellung })
    local l = F.liste[fr.lieferant]
    if l then Einkauf.benachrichtigen(l, 'bestellungen.bearbeiten', ('„%s“ hat Frachtauftrag #%d abgelehnt – Bestellung #%d ist wieder offen.'):format(f.name, fr.id, fr.bestellung)) end
    Audit.log(f.id, src, 'logistik.ablehnen', { id = fr.id })
    return true, ('Frachtauftrag #%d abgelehnt.'):format(fr.id)
end

function Logistik.zuweisen(src, f, id, cid)
    local fr = fracht(id)
    if not fr or fr.spedition ~= f.id then return false, 'NICHT_GEFUNDEN' end
    if fr.status ~= 'angenommen' then return false, 'Nur angenommene, noch nicht abgeholte Aufträge.' end
    cid = cid and cid ~= '' and tostring(cid) or nil
    local name
    if cid then
        if not F.istMitglied(cid, f) then return false, 'Die Person gehört nicht zur Firma.' end
        name = cid == f.inhaber and f.inhaberName or F.mitglieder[f.id][cid].name
    end
    MySQL.update.await('UPDATE ds_firmen_fracht SET fahrer = ?, fahrer_name = ? WHERE id = ?', { cid, name, fr.id })
    local p = cid and FW.srcVonCid(cid)
    if p then FW.notify(p, ('Frachtauftrag #%d ist dir zugewiesen.'):format(fr.id), 'inform') end
    return true, name and ('Frachtauftrag #%d an %s.'):format(fr.id, name) or 'Zuweisung entfernt.'
end

local function fahrerPruefen(src, f, fr)
    if not fr or fr.spedition ~= f.id then return 'NICHT_GEFUNDEN' end
    if F.dienst[src] ~= f.id then return 'Nur im Dienst.' end
    if fr.fahrer and fr.fahrer ~= FW.cid(src) and not F.darf(src, f, 'logistik.disponieren') then return ('Der Auftrag ist %s zugewiesen.'):format(fr.fahrer_name or 'jemand anderem') end
end

---Abholen am Lager des Lieferanten: Ware → versiegelte Frachtkiste im Inventar des Fahrers (alles oder nichts)
function Logistik.abholen(src, f, id)
    local fr = fracht(id)
    local fehler = fahrerPruefen(src, f, fr)
    if fehler then return false, fehler end
    if fr.status ~= 'angenommen' then return false, fr.status == 'angefragt' and 'Erst annehmen.' or 'Die Fracht ist schon abgeholt oder erledigt.' end
    local l = F.liste[fr.lieferant]
    local qs = l and F.standortDerFirma(l, fr.quelle)
    if not qs then return false, 'Der Lieferant hat das Lager nicht mehr.' end
    if #(FW.pos(src) - F.v3(lagerPunkt(qs))) > L.radius then return false, ('Abholen am Lager von „%s“ (%s).'):format(l.name, qs.name) end
    local b = Einkauf.bestellung(fr.bestellung)
    if not b then return false, 'Bestellung nicht gefunden.' end
    local von = F.lagerId(l, qs)
    local gewicht = L.grundgewicht
    for _, p in ipairs(b.positionen) do
        if (ox:Search(von, 'count', p.item) or 0) < p.menge then return false, ('Beim Lieferanten fehlt: %dx %s.'):format(p.menge, p.label) end
        gewicht = gewicht + ((ox:Items(p.item) or {}).weight or 0) * p.menge
    end
    local k = F.liste[fr.kaeufer]
    local meta = { fracht = fr.id, weight = gewicht, label = ('Frachtkiste #%d'):format(fr.id),
        description = ('Versiegelt. Von %s an %s (%s).'):format(l.name, k and k.name or '?', (F.standorte[fr.ziel] or {}).name or '?') }
    if not ox:CanCarryItem(src, L.item, 1, meta) then return false, ('Die Kiste wiegt %.1f kg – das kannst du gerade nicht tragen.'):format(gewicht / 1000) end
    if not wechsel(fr, 'angenommen', 'abgeholt', { fahrer = FW.cid(src), fahrer_name = FW.name(src) }) then return false, 'Der Auftrag wurde inzwischen geändert.' end
    local raus = {}
    for _, p in ipairs(b.positionen) do
        if not ox:RemoveItem(von, p.item, p.menge) then
            for _, r in ipairs(raus) do ox:AddItem(von, r.item, r.menge) end
            wechsel(fr, 'abgeholt', 'angenommen')
            return false, 'Entnahme fehlgeschlagen – nichts wurde bewegt.'
        end
        raus[#raus + 1] = p
    end
    if not ox:AddItem(src, L.item, 1, meta) then
        for _, r in ipairs(raus) do ox:AddItem(von, r.item, r.menge) end
        wechsel(fr, 'abgeholt', 'angenommen')
        return false, 'Die Kiste passt nicht in dein Inventar.'
    end
    for _, p in ipairs(b.positionen) do Lager.journal(l, qs, p.item, -p.menge, 'versand', ('Fracht #%d (%s)'):format(fr.id, f.name), FW.name(src)) end
    Einkauf.benachrichtigen(l, 'bestellungen.bearbeiten', ('Fracht #%d abgeholt von %s (%s).'):format(fr.id, FW.name(src), f.name))
    if k then Einkauf.benachrichtigen(k, 'einkauf.bestellen', ('Bestellung #%d ist unterwegs (%s).'):format(fr.bestellung, f.name)) end
    Audit.log(f.id, src, 'logistik.abholen', { id = fr.id, kunde = l.name })
    return true, ('Frachtkiste #%d aufgeladen (%.1f kg). Ziel: %s, %s.'):format(fr.id, gewicht / 1000, k and k.name or '?', (F.standorte[fr.ziel] or {}).name or '?')
end

---Kiste dieses Auftrags im Inventar des Spielers (Slot) oder nil
local function kisteVon(src, id)
    for _, slot in pairs(ox:Search(src, 'slots', L.item) or {}) do
        if slot.metadata and tonumber(slot.metadata.fracht) == id then return slot end
    end
end

---Zustellen am Lager des Käufers: Kiste → Ware ins Lager, Rechnungen
function Logistik.zustellen(src, f, id)
    local fr = fracht(id)
    local fehler = fahrerPruefen(src, f, fr)
    if fehler then return false, fehler end
    if fr.status ~= 'abgeholt' then return false, 'Diese Fracht ist nicht unterwegs.' end
    local k = F.liste[fr.kaeufer]
    local ks = k and F.standortDerFirma(k, fr.ziel)
    local l = F.liste[fr.lieferant]
    if not ks or not l then return false, 'Empfänger oder Absender gibt es nicht mehr – Team informieren.' end
    if #(FW.pos(src) - F.v3(lagerPunkt(ks))) > L.radius then return false, ('Abgeben am Lager von „%s“ (%s).'):format(k.name, ks.name) end
    local slot = kisteVon(src, fr.id)
    if not slot then return false, ('Du hast Frachtkiste #%d nicht dabei.'):format(fr.id) end
    local b = Einkauf.bestellung(fr.bestellung)
    local nach = F.lagerId(k, ks)
    for _, p in ipairs(b.positionen) do
        if not ox:CanCarryItem(nach, p.item, p.menge) then return false, ('Im Lager des Empfängers ist kein Platz für %s.'):format(p.label) end
    end
    if not wechsel(fr, 'abgeholt', 'zugestellt') then return false, 'Der Auftrag wurde inzwischen geändert.' end
    if not ox:RemoveItem(src, L.item, 1, nil, slot.slot) then wechsel(fr, 'zugestellt', 'abgeholt') return false, 'Die Kiste konnte nicht abgegeben werden.' end
    local rein = {}
    for _, p in ipairs(b.positionen) do
        if not ox:AddItem(nach, p.item, p.menge) then
            for _, r in ipairs(rein) do ox:RemoveItem(nach, r.item, r.menge) end
            ox:AddItem(src, L.item, 1, slot.metadata)
            wechsel(fr, 'zugestellt', 'abgeholt')
            return false, 'Einlagern fehlgeschlagen – die Kiste ist wieder bei dir.'
        end
        rein[#rein + 1] = p
    end
    MySQL.update.await("UPDATE ds_firmen_bestellungen SET status = 'geliefert' WHERE id = ? AND status = 'versand'", { b.id })
    local ref = ('Fracht #%d (%s)'):format(fr.id, f.name)
    for _, p in ipairs(b.positionen) do
        Lager.journal(k, ks, p.item, p.menge, 'wareneingang', ref, FW.name(src))
        Lager.artikelSpeichern(k, p.item, { ek = p.preis })
    end
    -- Rechnungen: Ware (Lieferant → Käufer) und Fracht (Spedition → Lieferant)
    local ware = FW.started('ds_billing') and Einkauf.rechnungStellen(l, k, b, l.inhaber, l.name)
    local frachtRechnung = FW.started('ds_billing') and exports.ds_billing:CreateBill({ recipient = 'firma:' .. l.id, recipientName = l.name, issuer = FW.cid(src), issuerName = FW.name(src),
        job = F.konto(f), jobLabel = f.name, typ = 'rechnung', amount = fr.preis, reason = ('Fracht #%d: Bestellung #%d an %s'):format(fr.id, b.id, k.name), firma = f.id,
        positionen = { { text = ('Transport %s → %s'):format((F.standorte[fr.quelle] or {}).name or '?', ks.name), menge = 1, preis = fr.preis } } })
    if frachtRechnung then MySQL.update.await('UPDATE ds_firmen_fracht SET rechnung = ? WHERE id = ?', { frachtRechnung, fr.id }) end
    if not ware or not frachtRechnung then FW.log(('Fracht #%d zugestellt, aber Rechnung fehlt (Ware %s, Fracht %s)'):format(fr.id, tostring(ware), tostring(frachtRechnung))) end
    Einkauf.benachrichtigen(k, 'einkauf.bestellen', ('Bestellung #%d ist angekommen (Lager %s).'):format(b.id, ks.name))
    Einkauf.benachrichtigen(l, 'bestellungen.bearbeiten', ('Fracht #%d zugestellt. Frachtrechnung über %s im Eingang.'):format(fr.id, F.money(fr.preis)))
    Audit.log(f.id, src, 'logistik.zustellen', { id = fr.id, kunde = k.name, betrag = fr.preis })
    FW.log(('„%s“ stellt Fracht #%d zu: %s → %s'):format(f.name, fr.id, l.name, k.name), { source = src })
    return true, ('Fracht #%d zugestellt. Rechnung über %s an „%s“ ist raus.'):format(fr.id, F.money(fr.preis), l.name)
end

---------------------------------------------------------------------------
-- Kiste aufbrechen (Item benutzen) – jeder kann es, die Bestellung gilt dann als verloren
---------------------------------------------------------------------------

function Logistik.aufbrechen(src, slotNr)
    local daten = ox:GetSlot(src, slotNr)
    local id = daten and daten.name == L.item and daten.metadata and tonumber(daten.metadata.fracht)
    if not id then return end
    if not F.zustimmung(src, ('Frachtkiste #%d aufbrechen? Das Siegel ist danach zerstört – die Lieferung gilt als verloren.'):format(id)) then return end
    local slot = kisteVon(src, id)
    if not slot then return end
    local fr = fracht(id)
    local b = fr and Einkauf.bestellung(fr.bestellung)
    if not fr or not b or fr.status ~= 'abgeholt' then
        ox:RemoveItem(src, L.item, 1, nil, slot.slot)
        return FW.notify(src, 'Die Kiste ist leer.', 'error')
    end
    if not wechsel(fr, 'abgeholt', 'aufgebrochen') then return end
    if not ox:RemoveItem(src, L.item, 1, nil, slot.slot) then wechsel(fr, 'aufgebrochen', 'abgeholt') return end
    for _, p in ipairs(b.positionen) do
        if not ox:AddItem(src, p.item, p.menge) then
            local c = GetEntityCoords(GetPlayerPed(src))
            ox:CustomDrop(('Frachtkiste #%d'):format(id), { { p.item, p.menge } }, c)
        end
    end
    MySQL.update.await("UPDATE ds_firmen_bestellungen SET status = 'verloren' WHERE id = ? AND status = 'versand'", { b.id })
    for _, x in ipairs({ F.liste[fr.lieferant], F.liste[fr.kaeufer], F.liste[fr.spedition] }) do
        Einkauf.benachrichtigen(x, 'bestellungen.bearbeiten', ('Frachtkiste #%d wurde aufgebrochen – Bestellung #%d ist verloren.'):format(id, b.id))
        Audit.log(x.id, src, 'logistik.aufgebrochen', { id = id, name = FW.name(src) })
    end
    FW.log(('%s bricht Frachtkiste #%d auf (Bestellung #%d)'):format(FW.name(src), id, b.id), { source = src })
    FW.notify(src, 'Kiste aufgebrochen.', 'warning')
end

-- ox_inventory: Item „frachtkiste“ → server = { export = 'ds_firmen.frachtkiste' }
exports('frachtkiste', function(event, _, inventory, slot)
    if event ~= 'usingItem' then return end
    local src = inventory.id
    SetTimeout(0, function()
        local d = ox:GetSlot(src, slot)
        if d and d.metadata and d.metadata.npc then Npc.aufbrechen(src, slot) else Logistik.aufbrechen(src, slot) end
    end)
    return false
end)

---------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------

local function logistikFirma(src, f)
    if not F.hatModul(f, 'logistik') then return 'Diese Branche hat keine Logistik.' end
    if not (F.darf(src, f, 'logistik.disponieren') or F.darf(src, f, 'logistik.fahren')) then return 'KEIN_RECHT' end
end

API['fracht.liste'] = { fn = function(src, f, d)
    local fehler = logistikFirma(src, f)
    if fehler then return false, fehler end
    local rows = MySQL.query.await(([[SELECT id, bestellung, lieferant, quelle, kaeufer, ziel, preis, status, fahrer, fahrer_name, rechnung, UNIX_TIMESTAMP(erstellt) AS erstellt
        FROM ds_firmen_fracht WHERE spedition = ? %s ORDER BY id DESC LIMIT 60]]):format(d.alle and '' or "AND status IN ('angefragt', 'angenommen', 'abgeholt')"), { f.id }) or {}
    local cid = FW.cid(src)
    for _, r in ipairs(rows) do
        local l, k = F.liste[r.lieferant], F.liste[r.kaeufer]
        local qs, ks = F.standorte[r.quelle], F.standorte[r.ziel]
        r.lieferantName, r.kaeuferName = l and l.name or '?', k and k.name or '?'
        r.von, r.nach = qs and qs.name or '?', ks and ks.name or '?'
        r.vonPunkt, r.nachPunkt = lagerPunkt(qs), lagerPunkt(ks)
        r.meiner = r.fahrer == cid
        r.dabei = r.status == 'abgeholt' and kisteVon(src, r.id) ~= nil
        local b = Einkauf.bestellung(r.bestellung)
        r.positionen = b and b.positionen or {}
    end
    local personen
    if F.darf(src, f, 'logistik.disponieren') then
        personen = { { cid = f.inhaber, name = f.inhaberName } }
        for _, m in ipairs(Personal.liste(f)) do personen[#personen + 1] = { cid = m.cid, name = m.name } end
    end
    return true, { frachten = rows, personen = personen, dienst = F.dienst[src] == f.id }
end }

API['fracht.annehmen'] = { recht = 'logistik.disponieren', fn = function(src, f, d) return Logistik.annehmen(src, f, d.id) end }
API['fracht.ablehnen'] = { recht = 'logistik.disponieren', fn = function(src, f, d) return Logistik.ablehnen(src, f, d.id) end }
API['fracht.zuweisen'] = { recht = 'logistik.disponieren', fn = function(src, f, d) return Logistik.zuweisen(src, f, d.id, d.cid) end }
API['fracht.abholen'] = { recht = 'logistik.fahren', schwer = true, fn = function(src, f, d) return Logistik.abholen(src, f, tonumber(d.id)) end }
API['fracht.zustellen'] = { recht = 'logistik.fahren', schwer = true, fn = function(src, f, d) return Logistik.zustellen(src, f, tonumber(d.id)) end }

-- Lieferant (Einkauf → Eingehende Bestellungen)
API['logistik.speditionen'] = { recht = 'bestellungen.bearbeiten', modus = 'buero', fn = function(_, f) return true, Logistik.speditionen(f.id) end }
API['bestellungen.versenden'] = { recht = 'bestellungen.bearbeiten', modus = 'buero', schwer = true, fn = function(src, f, d) return Logistik.versenden(src, f, d) end }
API['fracht.zurueckziehen'] = { recht = 'bestellungen.bearbeiten', modus = 'buero', fn = function(src, f, d)
    local b = MySQL.single.await("SELECT id FROM ds_firmen_fracht WHERE bestellung = ? AND status IN ('angefragt', 'angenommen') ORDER BY id DESC LIMIT 1", { tonumber(d.bestellung) or 0 })
    if not b then return false, 'Kein zurückziehbarer Frachtauftrag (schon abgeholt?).' end
    return Logistik.zurueckziehen(src, f, b.id)
end }
