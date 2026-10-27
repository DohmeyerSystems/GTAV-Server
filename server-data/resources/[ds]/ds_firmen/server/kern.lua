-- Kern: Zustand, Hilfsfunktionen, Mitgliedschaften (n:m), Speichern, öffentliche Daten, Laden, Auflösen.
Firmen = {
    standorte = {},   -- [id] = { id, name, typ, preis, pacht, punkte, shop, besitzer (firmaId) }
    liste = {},       -- [id] = Firma (nur status 'aktiv')
    mitglieder = {},  -- [firmaId][citizenid] = { name, rolle (id), seit }
    rollen = {},      -- [firmaId][rolleId] = { id, rang, name, lohn, rechte = {…}, alles }
    proCid = {},      -- [citizenid] = { [firmaId] = true } (Inhaber und Mitarbeiter)
    dienst = {},      -- [src] = firmaId (höchstens eine Firma gleichzeitig)
    uebernommen = {}, -- ['General 1'] = { firma, standort }
    geladen = false,
}
local F = Firmen
local ox = exports.ox_inventory

---------------------------------------------------------------------------
-- Hilfsfunktionen
---------------------------------------------------------------------------

function F.money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end
function F.enc(v) return v and json.encode(v) or nil end
function F.dec(s)
    if not s or s == '' then return nil end
    local ok, v = pcall(json.decode, s)
    return ok and v or nil
end
function F.v3(t) return t and vec3(t.x, t.y, t.z) end
function F.v4(t) return t and vec4(t.x, t.y, t.z, t.w or 0.0) end
function F.clamp(v, a, b) return math.max(a, math.min(b, v)) end

function F.typOf(f) return Config.Typen[f.typ] or {} end
function F.branche(f) return Config.Branchen[f.branche or f.typ] or { key = f.typ, label = (Config.Typen[f.typ] or {}).label or f.typ, sitz = { 'standort' }, limits = { mitarbeiter = 25 } } end
---Zusatzmodul der Branche aktiv? ('gastro', 'logistik' – config/branchen.lua)
function F.hatModul(f, modul)
    for _, m in ipairs(F.branche(f).module or {}) do if m == modul then return true end end
    return false
end

---Hauptsitz (Gewerbefläche aus ds_firmen.standort) oder nil
function F.standortVon(f) return f.standort and F.standorte[f.standort] or nil end
function F.typVonStandort(s) return Config.Typen[s and s.typ or ''] or {} end
function F.istHauptsitz(f, s) return s ~= nil and f.standort == s.id end

