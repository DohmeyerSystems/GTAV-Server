-- NPC-Aufträge (Phase 7): Kunden aus der Stadt bestellen bei Firmen mit Personal im Dienst. Ablauf in Schritten
-- (abholen, liefern, arbeiten) an Treffpunkten; bezahlt wird erst nach dem letzten Schritt. Dazu der Ruf der Firma.
-- Geld entsteht neu, begrenzt durch den Wochentopf (alle Firmen) und das Tageslimit je Firma.
Npc = { laufend = {} } -- laufend[src] = { id, start } (Arbeitsschritt mit Mindestdauer)
Ruf = {}
local F = Firmen
local N = Config.NPC
local ox = exports.ox_inventory
local API = F.API

---------------------------------------------------------------------------
-- Ruf (0–100)
---------------------------------------------------------------------------

function Ruf.wert(f) return F.clamp(math.floor(tonumber(f.ruf) or Config.Ruf.start), 0, 100) end
---Sterne 0–5 in halben Schritten
function Ruf.sterne(f) return math.floor(Ruf.wert(f) / 10 + 0.5) / 2 end
---Preisfaktor der Angebote: 0,85 (Ruf 0) bis 1,2 (Ruf 100)
function Ruf.faktor(f) return 0.85 + Ruf.wert(f) / 100 * 0.35 end

function Ruf.aendern(f, delta, grund)
    if not f or delta == 0 then return end
    f.ruf = F.clamp(Ruf.wert(f) + delta, 0, 100)
    MySQL.update.await('UPDATE ds_firmen SET ruf = ? WHERE id = ?', { f.ruf, f.id })
    Audit.log(f.id, nil, 'ruf', { delta = delta, wert = f.ruf, grund = grund })
end

local function maxAngebote(f)
    local r = Ruf.wert(f)
    return N.angebote + (r >= 60 and 1 or 0) + (r >= 85 and 1 or 0)
end

---------------------------------------------------------------------------
-- Wochentopf und Tageslimit
---------------------------------------------------------------------------

local function woche() return os.date('%G-%V') end
local function tagesbeginn()
    local t = os.date('*t')
    return os.time({ year = t.year, month = t.month, day = t.day, hour = 0 })
end

function Npc.topfRest()
    local summe = tonumber(MySQL.scalar.await('SELECT summe FROM ds_firmen_npc_topf WHERE woche = ?', { woche() })) or 0
    return math.max(0, N.wochenTopf - summe)
end

local function topfBuchen(betrag)
    MySQL.update.await('INSERT INTO ds_firmen_npc_topf (woche, summe) VALUES (?, ?) ON DUPLICATE KEY UPDATE summe = summe + VALUES(summe)', { woche(), betrag })
end

---Heute angenommene Aufträge und ausgezahlter Betrag
function Npc.heute(f)
    local ab = tagesbeginn()
    local n = tonumber(MySQL.scalar.await('SELECT COUNT(*) FROM ds_firmen_npc WHERE firma = ? AND angenommen >= ?', { f.id, ab })) or 0
    local summe = tonumber(MySQL.scalar.await('SELECT COALESCE(SUM(bezahlt), 0) FROM ds_firmen_npc WHERE firma = ? AND erledigt >= ?', { f.id, ab })) or 0
    return n, summe
end

---------------------------------------------------------------------------
-- Angebote erzeugen
---------------------------------------------------------------------------

