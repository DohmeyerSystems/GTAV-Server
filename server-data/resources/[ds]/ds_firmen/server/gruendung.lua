-- Gründung (Assistent im Gewerbeamt/Business-Center) mit Rückerstattung bei Fehlern, Verkauf der Firma.
Gruendung = {}
local F = Firmen

local function nameVergeben(norm)
    return (MySQL.scalar.await('SELECT COUNT(*) FROM ds_firmen WHERE name_norm = ?', { norm }) or 0) > 0
end

---Name prüfen (Live-Prüfung im Assistenten)
function Gruendung.namePruefen(name)
    local n, fehler, norm = Validierung.firmenname(name, Config.Namen)
    if not n then return false, fehler end
    if nameVergeben(norm) then return false, 'Diesen Namen gibt es schon (auch in ähnlicher Schreibweise).' end
    return true, n
end

local function eigeneImmobilien(cid)
    if not FW.started('ds_immobilien') then return {} end
    local ok, l = pcall(function() return exports.ds_immobilien:GetObjekte(cid) end)
    local belegt = {}
    for _, f in pairs(F.liste) do if f.sitzArt == 'immobilie' then belegt[tostring(f.sitzRef)] = true end end
    local out = {}
    for _, o in ipairs(ok and l or {}) do
        if o.typ ~= 'garage' and not belegt[tostring(o.id)] then out[#out + 1] = { id = o.id, name = o.name, adresse = o.adresse } end
    end
    return out
end

---Übernehmbare Betriebe einer Branche (z. B. Werkstätten) – nur als Hinweis im Assistenten, gekauft wird später am Büro-PC
function Gruendung.betriebeFuer(b)
    local l = {}
    for _, m in ipairs(b.module or {}) do
        for _, be in ipairs(Config.Betriebe) do
            if be.modul == m then
                local da = Betriebe.verfuegbar(be)
                local e = Betriebe.betreiber[be.key]
                local fb = e and F.liste[e.firma]
                l[#l + 1] = { label = be.label, preis = be.preis, pacht = be.pacht, frei = e == nil and da, betreiber = fb and fb.name or nil, eingerichtet = da }
            end
        end
    end
    return l
end

---Daten für den Assistenten
function Gruendung.daten(src)
    local cid = FW.cid(src)
    local branchen = {}
    for _, b in pairs(Config.Branchen) do
        local sitz = {}
        for _, s in ipairs(b.sitz) do sitz[s] = true end
        branchen[#branchen + 1] = { key = b.key, label = b.label, gruppe = b.gruppe, beschreibung = b.beschreibung, sitz = sitz,
            kosten = b.gruendung.kosten, startkapital = b.gruendung.startkapital or 0, mitarbeiter = b.limits.mitarbeiter,
            standorte = sitz.standort and Standorte.freie(b.standortTyp) or {}, betriebe = Gruendung.betriebeFuer(b) }
    end
    table.sort(branchen, function(a, b) return a.gruppe == b.gruppe and a.label < b.label or a.gruppe < b.gruppe end)
    return {
        branchen = branchen, immobilien = eigeneImmobilien(cid),
        regeln = { min = Config.Namen.min, max = Config.Namen.max },
        limits = { eigene = F.eigeneFirmen(cid), maxEigene = Config.MaxFirmenProInhaber, mitgliedschaften = F.anzahlMitgliedschaften(cid), maxMitgliedschaften = Config.MaxMitgliedschaften },
        geld = { bank = FW.geld(src, 'bank'), bar = FW.geld(src, 'cash') },
        farben = Config.Profil.farben, icons = Config.Profil.icons,
        foerderung = Kredite.gruendungInfo(src),
    }
end

---Gründen: prüfen → reservieren (UNIQUE Name/Standort) → bezahlen → aktivieren; Fehler beim Aktivieren = volle Erstattung
---@param opts? { test: boolean } Testfirma (nur /firmentest im Testmodus): ohne Gewerbeamt, ohne Zahlung, Startkapital ist Testgeld
function Gruendung.gruenden(src, d, opts)
    if type(d) ~= 'table' then return false, 'UNGUELTIG' end
    local test = opts ~= nil and opts.test == true
    if not test and not Standorte.amGewerbeamt(src) then return false, 'Gründen geht nur im Gewerbeamt.' end
    local cid = FW.cid(src)
    local b = Config.Branchen[d.branche]
    if not b then return false, 'Branche wählen.' end
    local erlaubt = false
    for _, s in ipairs(b.sitz) do if s == d.sitz then erlaubt = true end end
    if not erlaubt then return false, 'Diese Sitzart ist für die Branche nicht möglich.' end
    if F.eigeneFirmen(cid) >= Config.MaxFirmenProInhaber then return false, ('Du hast schon %d eigene Firmen.'):format(Config.MaxFirmenProInhaber) end
    if F.anzahlMitgliedschaften(cid) >= Config.MaxMitgliedschaften then return false, ('Du bist schon in %d Firmen.'):format(Config.MaxMitgliedschaften) end
    local name, fehler, norm = Validierung.firmenname(d.name, Config.Namen)
    if not name then return false, fehler end
    local startkapital = Validierung.zahl(d.startkapital or 0, b.gruendung.startkapital or 0, 10000000)
    if not startkapital then return false, ('Startkapital: mindestens %s.'):format(F.money(b.gruendung.startkapital or 0)) end
    local profil = Gruendung.profilSaeubern(d.profil or {})

    local s, sitzRef
    if d.sitz == 'standort' then
        s = F.standorte[tonumber(d.standort) or 0]
        if not s or s.typ ~= b.standortTyp then return false, 'Gewerbefläche wählen.' end
        if not Standorte.kaufbar(s) then return false, 'Diese Gewerbefläche ist schon vergeben.' end
    elseif d.sitz == 'immobilie' then
        local o = FW.started('ds_immobilien') and exports.ds_immobilien:Objekt(d.immobilie)
        if not o or o.besitzer ~= cid then return false, 'Wähle eine Immobilie, die dir gehört oder die du mietest.' end
        for _, f in pairs(F.liste) do if f.sitzArt == 'immobilie' and tostring(f.sitzRef) == tostring(o.id) then return false, 'Dort sitzt schon eine Firma.' end end
        sitzRef = tostring(o.id)
    end

    local preis = s and s.preis or 0
    -- Gründungskredit (optional): Geld aufs Firmenkonto, eine Gewerbefläche wird davon bezahlt statt privat
    local kd
    if type(d.kredit) == 'table' and (tonumber(d.kredit.betrag) or 0) > 0 then
        local kOk, kMsg
        kOk, kMsg, kd = Kredite.gruendungPruefen(cid, startkapital, d.kredit.betrag, d.kredit.wochen)
        if not kOk then return false, kMsg end
        if startkapital + kd.betrag < preis then
            return false, ('Kredit und Startkapital (%s) reichen nicht für die Gewerbefläche (%s).'):format(F.money(startkapital + kd.betrag), F.money(preis))
        end
    end
    local zuschuss = d.zuschuss == true
    if zuschuss then
        local zOk, zGrund = Kredite.zuschussMoeglich(src)
        if not zOk then return false, zGrund end
    end
    local privatPreis = kd and 0 or preis
    local gesamt = test and 0 or b.gruendung.kosten + privatPreis + startkapital
    if not test and FW.geld(src, 'bank') < gesamt and FW.geld(src, 'cash') < gesamt then return false, ('Nicht genug Geld (%s auf Bank oder bar).'):format(F.money(gesamt)) end

    -- 1. reservieren (Name/Standort eindeutig, auch bei gleichzeitigen Gründungen)
    if s then Standorte.reserviert[s.id] = true end
    local typ = s and s.typ or b.key
    local faellig = os.time() + Config.PachtIntervallTage * 86400
    local daten = { preise = {}, bank = {}, test = test or nil }
    local okIns, id = pcall(MySQL.insert.await, [[INSERT INTO ds_firmen (standort, name, typ, inhaber, inhaber_name, offen, daten, faellig, rueckstand,
        name_norm, branche, status, sitz_art, sitz_ref, profil) VALUES (?, ?, ?, ?, ?, 0, ?, ?, 0, ?, ?, 'gruendung', ?, ?, ?)]],
        { s and s.id or nil, name, typ, cid, FW.name(src), json.encode(daten), faellig, norm, b.key, d.sitz, sitzRef, json.encode(profil) })
    if not okIns or not id then
        if s then Standorte.reserviert[s.id] = nil end
        return false, 'Diesen Namen gibt es schon (auch in ähnlicher Schreibweise).'
    end

    -- 2. bezahlen
    if not test and not Finanzen.spielerZahlt(src, gesamt, ('Gründung %s'):format(name)) then
        MySQL.query.await('DELETE FROM ds_firmen WHERE id = ? AND status = ?', { id, 'gruendung' })
        if s then Standorte.reserviert[s.id] = nil end
        return false, ('Nicht genug Geld (%s).'):format(F.money(gesamt))
    end

    -- 3. aktivieren
    local f, kreditId
    local ok, err = pcall(function()
        MySQL.update.await("UPDATE ds_firmen SET status = 'aktiv' WHERE id = ?", { id })
        f = { id = id, standort = s and s.id or nil, name = name, typ = typ, branche = b.key, inhaber = cid, inhaberName = FW.name(src), offen = false,
            daten = daten, faellig = faellig, rueckstand = 0, status = 'aktiv', sitzArt = d.sitz, sitzRef = sitzRef, rechtsform = 'einzel', profil = profil }
        F.liste[id] = f
        F.mitglieder[id] = {}
        F.indexSetzen(cid, id, true)
        f.artikel = {}
        if s then F.besitzerSetzen(s, f) end
        Personal.rollenAnlegen(f, b.rollen)
        if not Finanzen.kontoAnlegen(f) then error('Firmenkonto konnte nicht angelegt werden') end
        F.einrichten(f)
        if startkapital > 0 and not Finanzen.gutschreiben(f, startkapital, 'Startkapital', test and 'Testgeld (Testmodus)' or 'Einlage bei Gründung', FW.name(src), 'startkapital', { akteur = src }) then error('Startkapital konnte nicht gebucht werden') end
        if not test then Finanzen.anStaat(b.gruendung.kosten + privatPreis, 'Gewerbe', ('Gründung %s%s'):format(name, s and not kd and (' + ' .. s.name) or ''), FW.name(src)) end
        Finanzen.kontoZugriff(f)
        if kd then
            local kFehler
            kreditId, kFehler = Kredite.gruendungBuchen(src, f, kd, s and { name = s.name, preis = test and 0 or preis } or nil)
            if not kreditId then error(kFehler) end
        end
    end)
    if s then Standorte.reserviert[s.id] = nil end
    if not ok then
        if gesamt > 0 then FW.gutschreiben(src, 'bank', gesamt, ('Erstattung Gründung %s'):format(name)) end
        F.liste[id], F.mitglieder[id], F.rollen[id] = nil, nil, nil
        if s and s.besitzer == id then F.besitzerSetzen(s, nil) end
        F.indexSetzen(cid, id, false)
        MySQL.update.await("UPDATE ds_firmen SET status = 'fehlgeschlagen', name_norm = NULL, standort = NULL WHERE id = ?", { id })
        MySQL.query.await('DELETE FROM ds_firmen_rollen WHERE firma = ?', { id })
        Audit.log(id, src, 'firma.gruendung.fehler', { fehler = tostring(err), erstattet = gesamt })
        FW.log(('Gründung „%s“ fehlgeschlagen, %s erstattet: %s'):format(name, F.money(gesamt), tostring(err)), { source = src })
        return false, ('Die Gründung hat nicht geklappt – %s wurden erstattet. Bitte beim Team melden.'):format(F.money(gesamt))
    end
    local extra = ''
    if kd then
        extra = (' Gründungskredit #%d: %s, %d Wochenraten zu %s, erste Rate in %d Tagen.%s'):format(kreditId, F.money(kd.betrag), kd.wochen, F.money(kd.rate),
            (1 + Config.Kredite.gruendung.tilgungsfreiWochen) * 7, s and (' Die Fläche wurde davon bezahlt.') or '')
    end
    if zuschuss then
        local zOk, zMsg = Kredite.zuschussAuszahlen(src, f)
        extra = extra .. ' ' .. (zOk and zMsg or ('Zuschuss: ' .. tostring(zMsg)))
    end
    if s then F.senden(s) end
    F.meineSenden(src)
    Audit.log(id, src, 'firma.gruendung', { branche = b.key, sitz = d.sitz, standort = s and s.name, gesamt = gesamt, startkapital = startkapital })
    FW.log(('%s gründet „%s“ (%s, %s)'):format(FW.name(src), name, b.label, F.money(gesamt)), { source = src })
    return true, { id = id, meldung = ('„%s“ ist gegründet.%s%s'):format(name, s and (' Wochenpacht %s vom Firmenkonto.'):format(F.money(s.pacht)) or '', extra) }
end

---------------------------------------------------------------------------
-- Profil
---------------------------------------------------------------------------

function Gruendung.profilSaeubern(p)
    local farbe = type(p.farbe) == 'string' and p.farbe:match('^#%x%x%x%x%x%x$') or nil
    local icon
    for _, i in ipairs(Config.Profil.icons) do if i == p.icon then icon = i end end
    return { beschreibung = Validierung.text(p.beschreibung, 0, 500) or '', farbe = farbe or Config.Profil.farben[1], icon = icon or Config.Profil.icons[1],
        zeiten = Validierung.text(p.zeiten, 0, 80) or '' }
end

---------------------------------------------------------------------------
-- Verkauf der Firma
---------------------------------------------------------------------------

---Rückkaufpreis der Stadt für alle Flächen der Firma
function Gruendung.rueckkauf(f)
    local n = 0
    for _, s in ipairs(F.standorteVon(f)) do n = n + (s.preis or 0) end
    return math.floor(n * Config.RueckkaufStadt)
end

local function verkaufenStadt(src, f)
    if f.inhaber ~= FW.cid(src) or f.aufloesend then return false, 'Nur der Inhaber.' end
    local schuld = Kredite.offenSumme('firma', f.id)
    if schuld > 0 then return false, ('Die Firma hat noch einen laufenden Kredit (%s offen) – erst tilgen (Finanzen → Kredit).'):format(F.money(schuld)) end
    local erloes = Gruendung.rueckkauf(f)
    if not F.aufloesen(f, 'an die Stadt verkauft / aufgegeben', true, src) then return false, 'Die Firma wird bereits aufgelöst.' end
    if erloes > 0 then FW.gutschreiben(src, 'bank', erloes, ('Rückkauf Gewerbeflächen %s'):format(f.name)) end
    FW.log(('%s gibt „%s“ auf (Rückkauf %s)'):format(FW.name(src), f.name, F.money(erloes)), { source = src })
    return true, erloes > 0 and ('Verkauft. %s Rückkaufpreis + Restguthaben auf dein Bankkonto.'):format(F.money(erloes)) or 'Aufgelöst. Das Restguthaben ging auf dein Bankkonto.'
end

function Gruendung.verkaufenStadt(src, f) return F.exklusiv('firma:' .. f.id, verkaufenStadt, src, f) end

local function verkaufenAn(src, f, ziel, preis)
    ziel, preis = tonumber(ziel), Validierung.zahl(preis, 1, 100000000)
    if f.inhaber ~= FW.cid(src) then return false, 'Nur der Inhaber.' end
    if Anteile.istAG(f) then return false, 'Eine Anteilsgesellschaft wechselt den Besitzer über ihre Anteile (Reiter „Anteile“).' end
    if not ziel or ziel == src or not FW.spieler(ziel) or not preis then return false, 'Käufer und Preis angeben.' end
    if #(FW.pos(src) - FW.pos(ziel)) > 5.0 then return false, 'Die Person muss neben dir stehen.' end
    local neu = FW.cid(ziel)
    if F.eigeneFirmen(neu) >= Config.MaxFirmenProInhaber then return false, 'Die Person hat schon zu viele eigene Firmen.' end
    if not F.istMitglied(neu, f) and F.anzahlMitgliedschaften(neu) >= Config.MaxMitgliedschaften then return false, 'Die Person ist schon in zu vielen Firmen.' end
    if not F.zustimmung(ziel, ('%s verkauft dir „%s“ (mit Konto, Lager und Personal) für %s. Kaufen?'):format(FW.name(src), f.name, F.money(preis))) then
        return false, 'Abgelehnt.'
    end
    if f.inhaber ~= FW.cid(src) then return false, 'Nur der Inhaber.' end
    if FW.geld(ziel, 'bank') < preis or not FW.abziehen(ziel, 'bank', preis, ('Kauf %s'):format(f.name)) then return false, 'Der Käufer kann nicht bezahlen.' end
    FW.gutschreiben(src, 'bank', preis, ('Verkauf %s'):format(f.name))
    local alt = f.inhaber
    if F.mitglieder[f.id] and F.mitglieder[f.id][neu] then
        MySQL.update.await("UPDATE ds_firmen_mitglieder SET status = 'ehemalig' WHERE firma = ? AND citizenid = ?", { f.id, neu })
        F.mitglieder[f.id][neu] = nil
    end
    Fuhrpark.inhaberWechsel(f, neu)
    f.inhaber, f.inhaberName = neu, FW.name(ziel)
    F.indexSetzen(alt, f.id, false)
    F.indexSetzen(neu, f.id, true)
    if F.dienst[src] == f.id then F.dienst[src] = nil end
    F.speichern(f)
    Finanzen.kontoZugriff(f)
    F.meineSenden(src)
    F.meineSenden(ziel)
    Audit.log(f.id, src, 'firma.verkauf', { an = f.inhaberName, preis = preis })
    FW.log(('%s verkauft „%s“ an %s für %s'):format(FW.name(src), f.name, f.inhaberName, F.money(preis)), { source = src, target = ziel })
    return true, ('„%s“ für %s verkauft.'):format(f.name, F.money(preis))
end

function Gruendung.verkaufenAn(src, f, ziel, preis) return F.exklusiv('firma:' .. f.id, verkaufenAn, src, f, ziel, preis) end
