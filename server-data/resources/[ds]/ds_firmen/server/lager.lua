-- Lager je Gewerbefläche (Hauptsitz und Filialen): Lager, Regal, Selbstbedienung (ox_inventory-Shop aus dem Regal), Kasse,
-- Artikelstamm (Preise, Firmenpreis, Mindestbestand, EK) und Lagerjournal. Der Bestand selbst liegt nur in ox_inventory.
Lager = {}
local F = Firmen
local ox = exports.ox_inventory
local GRUPPE = { __ds_firma = 0 } -- niemand: Lager nur über forceOpenInventory

---Darf dieser Gegenstand im Regal verkauft werden? (nur Ware ohne besondere Metadaten)
local function verkaufbar(item)
    if not item or not item.name or item.name:sub(1, 7) == 'WEAPON_' then return false end
    for k in pairs(item.metadata or {}) do
        if k ~= 'durability' and k ~= 'degrade' then return false end
    end
    return true
end

---------------------------------------------------------------------------
-- Artikelstamm (ds_firmen_artikel): vk = Ladenpreis, b2b = Preis für andere Firmen, ek = letzter Einkaufspreis je Stück
---------------------------------------------------------------------------

function Lager.artikelLaden()
    for _, f in pairs(F.liste) do f.artikel = {} end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM ds_firmen_artikel') or {}) do
        local f = F.liste[r.firma]
        if f then f.artikel[r.item] = { vk = r.vk, b2b = r.b2b, ek = r.ek, mindest = r.mindest or 0, karte = r.karte == 1 or r.karte == true, kategorie = r.kategorie } end
    end
end

function Lager.artikel(f, item)
    f.artikel = f.artikel or {}
    return f.artikel[item]
end

---Artikel anlegen/ändern (nur die übergebenen Felder; nil-Werte in `felder` mit `false` löschen den Preis)
function Lager.artikelSpeichern(f, item, felder)
    f.artikel = f.artikel or {}
    local a = f.artikel[item] or { mindest = 0 }
    for k, v in pairs(felder) do
        if v == false then a[k] = nil else a[k] = v end
    end
    a.mindest = a.mindest or 0
    a.karte = a.karte == true
    f.artikel[item] = a
    MySQL.insert.await([[INSERT INTO ds_firmen_artikel (firma, item, vk, b2b, ek, mindest, karte, kategorie) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE vk = VALUES(vk), b2b = VALUES(b2b), ek = VALUES(ek), mindest = VALUES(mindest), karte = VALUES(karte), kategorie = VALUES(kategorie)]],
        { f.id, item, a.vk, a.b2b, a.ek, a.mindest, a.karte and 1 or 0, a.kategorie })
    return a
end

---------------------------------------------------------------------------
-- Lagerjournal (Begleitbuch; der Bestand bleibt in ox_inventory)
---------------------------------------------------------------------------