local function zufall(t) return t[math.random(#t)] end
local function zwischen(t) return math.random(t[1], t[2]) end
local function ortWaehlen(ausser)
    local o
    repeat o = zufall(N.orte) until o ~= ausser or #N.orte < 2
    return o
end
local function ortDaten(o) return { name = o.name, x = o.coords.x, y = o.coords.y, z = o.coords.z } end
local function itemLabel(item) return (ox:Items(item) or {}).label or item end

---Arten, die zur Firma passen (Modul oder Branche)
function Npc.artenFuer(f)
    local l = {}
    for key, a in pairs(N.arten) do
        local passt = a.modul ~= nil and F.hatModul(f, a.modul)
        for _, b in ipairs(a.branchen or {}) do if b == f.branche then passt = true end end
        if passt then l[#l + 1] = key end
    end
    table.sort(l)
    return l
end

---Positionen aus einer Artikelliste ({ item, preis }) ziehen
local function positionenZiehen(liste, a)
    table.sort(liste, function(x, y) return x.item < y.item end)
    local items, summe = {}, 0
    for _ = 1, math.min(#liste, zwischen(a.positionen)) do
        local i = math.random(#liste)
        local x = table.remove(liste, i)
        local menge = zwischen(a.menge)
        items[#items + 1] = { item = x.item, label = itemLabel(x.item), menge = menge }
        summe = summe + x.preis * menge
    end
    return items, summe
end

-- Höchstpreis je Stück für den Auftragswert (günstigster Großhandelspreis × Faktor)
local deckel
local function hoechstpreis(item)
    if not deckel then
        deckel = {}
        for _, liste in pairs(Config.Grosshandel) do
            for _, g in ipairs(liste) do
                local stueck = (tonumber(g.preis) or 0) / math.max(1, tonumber(g.menge) or 1)
                if stueck > 0 and (not deckel[g.item] or stueck < deckel[g.item]) then deckel[g.item] = stueck end
            end
        end
    end
    local g = deckel[item]
    return g and g * N.preisDeckel.faktorGrosshandel or N.preisDeckel.sonstStueck
end
Npc.hoechstpreis = hoechstpreis

local BAU = {}
function BAU.catering(f, a)
    local liste = {}
    for _, k in ipairs(Gastro.karte(f)) do liste[#liste + 1] = { item = k.item, preis = math.min(tonumber(k.preis) or 0, N.preisDeckel.cateringStueck) } end
    if #liste == 0 then return nil end
    local items, summe = positionenZiehen(liste, a)
    return { titel = zufall(a.titel), preis = summe * a.aufschlag + a.preis, schritte = { { typ = 'liefern', ort = ortDaten(ortWaehlen()), items = items } } }
end

function BAU.ware(f, a)
    local liste = {}
    for item, x in pairs(f.artikel or {}) do
        local preis = math.min(tonumber(x.b2b) or tonumber(x.vk) or 0, hoechstpreis(item))
        if preis > 0 then liste[#liste + 1] = { item = item, preis = preis } end
    end
    if #liste == 0 then return nil end
    local items, summe = positionenZiehen(liste, a)
    return { titel = zufall(a.titel), preis = summe * a.aufschlag + a.preis, schritte = { { typ = 'liefern', ort = ortDaten(ortWaehlen()), items = items } } }
end

function BAU.fracht(_, a)
    local von = ortWaehlen()
    local nach = ortWaehlen(von)
    local km = #(von.coords - nach.coords) / 1000
    local gewicht = zwischen(a.gewicht)
    return { titel = zufall(a.titel), preis = a.preis + km * a.proKm, schritte = {
        { typ = 'abholen', ort = ortDaten(von), gewicht = gewicht },
        { typ = 'liefern', ort = ortDaten(nach), kiste = true },
    } }
end

function BAU.panne(_, a)
    local t = zufall(a.teile)
    return { titel = zufall(a.titel), preis = a.preis + t.wert * t.menge * a.aufschlag, schritte = {
        { typ = 'arbeit', ort = ortDaten(ortWaehlen()), dauer = a.dauer, werkzeug = a.werkzeug, items = { { item = t.item, label = itemLabel(t.item), menge = t.menge } } },
    } }
end

function BAU.dienst(f, a)
    local j = a.je[f.branche] or a.je.dienstleister
    return { titel = j.titel, preis = j.preis, schritte = { { typ = 'arbeit', ort = ortDaten(ortWaehlen()), dauer = j.dauer } } }
end

---Ein Angebot für die Firma anlegen (art optional) → id oder nil
function Npc.erzeugen(f, art)
    local arten = Npc.artenFuer(f)
    if #arten == 0 then return nil end
    local key = art or zufall(arten)
    local a = N.arten[key]
    if not a or not BAU[key] then return nil end
    local auftrag = BAU[key](f, a)
    if not auftrag then return nil end
    local preis = math.max(50, math.floor(auftrag.preis * Ruf.faktor(f) / 10 + 0.5) * 10)
    if preis > Npc.topfRest() then return nil end
    return MySQL.insert.await('INSERT INTO ds_firmen_npc (firma, art, titel, schritte, preis, frist, status, bis) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        { f.id, key, auftrag.titel, json.encode(auftrag.schritte), preis, a.frist, 'angeboten', os.time() + N.angebotGueltigMin * 60 })
end

---Personal im Dienst mit einem Recht benachrichtigen
local function benachrichtigen(f, recht, text)
    for src, id in pairs(F.dienst) do
        if id == f.id and (not recht or F.darf(src, f, recht)) then FW.notify(src, text, 'inform') end
    end
end

function Npc.runde()
    local mitDienst = {}
    for _, id in pairs(F.dienst) do mitDienst[id] = true end
    Takt.jeweils('Kundenaufträge: Angebote', mitDienst, function(_, id)
        local f = F.liste[id]
        if f and #Npc.artenFuer(f) > 0 then
            local offen = tonumber(MySQL.scalar.await("SELECT COUNT(*) FROM ds_firmen_npc WHERE firma = ? AND status = 'angeboten'", { f.id })) or 0
            local n = Npc.heute(f)
            if offen < maxAngebote(f) and n < N.proFirmaTag.anzahl then
                local neu = Npc.erzeugen(f)
                if neu then benachrichtigen(f, 'npc.annehmen', 'Neue Kundenanfrage – siehe Firmen-Tablet unter „NPC-Aufträge“.') end
            end
        end
    end)
end

---------------------------------------------------------------------------
-- Annehmen, Schritte, Abschluss
---------------------------------------------------------------------------

function Npc.auftrag(id)
    local r = MySQL.single.await('SELECT * FROM ds_firmen_npc WHERE id = ?', { tonumber(id) or 0 })
    if r then r.schritte = type(r.schritte) == 'string' and json.decode(r.schritte) or r.schritte or {} end
    return r
end

---Status bedingt ändern: felder = { { spalte, wert }, … } (keine nil-Werte)
local function setzen(id, von, felder)
    local sets, p = {}, {}
    for _, kv in ipairs(felder) do sets[#sets + 1] = kv[1] .. ' = ?' p[#p + 1] = kv[2] end
    p[#p + 1] = id
    p[#p + 1] = von
    return MySQL.update.await(('UPDATE ds_firmen_npc SET %s WHERE id = ? AND status = ?'):format(table.concat(sets, ', ')), p) == 1
end

local function aktuellerSchritt(r)
    for i, s in ipairs(r.schritte) do if not s.erledigt then return s, i end end
end

local function schrittText(s)
    if s.typ == 'abholen' then return ('Ware abholen: %s'):format(s.ort.name) end
    if s.typ == 'liefern' and s.kiste then return ('Kiste abliefern: %s'):format(s.ort.name) end
    if s.typ == 'liefern' then
        local t = {}
        for _, x in ipairs(s.items or {}) do t[#t + 1] = ('%dx %s'):format(x.menge, x.label) end
        return ('Liefern an %s: %s'):format(s.ort.name, table.concat(t, ', '))
    end
    local teile = {}
    for _, x in ipairs(s.items or {}) do teile[#teile + 1] = ('%dx %s'):format(x.menge, x.label) end
    return ('Vor Ort arbeiten: %s (%d s%s)'):format(s.ort.name, s.dauer or 0, #teile > 0 and (', braucht ' .. table.concat(teile, ', ')) or '')
end
Npc.schrittText = schrittText

---Eigene laufende Aufträge für den Client (Ziel, Blip)
function Npc.meine(src)
    local cid = FW.cid(src)
    local l = {}
    for _, r in ipairs(MySQL.query.await("SELECT * FROM ds_firmen_npc WHERE fahrer = ? AND status = 'angenommen' ORDER BY id", { cid }) or {}) do
        r.schritte = type(r.schritte) == 'string' and json.decode(r.schritte) or r.schritte or {}
        local s, i = aktuellerSchritt(r)
        if s then
            l[#l + 1] = { id = r.id, firma = r.firma, titel = r.titel, bis = r.bis, schritt = i, anzahl = #r.schritte, typ = s.typ, ort = s.ort,
                dauer = s.dauer, text = schrittText(s) }
        end
    end
    return l
end

function Npc.senden(src) if src then TriggerClientEvent('ds_firmen:client:npc', src, Npc.meine(src)) end end

function Npc.annehmen(src, f, id, cid)
    local r = Npc.auftrag(id)
    if not r or r.firma ~= f.id then return false, 'NICHT_GEFUNDEN' end
    if r.status ~= 'angeboten' or (tonumber(r.bis) or 0) < os.time() then return false, 'Das Angebot ist nicht mehr offen.' end
    local n = Npc.heute(f)
    if n >= N.proFirmaTag.anzahl then return false, ('Heute nimmt eure Firma keine weiteren Kundenaufträge an (höchstens %d am Tag).'):format(N.proFirmaTag.anzahl) end
    cid = cid and tostring(cid) or FW.cid(src)
    if not F.istMitglied(cid, f) then return false, 'Die Person gehört nicht zur Firma.' end
    local p = FW.vonCid(cid)
    local name = p and FW.name(p.PlayerData.source) or (F.mitglieder[f.id] and F.mitglieder[f.id][cid] and F.mitglieder[f.id][cid].name) or f.inhaberName
    local jetzt = os.time()
    if not setzen(r.id, 'angeboten', { { 'status', 'angenommen' }, { 'fahrer', cid }, { 'fahrer_name', name }, { 'angenommen', jetzt }, { 'bis', jetzt + r.frist * 60 } }) then
        return false, 'Das Angebot wurde inzwischen geändert.'
    end
    if p then
        Npc.senden(p.PlayerData.source)
        if p.PlayerData.source ~= src then FW.notify(p.PlayerData.source, ('Kundenauftrag #%d für dich: %s – Frist %d Min.'):format(r.id, r.titel, r.frist), 'inform') end
    end
    Audit.log(f.id, src, 'npc.annehmen', { id = r.id, titel = r.titel, fahrer = name })
    return true, ('Auftrag #%d angenommen – %s, Frist %d Minuten.'):format(r.id, name, r.frist)
end

---Kiste dieses Auftrags im Inventar
local function kisteVon(src, id)
    for _, s in ipairs(ox:Search(src, 'slots', N.kistenItem) or {}) do
        if s.metadata and tonumber(s.metadata.npc) == id then return s end
    end
end

local function kisteEntfernen(cid, id)
    local p = FW.vonCid(cid)
    if not p then return end
    local s = kisteVon(p.PlayerData.source, id)
    if s then ox:RemoveItem(p.PlayerData.source, N.kistenItem, 1, nil, s.slot) end
end

local function pruefeAusfuehrer(src, r)
    if not r or r.status ~= 'angenommen' then return 'Kein laufender Auftrag.' end
    if r.fahrer ~= FW.cid(src) then return 'Dieser Auftrag ist jemand anderem zugeteilt.' end
    if F.dienst[src] ~= r.firma then return 'Nur im Dienst.' end
    return nil
end

local function amOrt(src, s) return #(FW.pos(src) - vec3(s.ort.x, s.ort.y, s.ort.z)) <= N.radius end

local function fehlendeItems(src, items)
    for _, x in ipairs(items or {}) do
        if (ox:Search(src, 'count', x.item) or 0) < x.menge then return ('Dir fehlt: %dx %s.'):format(x.menge, x.label or x.item) end
    end
end

---Arbeitsschritt beginnen (Client zeigt danach den Fortschrittsbalken) → ok, dauer|fehler
function Npc.arbeitStart(src, id)
    local r = Npc.auftrag(id)
    local fehler = pruefeAusfuehrer(src, r)
    if fehler then return false, fehler end
    local s = aktuellerSchritt(r)
    if not s or s.typ ~= 'arbeit' then return false, 'Hier ist nichts zu arbeiten.' end
    if not amOrt(src, s) then return false, ('Treffpunkt: %s.'):format(s.ort.name) end
    if s.werkzeug and (ox:Search(src, 'count', s.werkzeug) or 0) < 1 then return false, ('Du brauchst: %s.'):format(itemLabel(s.werkzeug)) end
    fehler = fehlendeItems(src, s.items)
    if fehler then return false, fehler end
    Npc.laufend[src] = { id = r.id, start = os.time() }
    return true, s.dauer
end

local function abschliessen(src, r)
    local f = F.liste[r.firma]
    if not f then return false, 'Die Firma gibt es nicht mehr.' end
    local jetzt = os.time()
    local spaet = jetzt > r.bis
    local betrag = spaet and math.floor(r.preis * N.spaetFaktor) or r.preis
    local _, heute = Npc.heute(f)
    betrag = math.max(0, math.min(betrag, Npc.topfRest(), N.proFirmaTag.betrag - heute))
    if not setzen(r.id, 'angenommen', { { 'status', 'erledigt' }, { 'bezahlt', betrag }, { 'erledigt', jetzt } }) then return false, 'Der Auftrag wurde inzwischen geändert.' end
    if betrag > 0 then
        local ok = Finanzen.buchen({ firma = f, richtung = 'ein', betrag = betrag, steuer = Finanzen.steuerVon(betrag), kategorie = 'npc',
            zweck = ('Kundenauftrag #%d: %s'):format(r.id, r.titel), bankTitel = 'Kundenauftrag', gegen = { typ = 'npc', name = r.titel },
            schluessel = ('npc:%d'):format(r.id), akteur = src })
        if ok then topfBuchen(betrag) end
    end
    Ruf.aendern(f, spaet and Config.Ruf.spaet or Config.Ruf.puenktlich, spaet and 'Kundenauftrag verspätet' or 'Kundenauftrag pünktlich')
    Audit.log(f.id, src, 'npc.erledigt', { id = r.id, titel = r.titel, betrag = betrag, spaet = spaet })
    FW.log(('%s erledigt Kundenauftrag #%d für „%s“ (%s%s)'):format(FW.name(src), r.id, f.name, F.money(betrag), spaet and ', verspätet' or ''), { source = src })
    if betrag <= 0 then return true, 'Auftrag erledigt – das Budget der Stadt für Kundenaufträge ist ausgeschöpft, es gibt diesmal kein Geld.' end
    return true, ('Auftrag erledigt%s – %s aufs Firmenkonto.'):format(spaet and ' (zu spät, Abzug)' or '', F.money(betrag))
end

---Aktuellen Schritt am Treffpunkt erledigen
function Npc.schritt(src, id)
    local r = Npc.auftrag(id)
    local fehler = pruefeAusfuehrer(src, r)
    if fehler then return false, fehler end
    local s, i = aktuellerSchritt(r)
    if not s then return false, 'Nichts mehr zu tun.' end
    if not amOrt(src, s) then return false, ('Treffpunkt: %s.'):format(s.ort.name) end
    if s.typ == 'abholen' then
        local meta = { npc = r.id, weight = s.gewicht, label = ('Kiste Kundenauftrag #%d'):format(r.id),
            description = ('Versiegelt. Abliefern: %s.'):format((r.schritte[i + 1] and r.schritte[i + 1].ort.name) or '?') }
        if not ox:CanCarryItem(src, N.kistenItem, 1, meta) then return false, ('Die Kiste wiegt %.1f kg – das kannst du gerade nicht tragen.'):format(s.gewicht / 1000) end
        if not ox:AddItem(src, N.kistenItem, 1, meta) then return false, 'Die Kiste passt nicht in dein Inventar.' end
    elseif s.typ == 'liefern' and s.kiste then
        local k = kisteVon(src, r.id)
        if not k then return false, 'Die Kiste zu diesem Auftrag hast du nicht dabei.' end
        if not ox:RemoveItem(src, N.kistenItem, 1, nil, k.slot) then return false, 'Übergabe fehlgeschlagen.' end
    elseif s.typ == 'liefern' then
        fehler = fehlendeItems(src, s.items)
        if fehler then return false, fehler end
        local raus = {}
        for _, x in ipairs(s.items) do
            if not ox:RemoveItem(src, x.item, x.menge) then
                for _, y in ipairs(raus) do ox:AddItem(src, y.item, y.menge) end
                return false, 'Übergabe fehlgeschlagen – nichts wurde abgegeben.'
            end
            raus[#raus + 1] = x
        end
    else
        local l = Npc.laufend[src]
        if not l or l.id ~= r.id or os.time() - l.start < (s.dauer or 0) - 2 then return false, 'Die Arbeit ist noch nicht fertig.' end
        Npc.laufend[src] = nil
        if s.werkzeug and (ox:Search(src, 'count', s.werkzeug) or 0) < 1 then return false, ('Du brauchst: %s.'):format(itemLabel(s.werkzeug)) end
        fehler = fehlendeItems(src, s.items)
        if fehler then return false, fehler end
        for _, x in ipairs(s.items or {}) do ox:RemoveItem(src, x.item, x.menge) end
    end
    s.erledigt = true
    MySQL.update.await("UPDATE ds_firmen_npc SET schritte = ? WHERE id = ? AND status = 'angenommen'", { json.encode(r.schritte), r.id })
    local ok, msg
    if aktuellerSchritt(r) then
        ok, msg = true, ('Erledigt. Weiter: %s'):format(schrittText(aktuellerSchritt(r)))
    else
        ok, msg = abschliessen(src, r)
    end
    Npc.senden(src)
    return ok, msg
end

function Npc.abbrechen(src, f, id)
    local r = Npc.auftrag(id)
    if not r or r.firma ~= f.id then return false, 'NICHT_GEFUNDEN' end
    if r.status ~= 'angenommen' then return false, 'Der Auftrag läuft nicht.' end
    if r.fahrer ~= FW.cid(src) and not F.darf(src, f, 'npc.annehmen') then return false, 'KEIN_RECHT' end
    if not setzen(r.id, 'angenommen', { { 'status', 'abgebrochen' } }) then return false, 'Der Auftrag wurde inzwischen geändert.' end
    kisteEntfernen(r.fahrer, r.id)
    Ruf.aendern(f, Config.Ruf.abgebrochen, 'Kundenauftrag abgebrochen')
    local p = FW.vonCid(r.fahrer)
    if p then Npc.senden(p.PlayerData.source) end
    Audit.log(f.id, src, 'npc.abbrechen', { id = r.id, titel = r.titel })
    return true, ('Auftrag #%d abgebrochen – der Kunde ist verärgert (Ruf %+d).'):format(r.id, Config.Ruf.abgebrochen)
end

---Kiste eines Kundenauftrags aufgebrochen → Auftrag gescheitert
function Npc.aufbrechen(src, slotNr)
    local daten = ox:GetSlot(src, slotNr)
    local id = daten and daten.metadata and tonumber(daten.metadata.npc)
    if not id then return end
    if not F.zustimmung(src, ('Kiste von Kundenauftrag #%d aufbrechen? Der Auftrag scheitert, der Ruf der Firma leidet.'):format(id)) then return end
    local s = kisteVon(src, id)
    if not s or not ox:RemoveItem(src, N.kistenItem, 1, nil, s.slot) then return end
    local r = Npc.auftrag(id)
    if r and r.status == 'angenommen' and setzen(r.id, 'angenommen', { { 'status', 'gescheitert' } }) then
        Ruf.aendern(F.liste[r.firma], Config.Ruf.kisteAufgebrochen, 'Kiste eines Kundenauftrags aufgebrochen')
        local p = FW.vonCid(r.fahrer)
        if p then Npc.senden(p.PlayerData.source) end
    end
    FW.notify(src, 'Nur Papierkram und Füllmaterial – nichts von Wert.', 'warning')
end

---Abgelaufene Angebote und gescheiterte Aufträge (doppelte Frist überschritten)
function Npc.ablauf()
    local jetzt = os.time()
    Takt.jeweils('Kundenaufträge: Ablauf', MySQL.query.await("SELECT id, firma, status, bis, frist, fahrer, titel FROM ds_firmen_npc WHERE status IN ('angeboten', 'angenommen') AND bis < ?", { jetzt }), function(r)
        if r.status == 'angeboten' then
            setzen(r.id, 'angeboten', { { 'status', 'abgelaufen' } })
        elseif jetzt > r.bis + r.frist * 60 and setzen(r.id, 'angenommen', { { 'status', 'gescheitert' } }) then
            Ruf.aendern(F.liste[r.firma], Config.Ruf.gescheitert, 'Kundenauftrag nicht erledigt')
            kisteEntfernen(r.fahrer, r.id)
            local p = FW.vonCid(r.fahrer)
            if p then
                FW.notify(p.PlayerData.source, ('Kundenauftrag #%d ist gescheitert (Frist weit überschritten).'):format(r.id), 'error')
                Npc.senden(p.PlayerData.source)
            end
        end
    end)
end

---Firma aufgelöst: Angebote verfallen, laufende Aufträge enden (Kiste weg, keine Ruf-Folgen – die Firma gibt es nicht mehr) → Anzahl
function Npc.firmaAufgeloest(id)
    local n = 0
    Takt.jeweils('Wartung', MySQL.query.await("SELECT id, status, fahrer FROM ds_firmen_npc WHERE status IN ('angeboten', 'angenommen') AND firma = ?", { id }), function(r)
        if not setzen(r.id, r.status, { { 'status', 'abgebrochen' } }) then return end
        n = n + 1
        if r.status ~= 'angenommen' or not r.fahrer then return end
        kisteEntfernen(r.fahrer, r.id)
        local p = FW.vonCid(r.fahrer)
        if p then
            FW.notify(p.PlayerData.source, ('Kundenauftrag #%d entfällt – die Firma wurde aufgelöst.'):format(r.id), 'warning')
            Npc.senden(p.PlayerData.source)
        end
    end)
    return n
end

Takt.neu('Kundenaufträge: Ablauf', 60000, Npc.ablauf)
Takt.neu('Kundenaufträge: Angebote', N.neuAlleMin * 60000, Npc.runde)

AddEventHandler('playerDropped', function() Npc.laufend[source] = nil end)

lib.callback.register('ds_firmen:server:npcMeine', function(src)
    if not F.drossel(src, 'npcMeine', 1000) then return {} end
    return Npc.meine(src)
end)
lib.callback.register('ds_firmen:server:npcArbeit', function(src, id)
    if not F.drossel(src, 'npcArbeit', 1000) then return false, 'Einen Moment …' end
    return Npc.arbeitStart(src, tonumber(id))
end)
lib.callback.register('ds_firmen:server:npcSchritt', function(src, id)
    if not F.drossel(src, 'npcSchritt', 1000) then return false, 'Einen Moment …' end
    return Npc.schritt(src, tonumber(id))
end)

---------------------------------------------------------------------------
-- API (Büro-PC und Tablet)
---------------------------------------------------------------------------

API['npc.liste'] = { fn = function(src, f)
    local rows = MySQL.query.await([[SELECT id, art, titel, schritte, preis, frist, status, fahrer, fahrer_name, bis, bezahlt, erledigt FROM ds_firmen_npc
        WHERE firma = ? AND (status IN ('angeboten', 'angenommen') OR erledigt >= ?) ORDER BY id DESC LIMIT 40]], { f.id, os.time() - 3 * 86400 }) or {}
    local angebote, laufend, fertig = {}, {}, {}
    local jetzt = os.time()
    for _, r in ipairs(rows) do
        local schritte = type(r.schritte) == 'string' and json.decode(r.schritte) or r.schritte or {}
        local s = r.status ~= 'erledigt' and aktuellerSchritt({ schritte = schritte }) or nil
        local texte = {}
        for _, x in ipairs(schritte) do texte[#texte + 1] = { text = schrittText(x), erledigt = x.erledigt == true } end
        local e = { id = r.id, art = (N.arten[r.art] or {}).label or r.art, titel = r.titel, preis = r.preis, frist = r.frist, status = r.status,
            fahrer = r.fahrer, fahrerName = r.fahrer_name, restMin = math.floor((r.bis - jetzt) / 60), schritte = texte, bezahlt = r.bezahlt,
            ort = s and { x = s.ort.x, y = s.ort.y } or nil, meiner = r.fahrer == FW.cid(src) }
        if r.status == 'angeboten' and r.bis > jetzt then angebote[#angebote + 1] = e
        elseif r.status == 'angenommen' then laufend[#laufend + 1] = e
        elseif r.status == 'erledigt' then fertig[#fertig + 1] = e end
    end
    local personen = {}
    for p, id in pairs(F.dienst) do if id == f.id then personen[#personen + 1] = { cid = FW.cid(p), name = FW.name(p) } end end
    table.sort(personen, function(a, b) return a.name < b.name end)
    local n, summe = Npc.heute(f)
    return true, { angebote = angebote, laufend = laufend, fertig = fertig, personen = personen, darf = F.darf(src, f, 'npc.annehmen'),
        dienst = F.dienst[src] == f.id, ruf = Ruf.wert(f), sterne = Ruf.sterne(f), arten = #Npc.artenFuer(f) > 0,
        heute = { anzahl = n, max = N.proFirmaTag.anzahl, summe = summe, maxSumme = N.proFirmaTag.betrag } }
end }
API['npc.annehmen'] = { recht = 'npc.annehmen', fn = function(src, f, d) return Npc.annehmen(src, f, d.id, d.cid) end }
API['npc.abbrechen'] = { fn = function(src, f, d) return Npc.abbrechen(src, f, d.id) end }
