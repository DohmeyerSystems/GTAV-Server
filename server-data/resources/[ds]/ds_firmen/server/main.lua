-- ds_firmen (Server): Start (Migrationen → Laden), Spieler-Events, Exporte für andere Resources.
local F = Firmen

CreateThread(function()
    while not FW.started('oxmysql') or not FW.started('ox_inventory') do Wait(200) end
    Wait(2000)
    if DB.start() then F.laden() end
end)

AddEventHandler('onResourceStart', function(res)
    if not F.geladen then return end
    if res == 'qbx_garages' then SetTimeout(2000, function() for _, f in pairs(F.liste) do Lager.garageRegistrieren(f) end end) end
    if res == 'ox_inventory' then SetTimeout(3000, function() for _, f in pairs(F.liste) do F.einrichten(f) end end) end
    if res == 'Renewed-Banking' then SetTimeout(3000, function()
        local mit = Finanzen.mitJournal()
        for _, f in pairs(F.liste) do Finanzen.kontoAnlegen(f) Finanzen.eroeffnen(f, mit) end
    end) end
end)

AddEventHandler('QBCore:Server:PlayerLoaded', function(p)
    local src = p and p.PlayerData and p.PlayerData.source or source
    SetTimeout(2000, function()
        if not FW.spieler(src) then return end
        F.meineSenden(src)
        local cid = FW.cid(src)
        -- Bank-Zugriff nachziehen (auch Entzug nach Entlassung, während man offline war)
        for _, f in pairs(F.liste) do
            if F.istMitglied(cid, f) or (f.daten.bank and f.daten.bank[cid]) then Finanzen.kontoZugriff(f) end
        end
    end)
end)

AddEventHandler('playerDropped', function() F.dienst[source] = nil end)

lib.callback.register('ds_firmen:server:daten', function(src)
    local list = {}
    for _, s in pairs(F.standorte) do list[#list + 1] = F.oeffentlich(s) end
    return { standorte = list, meine = F.meineDaten(src) }
end)

-- Regal und Preise (Kontextmenü „Preise festlegen“)
lib.callback.register('ds_firmen:server:regal', function(src, firmaId)
    local f = F.firmaFuer(src, firmaId)
    if not f or not F.darf(src, f, 'preise.setzen') then return nil end
    local regal = {}
    local summe = {}
    for _, s in ipairs(F.standorteVon(f)) do
        if F.typVonStandort(s).regal then for name, n in pairs(Lager.regalBestand(f, s)) do summe[name] = (summe[name] or 0) + n end end
    end
    for name, anzahl in pairs(summe) do
        local a = Lager.artikel(f, name)
        regal[#regal + 1] = { item = name, label = exports.ox_inventory:Items(name)?.label or name, anzahl = anzahl, preis = a and a.vk }
    end
    table.sort(regal, function(a, b) return a.label < b.label end)
    return regal
end)

---------------------------------------------------------------------------
-- Für andere Resources
---------------------------------------------------------------------------

---Hauptfirma eines Spielers (im Dienst, sonst die erste) – Felder wie bisher (ds_handy)
exports('GetFirma', function(src)
    local f = F.hauptfirma(src)
    return f and { id = f.id, name = f.name, typ = f.typ, branche = f.branche, inhaber = f.inhaber == FW.cid(src), dienst = F.dienst[src] == f.id } or nil
end)

---Alle Firmen eines Spielers
exports('GetFirmen', function(src)
    local out = {}
    for _, f in ipairs(F.firmenVon(FW.cid(src))) do
        out[#out + 1] = { id = f.id, name = f.name, branche = f.branche, inhaber = f.inhaber == FW.cid(src), dienst = F.dienst[src] == f.id }
    end
    return out
end)

---ds_billing: Person hat eine Firmenrechnung bezahlt → Journal, Umsatzsteuer, Auftrag (true = verbucht)
exports('RechnungBezahlt', function(bill, zahler) return Rechnungen.bezahlt(bill, zahler) end)

---ds_vehicleshop: Fahrzeugkauf auf Firmenkosten (Recht „Fuhrpark verwalten“, Tageslimit). → ok, fehler, buchungId, halterCid
exports('FahrzeugKaufBezahlen', function(src, firmaId, preis, bezeichnung, key)
    return Fuhrpark.kaufBezahlen(src, firmaId, preis, bezeichnung, Buchhaltung.schluessel(src, key))
end)
exports('FahrzeugKaufErstatten', function(firmaId, buchung, preis) Fuhrpark.kaufErstatten(firmaId, buchung, preis) end)
exports('FahrzeugKaufRegistrieren', function(src, firmaId, fahrzeug, kennzeichen, modell, bezeichnung)
    return Fuhrpark.kaufRegistrieren(src, firmaId, fahrzeug, kennzeichen, modell, bezeichnung)
end)

---Hat der Spieler in dieser Firma das Recht? (Rechtekatalog config/rechte.lua)
exports('Darf', function(src, firmaId, recht)
    local f = F.firmaFuer(src, firmaId)
    return f ~= nil and F.darf(src, f, recht)
end)