---@param art 'einkauf'|'verkauf'|'einlage'|'entnahme'|'lieferung'|'wareneingang'|'inventur'|'anfangsbestand'|'rueckgabe'
function Lager.journal(f, s, item, menge, art, ref, akteur)
    if menge == 0 then return end
    local cid, name
    if type(akteur) == 'number' then cid, name = FW.cid(akteur), FW.name(akteur) else name = akteur end
    MySQL.insert('INSERT INTO ds_firmen_lagerjournal (firma, standort, item, menge, art, ref, akteur, akteur_name) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        { f.id, s and s.id or nil, item, menge, art, ref and tostring(ref):sub(1, 60) or nil, cid, name and tostring(name):sub(1, 100) or nil })
end

---------------------------------------------------------------------------
-- Bestände
---------------------------------------------------------------------------

local function zaehlenNach(id, set)
    for _, i in pairs(ox:GetInventoryItems(id) or {}) do set[i.name] = (set[i.name] or 0) + i.count end
    return set
end

function Lager.regalBestand(f, s)
    local bestand = {}
    for _, item in pairs(ox:GetInventoryItems(F.regalId(f, s)) or {}) do
        if verkaufbar(item) then bestand[item.name] = (bestand[item.name] or 0) + item.count end
    end
    return bestand
end

---Bestand je Artikel an einer Fläche: { [item] = { lager = n, regal = n } }
function Lager.bestand(f, s)
    local l, r = zaehlenNach(F.lagerId(f, s), {}), F.typVonStandort(s).regal and zaehlenNach(F.regalId(f, s), {}) or {}
    local out = {}
    for item, n in pairs(l) do out[item] = { lager = n, regal = 0 } end
    for item, n in pairs(r) do out[item] = out[item] or { lager = 0, regal = 0 } out[item].regal = n end
    return out
end

---Gesamtbestand über alle Flächen: { [item] = n }
function Lager.gesamt(f)
    local out = {}
    for _, s in ipairs(F.standorteVon(f)) do
        for item, b in pairs(Lager.bestand(f, s)) do out[item] = (out[item] or 0) + b.lager + b.regal end
    end
    return out
end

---Artikel unter Mindestbestand: { { item, bestand, mindest } }
function Lager.unterMindest(f)
    local l, gesamt = {}, nil
    for item, a in pairs(f.artikel or {}) do
        if (a.mindest or 0) > 0 then
            gesamt = gesamt or Lager.gesamt(f)
            if (gesamt[item] or 0) < a.mindest then l[#l + 1] = { item = item, bestand = gesamt[item] or 0, mindest = a.mindest } end
        end
    end
    table.sort(l, function(a, b) return a.item < b.item end)
    return l
end

---------------------------------------------------------------------------
-- Einrichten (Stashes, Shop, Garage) je Fläche
---------------------------------------------------------------------------

function Lager.shopAktualisieren(f, s)
    if not s then for _, x in ipairs(F.standorteVon(f)) do Lager.shopAktualisieren(f, x) end return end
    if not F.typVonStandort(s).regal then return end
    local theke = s.punkte.theke and F.v3(s.punkte.theke)
    if not theke then return end
    local inventar = {}
    for name, anzahl in pairs(Lager.regalBestand(f, s)) do
        local a = Lager.artikel(f, name)
        local preis = a and tonumber(a.vk)
        if preis and preis > 0 then inventar[#inventar + 1] = { name = name, price = preis, count = anzahl } end
    end
    table.sort(inventar, function(a, b) return a.name < b.name end)
    local typ = F.shopTyp(f, s)
    for _, id in ipairs(GetPlayers()) do
        local inv = ox:GetInventory(tonumber(id))
        if inv and inv.currentShop == typ .. ' 1' then TriggerClientEvent('ox_inventory:closeInventory', tonumber(id)) end
    end
    ox:RegisterShop(typ, {
        name = F.istHauptsitz(f, s) and f.name or ('%s (%s)'):format(f.name, s.name), inventory = inventar, locations = { theke },
        targets = { { loc = theke, length = 2.0, width = 2.0, heading = 0.0, minZ = theke.z - 1.5, maxZ = theke.z + 1.5, distance = 3.0 } },
    })
end

function Lager.garageRegistrieren(f, s)
    if not s then for _, x in ipairs(F.standorteVon(f)) do Lager.garageRegistrieren(f, x) end return end
    if not s.punkte.garage or not FW.started('qbx_garages') then return end
    local id = f.id
    exports.qbx_garages:RegisterGarage(F.shopTyp(f, s), {
        label = ('Firmenparkplatz: %s%s'):format(f.name, F.istHauptsitz(f, s) and '' or (' – ' .. s.name)), vehicleType = 'car', shared = true, maxSlots = Config.GarageStellplaetze,
        accessPoints = { { coords = F.v4(s.punkte.garage), spawn = F.v4(s.punkte.garageSpawn or s.punkte.garage) } },
        canAccess = function(src) return F.istMitglied(FW.cid(src), F.liste[id]) end,
    })
end

function Lager.einrichtenStandort(f, s)
    local name = F.istHauptsitz(f, s) and f.name or ('%s – %s'):format(f.name, s.name)
    ox:RegisterStash(F.lagerId(f, s), ('Lager – %s'):format(name), Config.Lager.slots, Config.Lager.gewicht, nil, GRUPPE)
    if F.typVonStandort(s).regal then ox:RegisterStash(F.regalId(f, s), ('Regal – %s'):format(name), Config.Regal.slots, Config.Regal.gewicht, nil, GRUPPE) end
    if s.shop then F.uebernommen[s.shop] = { firma = f.id, standort = s.id } end
    Lager.shopAktualisieren(f, s)
    Lager.garageRegistrieren(f, s)
end

function Lager.einrichten(f)
    f.artikel = f.artikel or {}
    for _, s in ipairs(F.standorteVon(f)) do Lager.einrichtenStandort(f, s) end
end

---Kurzübersicht Lager/Regal für das Dashboard (alle Flächen zusammen)
function Lager.uebersicht(f)
    local flaechen = F.standorteVon(f)
    if #flaechen == 0 then return nil end
    local lager, regal, hatRegal = { stueck = 0, set = {} }, { stueck = 0, set = {} }, false
    for _, s in ipairs(flaechen) do
        for item, b in pairs(Lager.bestand(f, s)) do
            if b.lager > 0 then lager.stueck = lager.stueck + b.lager lager.set[item] = true end
            if b.regal > 0 then regal.stueck = regal.stueck + b.regal regal.set[item] = true end
        end
        if F.typVonStandort(s).regal then hatRegal = true end
    end
    local function sorten(t) local n = 0 for _ in pairs(t.set) do n = n + 1 end return n end
    return { lager = { stueck = lager.stueck, sorten = sorten(lager) }, regal = hatRegal and { stueck = regal.stueck, sorten = sorten(regal) } or nil,
        flaechen = #flaechen, unterMindest = #Lager.unterMindest(f) }
end

---Stash-ID → Firma, Fläche, Art ('lager'|'regal')
function Lager.stashInfo(id)
    if type(id) ~= 'string' or id:sub(1, 6) ~= 'firma_' then return nil end
    local fid, art, sid = id:match('^firma_(%d+)_(%a+)_(%d+)$')
    if not fid then fid, art = id:match('^firma_(%d+)_(%a+)$') end
    if art ~= 'lager' and art ~= 'regal' then return nil end
    local f = F.liste[tonumber(fid)]
    if not f then return nil end
    local s
    if sid then s = F.standortDerFirma(f, sid) else s = F.standortVon(f) end
    if not s then return nil end
    return f, s, art
end

---------------------------------------------------------------------------
-- Callbacks (Punkte am Standort)
---------------------------------------------------------------------------

lib.callback.register('ds_firmen:server:lagerOeffnen', function(src, firmaId, welches, standortId)
    local f = F.firmaFuer(src, firmaId)
    if not f or not F.darf(src, f, 'lager.verwalten') then return false, 'Dafür fehlt dir das Recht.' end
    local s
    if standortId then s = F.standortDerFirma(f, standortId) else s = F.standortVon(f) end
    if not s then return false end
    if welches == 'regal' then
        if not F.typVonStandort(s).regal or not F.nahAnPunkt(src, s, 'theke', 4.0) then return false end
        ox:forceOpenInventory(src, 'stash', F.regalId(f, s))
    else
        if not F.nahAnPunkt(src, s, 'lager', 4.0) then return false end
        ox:forceOpenInventory(src, 'stash', F.lagerId(f, s))
    end
    return true
end)

function Lager.preisSetzen(src, f, item, preis)
    if not F.darf(src, f, 'preise.setzen') then return false, 'Dafür fehlt dir das Recht.' end
    if type(item) ~= 'string' or not ox:Items(item) then return false end
    preis = math.floor(tonumber(preis) or 0)
    Lager.artikelSpeichern(f, item, { vk = preis > 0 and F.clamp(preis, 1, Config.Artikel.maxVk) or false })
    Lager.shopAktualisieren(f)
    Audit.log(f.id, src, 'preise.setzen', { item = item, preis = preis })
    return true, preis > 0 and ('Preis gesetzt: %s.'):format(F.money(preis)) or 'Wird nicht mehr verkauft.'
end

lib.callback.register('ds_firmen:server:preis', function(src, firmaId, item, preis)
    if not F.drossel(src, 'preis', 500) then return false, 'Einen Moment …' end
    local f = F.firmaFuer(src, firmaId)
    if not f then return false end
    return Lager.preisSetzen(src, f, item, preis)
end)

function Lager.oeffnen(src, f, offen)
    if not F.darf(src, f, 'firma.oeffnen') then return false, 'Dafür fehlt dir das Recht.' end
    f.offen = offen == true
    F.speichern(f)
    for _, s in ipairs(F.standorteVon(f)) do F.senden(s) end
    Audit.log(f.id, src, 'firma.oeffnen', { offen = f.offen })
    FW.log(('„%s“ ist jetzt %s (%s)'):format(f.name, f.offen and 'geöffnet' or 'geschlossen', FW.name(src)), { source = src })
    return true, f.offen and 'Geöffnet – Kunden können am Tresen einkaufen.' or 'Geschlossen.'
end

---Kasse: Mitarbeiter im Dienst kassiert einen Kunden ab (Kunde stimmt zu)
function Lager.kassieren(src, f, ziel, betrag, zweck)
    ziel = tonumber(ziel)
    betrag = math.floor(tonumber(betrag) or 0)
    if not F.darf(src, f, 'kasse.kassieren') then return false, 'Dafür fehlt dir das Recht.' end
    if F.dienst[src] ~= f.id then return false, 'Nur im Dienst.' end
    if not ziel or ziel == src or not FW.spieler(ziel) then return false end
    if betrag < 1 or betrag > 100000 then return false, 'Ungültiger Betrag.' end
    if #(FW.pos(src) - FW.pos(ziel)) > 5.0 then return false, 'Der Kunde muss vor dir stehen.' end
    zweck = Validierung.text(zweck, 1, 80) or 'Einkauf'
    if not F.zustimmung(ziel, ('%s (%s) kassiert %s für: %s. Bezahlen?'):format(f.name, FW.name(src), F.money(betrag), zweck)) then
        return false, 'Der Kunde hat nicht bezahlt.'
    end
    local ok, art = Finanzen.kasseZahlt(ziel, betrag, ('%s: %s'):format(f.name, zweck))
    if not ok then return false, 'Der Kunde kann nicht bezahlen.' end
    if not Finanzen.einnahme(f, betrag, zweck, FW.name(ziel), src) then
        FW.gutschreiben(ziel, art == 'bar' and 'cash' or 'bank', betrag, ('Erstattung %s'):format(f.name))
        return false, 'Buchung fehlgeschlagen – der Kunde hat sein Geld zurück.'
    end
    FW.notify(ziel, ('%s an %s bezahlt (%s).'):format(F.money(betrag), f.name, art), 'success')
    Audit.log(f.id, src, 'kasse.kassieren', { kunde = FW.name(ziel), betrag = betrag, zweck = zweck })
    Bewertungen.anlass(FW.cid(ziel), f, 'Einkauf an der Kasse')
    FW.log(('Kasse „%s“: %s kassiert %s von %s (%s)'):format(f.name, FW.name(src), F.money(betrag), FW.name(ziel), zweck), { source = src, target = ziel })
    return true, ('%s kassiert (%s).'):format(F.money(betrag), art)
end

lib.callback.register('ds_firmen:server:kassieren', function(src, firmaId, ziel, betrag, zweck)
    local f = F.firmaFuer(src, firmaId)
    if not f then return false end
    return Lager.kassieren(src, f, ziel, betrag, zweck)
end)

---------------------------------------------------------------------------
-- Selbstbedienung und Lagerbewegungen (ox_inventory-Hooks)
---------------------------------------------------------------------------

---Shop-Typ → Firma, Fläche („firma_<id>“ = Hauptsitz, „firma_<id>_<standort>“ = Filiale)
local function firmaVonShop(shopType)
    if type(shopType) ~= 'string' then return nil end
    local fid, sid = shopType:match('^firma_(%d+)_(%d+)$')
    if not fid then fid = shopType:match('^firma_(%d+)$') end
    local f = fid and F.liste[tonumber(fid)]
    if not f then return nil end
    local s
    if sid then s = F.standortDerFirma(f, sid) else s = F.standortVon(f) end
    if not s then return nil end
    return f, s
end
Lager.firmaVonShop = firmaVonShop

---Lagerbewegung durch einen Spieler prüfen (vorher) bzw. verbuchen (nachher, nur bei Erfolg)
---@return boolean erlaubt
function Lager.bewegungPruefen(p)
    if p.fromInventory == p.toInventory then return true end
    local von = { Lager.stashInfo(p.fromInventory) }
    local nach = { Lager.stashInfo(p.toInventory) }
    -- Entnahme (auch beim Tauschen) nur mit Recht „lager.entnehmen“
    if von[1] and not F.darf(p.source, von[1], 'lager.entnehmen') then
        FW.notify(p.source, 'Entnehmen darfst du hier nicht (Recht „Ware entnehmen“).', 'error')
        return false
    end
    if nach[1] and not F.darf(p.source, nach[1], 'lager.verwalten') then return false end
    return true
end

function Lager.bewegungVerbuchen(p)
    if p.fromInventory == p.toInventory then return end
    local vf, vs = Lager.stashInfo(p.fromInventory)
    local nf, ns = Lager.stashInfo(p.toInventory)
    local von = type(p.fromSlot) == 'table' and p.fromSlot or nil
    local zurueck = p.action == 'swap' and type(p.toSlot) == 'table' and p.toSlot or nil
    if von then
        local n = tonumber(p.count) or von.count or 0
        if p.action == 'swap' then n = von.count or n end
        if vf then Lager.journal(vf, vs, von.name, -n, 'entnahme', nil, p.source) end
        if nf then Lager.journal(nf, ns, von.name, n, 'einlage', nil, p.source) end
    end
    if zurueck then
        if nf then Lager.journal(nf, ns, zurueck.name, -(zurueck.count or 0), 'entnahme', nil, p.source) end
        if vf then Lager.journal(vf, vs, zurueck.name, zurueck.count or 0, 'einlage', nil, p.source) end
    end
end

CreateThread(function()
    while not FW.started('ox_inventory') do Wait(500) end

    ox:registerHook('openShop', function(p)
        local key = ('%s %s'):format(p.shopType, tostring(p.shopId))
        local u = F.uebernommen[key]
        local uf = u and F.liste[u.firma]
        if uf then
            local src, typ = p.source, F.shopTyp(uf, F.standortDerFirma(uf, u.standort))
            SetTimeout(300, function() TriggerClientEvent('ds_firmen:client:laden', src, typ) end)
            return false
        end
        local f = firmaVonShop(p.shopType)
        if f then
            if not f.offen then FW.notify(p.source, ('„%s“ hat gerade geschlossen.'):format(f.name), 'error') return false end
            if not p.items or #p.items == 0 then FW.notify(p.source, ('Bei „%s“ ist das Regal leer.'):format(f.name), 'error') return false end
        elseif p.shopType and p.shopType:match('^firma_') then
            return false
        end
    end, {})

    -- Nur Käufe, bei denen wir schon Ware aus dem Regal genommen haben, dürfen bei Abbruch zurückgelegt werden
    -- (das Nachher-Ereignis meldet „fehlgeschlagen“ auch, wenn unser eigener Hook vorher abgelehnt hat).
    -- Die Einnahme wird erst nach erfolgreichem Kauf gebucht: ein späterer Hook (z. B. ds_rucksack) kann noch ablehnen.
    local entnommen = {} -- [kaufKey] = { { einnahme }, … } in Reihenfolge
    local function kaufKey(p) return ('%s:%s:%s:%s'):format(p.source, p.shopType, p.itemName, p.count) end
    local kaufHook = ox:registerHook('buyItem', function(p)
        local f, s = firmaVonShop(p.shopType)
        if not f then return end
        if not f.offen then return false end
        if (ox:Search(F.regalId(f, s), 'count', p.itemName) or 0) < p.count then return false end
        if not ox:RemoveItem(F.regalId(f, s), p.itemName, p.count) then return false end
        local k = kaufKey(p)
        local label = ox:Items(p.itemName)?.label or p.itemName
        entnommen[k] = entnommen[k] or {}
        table.insert(entnommen[k], { firma = f.id, preis = p.totalPrice, text = ('%dx %s (Selbstbedienung)'):format(p.count, label), kaeufer = FW.name(p.source) })
        Lager.journal(f, s, p.itemName, -p.count, 'verkauf', 'Selbstbedienung', FW.name(p.source))
    end, { inventoryFilter = { '^firma_%d+' } })
    -- Kauf scheitert nach dem Hook (z. B. Kunde kann nicht zahlen): Ware zurück ins Regal
    AddEventHandler(kaufHook, function(erfolg, p)
        local k = kaufKey(p)
        local kauf = entnommen[k] and table.remove(entnommen[k], 1)
        if not kauf then return end
        if #entnommen[k] == 0 then entnommen[k] = nil end
        if erfolg then
            local fk = F.liste[kauf.firma]
            local cid = FW.cid(p.source)
            -- eigener Thread wie bisher: Buchen wartet auf die Datenbank, das Ereignis läuft im Aufruf von ox_inventory
            if fk then SetTimeout(0, function()
                Finanzen.einnahme(fk, kauf.preis, kauf.text, kauf.kaeufer)
                Bewertungen.anlass(cid, fk, 'Einkauf')
            end) end
            return
        end
        local f, s = firmaVonShop(p.shopType)
        if not f then return end
        ox:AddItem(F.regalId(f, s), p.itemName, p.count)
        Lager.journal(f, s, p.itemName, p.count, 'rueckgabe', 'Kauf abgebrochen', FW.name(p.source))
        Lager.shopAktualisieren(f, s)
    end)

    local filter = { inventoryFilter = { '^firma_%d+_lager', '^firma_%d+_regal' } }
    local bewegungHook = ox:registerHook('swapItems', function(p)
        if not Lager.bewegungPruefen(p) then return false end
        for _, inv in ipairs({ p.fromInventory, p.toInventory }) do
            local f, s, art = Lager.stashInfo(inv)
            if f and art == 'regal' then SetTimeout(300, function() if F.liste[f.id] then Lager.shopAktualisieren(f, s) end end) end
        end
    end, filter)
    AddEventHandler(bewegungHook, function(erfolg, p) if erfolg then Lager.bewegungVerbuchen(p) end end)
end)