---Alle Gewerbeflächen einer Firma: Hauptsitz zuerst, dann Filialen (nach ID)
function F.standorteVon(f)
    local l = {}
    for _, s in pairs(F.standorte) do
        if s.besitzer == f.id or s.id == f.standort then l[#l + 1] = s end
    end
    table.sort(l, function(a, b)
        if (a.id == f.standort) ~= (b.id == f.standort) then return a.id == f.standort end
        return a.id < b.id
    end)
    return l
end

---Firma, der eine Gewerbefläche gehört
function F.firmaVonStandort(s)
    if not s then return nil end
    if s.besitzer and F.liste[s.besitzer] then return F.liste[s.besitzer] end
    for _, f in pairs(F.liste) do if f.standort == s.id then return f end end
    return nil
end

---Gewerbefläche dieser Firma per ID (nil, wenn sie ihr nicht gehört)
function F.standortDerFirma(f, id)
    local s = F.standorte[tonumber(id) or 0]
    if s and (s.besitzer == f.id or s.id == f.standort) then return s end
    return nil
end

---Erste Gewerbefläche der Firma mit Punkt in Reichweite (z. B. 'station', 'buero', 'lager')
function F.standortAmPunkt(src, f, punkt, r)
    for _, s in ipairs(F.standorteVon(f)) do if F.nahAnPunkt(src, s, punkt, r) then return s end end
    return nil
end

---Ist der Spieler an irgendeiner Gewerbefläche der Firma? (nil, wenn die Firma keine hat)
function F.anFirmenstandort(src, f, r)
    local l = F.standorteVon(f)
    if #l == 0 then return nil end
    for _, s in ipairs(l) do if F.nahAmStandort(src, s, r) then return true end end
    return false
end

function F.konto(f) return ('firma_%d'):format(f.id) end
-- Lager/Regal/Shop/Garage: Hauptsitz wie bisher (keine Umbenennung bestehender Stashes), Filialen mit Standort-ID
local function hauptsitz(f, s) return not s or s.id == f.standort end
function F.lagerId(f, s) return hauptsitz(f, s) and ('firma_%d_lager'):format(f.id) or ('firma_%d_lager_%d'):format(f.id, s.id) end
function F.regalId(f, s) return hauptsitz(f, s) and ('firma_%d_regal'):format(f.id) or ('firma_%d_regal_%d'):format(f.id, s.id) end
function F.shopTyp(f, s) return hauptsitz(f, s) and ('firma_%d'):format(f.id) or ('firma_%d_%d'):format(f.id, s.id) end

function F.nahAnPunkt(src, s, punkt, r)
    local p = s and s.punkte[punkt]
    return p ~= nil and #(FW.pos(src) - F.v3(p)) <= (r or 3.0)
end

function F.nahAmStandort(src, s, r)
    if not s then return false end
    for _, p in pairs(s.punkte) do
        if #(FW.pos(src) - F.v3(p)) <= r then return true end
    end
    return false
end

---Zustimmung einer Person (Dialog beim Ziel)
function F.zustimmung(ziel, frage)
    local ok, antwort = pcall(lib.callback.await, 'ds_firmen:client:zustimmung', ziel, frage)
    return ok and antwort == true
end

---------------------------------------------------------------------------
-- Mitgliedschaften
---------------------------------------------------------------------------

local function indexSetzen(cid, firmaId, an)
    if not cid then return end
    F.proCid[cid] = F.proCid[cid] or {}
    F.proCid[cid][firmaId] = an or nil
    if not next(F.proCid[cid]) then F.proCid[cid] = nil end
end
F.indexSetzen = indexSetzen

---Alle Firmen eines Charakters (aufsteigend nach ID)
function F.firmenVon(cid)
    local l = {}
    for id in pairs(F.proCid[cid] or {}) do if F.liste[id] then l[#l + 1] = F.liste[id] end end
    table.sort(l, function(a, b) return a.id < b.id end)
    return l
end

function F.istMitglied(cid, f) return cid ~= nil and f ~= nil and (f.inhaber == cid or (F.mitglieder[f.id] and F.mitglieder[f.id][cid] ~= nil)) end
function F.anzahlMitgliedschaften(cid) local n = 0 for _ in pairs(F.proCid[cid] or {}) do n = n + 1 end return n end
function F.eigeneFirmen(cid) local n = 0 for _, f in pairs(F.liste) do if f.inhaber == cid then n = n + 1 end end return n end
function F.anzahlMitarbeiter(f) local n = 0 for _ in pairs(F.mitglieder[f.id] or {}) do n = n + 1 end return n end

F.sperren = {}

---Synchrone Sperre (Phase 9): Zwischen zwei MySQL-…await kann ein zweiter, gleichzeitiger Aufruf dazwischenkommen und mit
---veraltetem Zustand prüfen. Alles, was Geld oder Eigentum bewegt, läuft je Schlüssel (z. B. 'firma:12') nur einmal gleichzeitig.
function F.exklusiv(schluessel, fn, ...)
    if F.sperren[schluessel] then return false, 'Der Vorgang läuft bereits – einen Moment.' end
    F.sperren[schluessel] = true
    local erg = table.pack(pcall(fn, ...))
    F.sperren[schluessel] = nil
    if not erg[1] then error(erg[2], 0) end
    return table.unpack(erg, 2, erg.n)
end

---Drossel für Callbacks außerhalb der API (die API hat ihr eigenes Ratenlimit): je Spieler und Art höchstens ein Aufruf je `ms`
local gedrosselt = {}
function F.drossel(src, art, ms)
    local t = GetGameTimer()
    local d = gedrosselt[src] or {}
    gedrosselt[src] = d
    if d[art] and t - d[art] < ms then return false end
    d[art] = t
    return true
end
AddEventHandler('playerDropped', function() gedrosselt[source] = nil end)

---Firma per ID, nur wenn der Spieler dazugehört (nicht während der Auflösung)
function F.firmaFuer(src, firmaId)
    local f = F.liste[tonumber(firmaId) or 0]
    if not f or f.aufloesend or not F.istMitglied(FW.cid(src), f) then return nil end
    return f
end

---Hauptfirma (für GetFirma/Handy): Firma im Dienst, sonst die erste
function F.hauptfirma(src)
    local cid = FW.cid(src)
    local d = F.dienst[src] and F.liste[F.dienst[src]]
    if d and F.istMitglied(cid, d) then return d end
    return F.firmenVon(cid)[1]
end

---------------------------------------------------------------------------
-- Speichern
---------------------------------------------------------------------------

function F.standortSpeichern(s)
    MySQL.update.await('UPDATE ds_firmen_standorte SET name = ?, typ = ?, preis = ?, pacht = ?, punkte = ?, status = ? WHERE id = ?',
        { s.name, s.typ, s.preis, s.pacht, F.enc(s.punkte), s.status or 'bereit', s.id })
end

function F.speichern(f)
    MySQL.update.await([[UPDATE ds_firmen SET name = ?, inhaber = ?, inhaber_name = ?, offen = ?, daten = ?, faellig = ?, rueckstand = ?,
        profil = ?, standort = ?, sitz_art = ?, sitz_ref = ? WHERE id = ?]],
        { f.name, f.inhaber, f.inhaberName, f.offen and 1 or 0, F.enc(f.daten), f.faellig, f.rueckstand,
          F.enc(f.profil), f.standort, f.sitzArt, f.sitzRef, f.id })
end

---------------------------------------------------------------------------
-- Öffentliche Daten für die Clients
---------------------------------------------------------------------------

function F.oeffentlich(s)
    local f = F.firmaVonStandort(s)
    return { id = s.id, name = s.name, typ = s.typ, preis = s.preis, pacht = s.pacht, punkte = s.punkte, shop = s.shop, status = s.status or 'bereit', tore = s.tore,
        firma = f and f.id or nil, firmaName = f and f.name or nil, offen = f and f.offen or false, shopTyp = f and F.shopTyp(f, s) or nil,
        filiale = f ~= nil and f.standort ~= s.id or nil }
end

function F.senden(s) if s then TriggerClientEvent('ds_firmen:client:standort', -1, F.oeffentlich(s)) end end

---Eigene Mitgliedschaften für den Client (Punkte am Standort, Rechte, Dienst)
function F.meineDaten(src)
    local cid = FW.cid(src)
    local l = {}
    for _, f in ipairs(F.firmenVon(cid)) do
        local r = F.rolle(src, f)
        l[#l + 1] = { id = f.id, name = f.name, typ = f.typ, branche = f.branche, standort = f.standort, inhaber = f.inhaber == cid,
            rolle = r and r.name, rechte = F.rechteSet(src, f) }
    end
    return { firmen = l, dienst = F.dienst[src] }
end

function F.meineSenden(src) TriggerClientEvent('ds_firmen:client:meine', src, F.meineDaten(src)) end

function F.mitgliederSenden(f)
    for cid in pairs(F.mitglieder[f.id] or {}) do local s = FW.srcVonCid(cid) if s then F.meineSenden(s) end end
    local s = FW.srcVonCid(f.inhaber)
    if s then F.meineSenden(s) end
end

---------------------------------------------------------------------------
-- Einrichten (Konto, Lager, Shop, Garage) und Laden
---------------------------------------------------------------------------

function F.einrichten(f)
    Finanzen.kontoAnlegen(f)
    Lager.einrichten(f)
    for _, s in ipairs(F.standorteVon(f)) do
        if s.shop then F.uebernommen[s.shop] = { firma = f.id, standort = s.id } end
    end
end

---Gewerbefläche einer Firma zuordnen bzw. freigeben (Speicher + DB)
function F.besitzerSetzen(s, f)
    s.besitzer = f and f.id or nil
    MySQL.update.await('UPDATE ds_firmen_standorte SET besitzer = ? WHERE id = ?', { s.besitzer, s.id })
end

local function firmaAusZeile(r)
    local daten = F.dec(r.daten) or {}
    daten.preise = daten.preise or {}
    daten.bank = daten.bank or {}
    return { id = r.id, standort = r.standort, name = r.name, typ = r.typ, branche = r.branche or r.typ, inhaber = r.inhaber, inhaberName = r.inhaber_name,
        offen = r.offen == 1 or r.offen == true, daten = daten, faellig = r.faellig, rueckstand = r.rueckstand,
        status = r.status, sitzArt = r.sitz_art or 'standort', sitzRef = r.sitz_ref, rechtsform = r.rechtsform,
        profil = F.dec(r.profil) or {}, erstellt = r.erstellt, ruf = tonumber(r.ruf) or Config.Ruf.start }
end
F.firmaAusZeile = firmaAusZeile

function F.laden()
    for _, r in ipairs(MySQL.query.await('SELECT * FROM ds_firmen_standorte') or {}) do
        F.standorte[r.id] = { id = r.id, name = r.name, typ = r.typ, preis = r.preis, pacht = r.pacht, punkte = F.dec(r.punkte) or {}, shop = r.shop, besitzer = r.besitzer,
            status = r.status or 'bereit', vorlage = r.vorlage, notiz = r.notiz, tore = F.dec(r.tore) or {} }
    end
    -- NPC-Läden als Standorte anlegen (einmalig)
    local vorhanden = {}
    for _, s in pairs(F.standorte) do if s.shop then vorhanden[s.shop] = true end end
    for _, l in ipairs(Config.Laeden) do
        local key = ('%s %d'):format(l.shop, l.id)
        if not vorhanden[key] then
            local p = { x = l.theke.x, y = l.theke.y, z = l.theke.z }
            local punkte = { theke = p, lager = p, buero = p }
            local t = Config.Typen.laden
            local id = MySQL.insert.await('INSERT INTO ds_firmen_standorte (name, typ, preis, pacht, punkte, shop) VALUES (?, ?, ?, ?, ?, ?)',
                { l.name, 'laden', t.preis, t.pacht, F.enc(punkte), key })
            F.standorte[id] = { id = id, name = l.name, typ = 'laden', preis = t.preis, pacht = t.pacht, punkte = punkte, shop = key }
        end
    end
    for _, r in ipairs(MySQL.query.await("SELECT * FROM ds_firmen WHERE status = 'aktiv'") or {}) do
        local f = firmaAusZeile(r)
        F.liste[f.id] = f
        indexSetzen(f.inhaber, f.id, true)
        local s = F.standortVon(f)
        if s and s.besitzer ~= f.id then F.besitzerSetzen(s, f) end
    end
    -- Flächen, deren Firma nicht (mehr) aktiv ist, wieder freigeben
    for _, s in pairs(F.standorte) do
        if s.besitzer and not F.liste[s.besitzer] then F.besitzerSetzen(s, nil) end
    end
    Lager.artikelLaden()
    Personal.laden()
    Fuhrpark.laden()
    Betriebe.laden()
    Anteile.laden()
    for _, f in pairs(F.liste) do F.einrichten(f) end
    local mitJournal = Finanzen.mitJournal()
    for _, f in pairs(F.liste) do Finanzen.eroeffnen(f, mitJournal) end
    F.geladen = true
end

---------------------------------------------------------------------------
-- Auflösen (Verkauf an die Stadt, Insolvenz, Team): Status statt Löschen
---------------------------------------------------------------------------

---@param opts? { verwerfen: boolean } Restguthaben verschwindet (Testfirmen: Testgeld darf nicht in die Staatskasse)
function F.aufloesen(f, grund, restAnInhaber, src, opts)
    -- nur einmal: ein zweiter Aufruf während der ersten Auflösung (await) würde Restguthaben und Rückkauf doppelt auszahlen
    if f.aufloesend then return false end
    f.aufloesend = true
    -- Erst die Staatsbank bedienen, dann das Restguthaben verteilen
    local okK, errK = pcall(Kredite.firmaAufgeloest, f)
    if not okK then FW.log(('Auflösung „%s“: Kreditabwicklung fehlgeschlagen: %s'):format(f.name, tostring(errK))) end
    local flaechen = F.standorteVon(f)
    local rest = Finanzen.kontostand(f)
    if rest > 0 and Finanzen.abbuchen(f, rest, 'Auflösung', grund, restAnInhaber and f.inhaberName or 'Staatskasse', 'aufloesung') then
        -- Testfirma: das Testgeld verschwindet. Anteilsgesellschaft: Restguthaben anteilig an alle Anteilseigner
        if opts and opts.verwerfen then rest = 0
        elseif restAnInhaber and Anteile.istAG(f) then Anteile.verteilen(f, rest, ('Auflösung %s'):format(f.name))
        elseif restAnInhaber then FW.gutschreiben(f.inhaber, 'bank', rest, ('Auflösung %s'):format(f.name))
        else Finanzen.anStaat(rest, 'Insolvenzmasse', f.name, f.name) end
    end
    for p, id in pairs(F.dienst) do if id == f.id then F.dienst[p] = nil end end
    if FW.started('ds_billing') then pcall(function() exports.ds_billing:FirmaAlleStornieren(f.id, ('Firma aufgelöst: %s'):format(grund)) end) end
    for _, s in ipairs(flaechen) do
        ox:ClearInventory(F.lagerId(f, s))
        if F.typVonStandort(s).regal then ox:ClearInventory(F.regalId(f, s)) end
        if s.shop then F.uebernommen[s.shop] = nil end
        F.besitzerSetzen(s, nil)
    end
    Fuhrpark.aufloesen(f)
    Betriebe.firmaAufgeloest(f)
    Anteile.aufgeloest(f)
    Finanzen.kontoZugriffEntziehen(f)
    local alle = { f.inhaber }
    for cid in pairs(F.mitglieder[f.id] or {}) do alle[#alle + 1] = cid end
    MySQL.update.await("UPDATE ds_firmen_mitglieder SET status = 'ehemalig' WHERE firma = ?", { f.id })
    MySQL.update.await("UPDATE ds_firmen SET status = 'aufgeloest', name_norm = NULL, standort = NULL, offen = 0 WHERE id = ?", { f.id })
    F.liste[f.id] = nil
    for _, cid in ipairs(alle) do indexSetzen(cid, f.id, false) end
    F.mitglieder[f.id], F.rollen[f.id] = nil, nil
    for _, cid in ipairs(alle) do
        FW.mail(cid, f.name, 'Firma aufgelöst', ('„%s“ wurde aufgelöst: %s'):format(f.name, grund))
        local p = FW.srcVonCid(cid)
        if p then
            FW.notify(p, ('„%s“ wurde aufgelöst: %s'):format(f.name, grund), 'warning')
            F.meineSenden(p)
        end
    end
    for _, s in ipairs(flaechen) do F.senden(s) end
    Wartung.firmaAufgeloest(f.id)
    Audit.log(f.id, src, 'firma.aufloesen', { grund = grund, rest = rest, restAnInhaber = restAnInhaber })
    FW.log(('Firma „%s“ aufgelöst: %s (Restguthaben %s %s)'):format(f.name, grund, F.money(rest), restAnInhaber and 'an Inhaber' or 'an Staatskasse'))
    return true
end

---Für qbx_core (Paycheck): Inhaber oder Mitglied einer aktiven Firma? Dann gibt es als „unemployed“ kein Arbeitslosengeld.
exports('HatFirma', function(src)
    local cid = FW.cid(tonumber(src))
    return cid ~= nil and #F.firmenVon(cid) > 0
end)
