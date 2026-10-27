-- Lager, Regal, Selbstbedienung (ox_inventory-Shop aus dem Regal), Kasse, Preise, Garage.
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

function Lager.regalBestand(f)
    local bestand = {}
    for _, item in pairs(ox:GetInventoryItems(F.regalId(f)) or {}) do
        if verkaufbar(item) then bestand[item.name] = (bestand[item.name] or 0) + item.count end
    end
    return bestand
end

function Lager.shopAktualisieren(f)
    if not F.typOf(f).regal then return end
    local s = F.standortVon(f)
    local theke = s and F.v3(s.punkte.theke)
    if not theke then return end
    local inventar = {}
    for name, anzahl in pairs(Lager.regalBestand(f)) do
        local preis = tonumber(f.daten.preise[name])
        if preis and preis > 0 then inventar[#inventar + 1] = { name = name, price = preis, count = anzahl } end
    end
    table.sort(inventar, function(a, b) return a.name < b.name end)
    for _, id in ipairs(GetPlayers()) do
        local inv = ox:GetInventory(tonumber(id))
        if inv and inv.currentShop == F.shopTyp(f) .. ' 1' then TriggerClientEvent('ox_inventory:closeInventory', tonumber(id)) end
    end
    ox:RegisterShop(F.shopTyp(f), {
        name = f.name, inventory = inventar, locations = { theke },
        targets = { { loc = theke, length = 2.0, width = 2.0, heading = 0.0, minZ = theke.z - 1.5, maxZ = theke.z + 1.5, distance = 3.0 } },
    })
end

function Lager.garageRegistrieren(f)
    local s = F.standortVon(f)
    if not s or not s.punkte.garage or not FW.started('qbx_garages') then return end
    exports.qbx_garages:RegisterGarage(F.shopTyp(f), {
        label = ('Firmenparkplatz: %s'):format(f.name), vehicleType = 'car', shared = true, maxSlots = Config.GarageStellplaetze,
        accessPoints = { { coords = F.v4(s.punkte.garage), spawn = F.v4(s.punkte.garageSpawn or s.punkte.garage) } },
        canAccess = function(src) return F.istMitglied(FW.cid(src), F.liste[f.id]) end,
    })
end

function Lager.einrichten(f)
    if not F.standortVon(f) then return end -- Firmen ohne Gewerbefläche haben (noch) kein Lager
    ox:RegisterStash(F.lagerId(f), ('Lager – %s'):format(f.name), Config.Lager.slots, Config.Lager.gewicht, nil, GRUPPE)
    if F.typOf(f).regal then ox:RegisterStash(F.regalId(f), ('Regal – %s'):format(f.name), Config.Regal.slots, Config.Regal.gewicht, nil, GRUPPE) end
    Lager.shopAktualisieren(f)
    Lager.garageRegistrieren(f)
end

---Kurzübersicht Lager/Regal für das Dashboard
function Lager.uebersicht(f)
    if not F.standortVon(f) then return nil end
    local function zaehlen(id)
        local n, sorten, set = 0, 0, {}
        for _, i in pairs(ox:GetInventoryItems(id) or {}) do
            n = n + i.count
            if not set[i.name] then set[i.name] = true sorten = sorten + 1 end
        end
        return { stueck = n, sorten = sorten }
    end
    return { lager = zaehlen(F.lagerId(f)), regal = F.typOf(f).regal and zaehlen(F.regalId(f)) or nil }
end

---------------------------------------------------------------------------
-- Callbacks (Punkte am Standort)
---------------------------------------------------------------------------

lib.callback.register('ds_firmen:server:lagerOeffnen', function(src, firmaId, welches)
    local f = F.firmaFuer(src, firmaId)
    if not f or not F.darf(src, f, 'lager.verwalten') then return false, 'Dafür fehlt dir das Recht.' end
    local s = F.standortVon(f)
    if welches == 'regal' then
        if not F.typOf(f).regal or not F.nahAnPunkt(src, s, 'theke', 4.0) then return false end
        ox:forceOpenInventory(src, 'stash', F.regalId(f))
    else
        if not F.nahAnPunkt(src, s, 'lager', 4.0) then return false end
        ox:forceOpenInventory(src, 'stash', F.lagerId(f))
    end
    return true
end)

function Lager.preisSetzen(src, f, item, preis)
    if not F.darf(src, f, 'preise.setzen') then return false, 'Dafür fehlt dir das Recht.' end
    if type(item) ~= 'string' or not ox:Items(item) then return false end
    preis = math.floor(tonumber(preis) or 0)
    f.daten.preise[item] = preis > 0 and F.clamp(preis, 1, 1000000) or nil
    F.speichern(f)
    Lager.shopAktualisieren(f)
    Audit.log(f.id, src, 'preise.setzen', { item = item, preis = preis })
    return true, preis > 0 and ('Preis gesetzt: %s.'):format(F.money(preis)) or 'Wird nicht mehr verkauft.'
end

lib.callback.register('ds_firmen:server:preis', function(src, firmaId, item, preis)
    local f = F.firmaFuer(src, firmaId)
    if not f then return false end
    return Lager.preisSetzen(src, f, item, preis)
end)

function Lager.oeffnen(src, f, offen)
    if not F.darf(src, f, 'firma.oeffnen') then return false, 'Dafür fehlt dir das Recht.' end
    f.offen = offen == true
    F.speichern(f)
    F.senden(F.standortVon(f))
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
    FW.log(('Kasse „%s“: %s kassiert %s von %s (%s)'):format(f.name, FW.name(src), F.money(betrag), FW.name(ziel), zweck), { source = src, target = ziel })
    return true, ('%s kassiert (%s).'):format(F.money(betrag), art)
end

lib.callback.register('ds_firmen:server:kassieren', function(src, firmaId, ziel, betrag, zweck)
    local f = F.firmaFuer(src, firmaId)
    if not f then return false end
    return Lager.kassieren(src, f, ziel, betrag, zweck)
end)

---------------------------------------------------------------------------
-- Selbstbedienung (ox_inventory-Hooks)
---------------------------------------------------------------------------

local function firmaVonShop(shopType)
    local id = type(shopType) == 'string' and tonumber(shopType:match('^firma_(%d+)$'))
    return id and F.liste[id]
end

CreateThread(function()
    while not FW.started('ox_inventory') do Wait(500) end

    ox:registerHook('openShop', function(p)
        local key = ('%s %s'):format(p.shopType, tostring(p.shopId))
        local id = F.uebernommen[key]
        if id and F.liste[id] then
            local src = p.source
            SetTimeout(300, function() TriggerClientEvent('ds_firmen:client:laden', src, id) end)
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

    ox:registerHook('buyItem', function(p)
        local f = firmaVonShop(p.shopType)
        if not f then return end
        if not f.offen then return false end
        if (ox:Search(F.regalId(f), 'count', p.itemName) or 0) < p.count then return false end
        if not ox:RemoveItem(F.regalId(f), p.itemName, p.count) then return false end
        local label = ox:Items(p.itemName)?.label or p.itemName
        local kaeufer = FW.name(p.source)
        SetTimeout(0, function() Finanzen.einnahme(f, p.totalPrice, ('%dx %s (Selbstbedienung)'):format(p.count, label), kaeufer) end)
    end, {})

    ox:registerHook('swapItems', function(p)
        for _, inv in ipairs({ p.fromInventory, p.toInventory }) do
            local id = type(inv) == 'string' and tonumber(inv:match('^firma_(%d+)_regal$'))
            if id and F.liste[id] then SetTimeout(300, function() if F.liste[id] then Lager.shopAktualisieren(F.liste[id]) end end) end
        end
    end, {})
end)
