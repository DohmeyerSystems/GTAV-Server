-- NUI-API: ein Endpunkt für Büro-PC und Tablet. Jede Aktion hat Recht und Modus (Default: ablehnen).
--   Anfrage:  lib.callback 'ds_firmen:server:api' (aktion, firmaId, daten)
--   Antwort:  { ok = true, daten = … } | { ok = false, fehler = CODE, meldung = Text }
local F = Firmen
local API = {}
F.API = API -- weitere Module (Buchhaltung, Kunden, Aufträge) tragen ihre Aktionen hier ein
local zaehler = {}

local MELDUNG = {
    KEIN_RECHT = 'Dafür fehlt dir das Recht.', UNGUELTIG = 'Ungültige Angaben.', NICHT_GEFUNDEN = 'Nicht gefunden.',
    ZU_SCHNELL = 'Zu viele Anfragen – kurz warten.', NUR_BUERO = 'Das geht nur am Büro-PC.', KEINE_FIRMA = 'Du gehörst nicht zu dieser Firma.',
    NICHT_BEREIT = 'Das Firmensystem startet noch.',
}

---------------------------------------------------------------------------
-- Modus: Büro-PC (alles) oder Tablet (Teilfunktionen)
---------------------------------------------------------------------------

local function imEigenenBuero(src, f)
    if F.standortAmPunkt(src, f, 'buero', 3.5) then return true end
    -- Büro-PC in einer übernommenen Werkstatt (Punkt in ds_mechaniker, /firmenflaeche)
    for _, b in ipairs(Betriebe.von(f)) do
        if b.job == 'mechanic' and FW.started('ds_mechaniker') then
            local ok, p = pcall(function() return exports.ds_mechaniker:BueroPunkt(b.kennung) end)
            if ok and p and #(FW.pos(src) - vec3(p.x, p.y, p.z)) <= 3.5 then return true end
        end
    end
    if f.sitzArt == 'immobilie' and FW.started('ds_immobilien') then
        local ok, drin = pcall(function() return exports.ds_immobilien:Drinnen(src) end)
        if ok and drin and tostring(drin) == tostring(f.sitzRef) then return true end
    end
    return false
end

---@param bezahlen boolean Business-Center-Tagespass bei Bedarf abbuchen
---@return 'buero'|'tablet', string|nil hinweis
function F.modus(src, f, bezahlen)
    if imEigenenBuero(src, f) then return 'buero' end
    if Standorte.amGewerbeamt(src) then
        local bis = tonumber(f.daten.bcBis) or 0
        if bis > os.time() then return 'buero' end
        if not bezahlen then return 'tablet' end
        local g = Config.BusinessCenter
        if Finanzen.abbuchen(f, g.gebuehr, 'Business-Center', ('Tagespass (%d Std.)'):format(g.stunden), 'Gewerbeamt') then
            Finanzen.anStaat(g.gebuehr, 'Business-Center', f.name, f.name)
            f.daten.bcBis = os.time() + g.stunden * 3600
            F.speichern(f)
            return 'buero', ('Business-Center: Tagespass %s vom Firmenkonto.'):format(F.money(g.gebuehr))
        end
        return 'tablet', ('Business-Center: Tagespass (%s) – das Firmenkonto reicht nicht.'):format(F.money(g.gebuehr))
    end
    return 'tablet'
end

---------------------------------------------------------------------------
-- Daten für die Oberfläche
---------------------------------------------------------------------------

local function sitzText(f)
    local s = F.standortVon(f)
    if s then return s.name end
    if f.sitzArt == 'immobilie' then
        local ok, o = pcall(function() return exports.ds_immobilien:Objekt(f.sitzRef) end)
        return ok and o and (o.adresse or o.name) or 'Immobilie'
    end
    local b = Betriebe.von(f)[1]
    if b then return b.label end -- Sitz in der übernommenen Werkstatt
    return 'ohne Gewerbefläche (Business-Center)'
end

local function uebersicht(src, f, modus)
    local rechte = F.rechteSet(src, f)
    local r = F.rolle(src, f)
    local liste = Personal.liste(f)
    local online, imDienst = 0, 0
    for _, m in ipairs(liste) do
        if m.online then online = online + 1 end
        if m.dienst then imDienst = imDienst + 1 end
    end
    local inhaberOnline = FW.srcVonCid(f.inhaber) ~= nil
    return {
        id = f.id, name = f.name, branche = F.branche(f).label, brancheKey = f.branche, sitz = sitzText(f), sitzArt = f.sitzArt,
        inhaber = f.inhaberName, ichInhaber = f.inhaber == FW.cid(src), rolle = r and r.name, rechte = rechte, modus = modus,
        dienst = F.dienst[src] == f.id, offen = f.offen, kannOeffnen = F.typOf(f).regal == true,
        konto = rechte['finanzen.ansehen'] and Finanzen.kontostand(f) or nil,
        pacht = Standorte.pacht(f), flaechen = #F.standorteVon(f), faellig = f.faellig, rueckstand = f.rueckstand, insolvenzAb = Config.Insolvenz,
        personal = { gesamt = #liste + 1, online = online + (inhaberOnline and 1 or 0), dienst = imDienst, max = F.branche(f).limits.mitarbeiter },
        lager = rechte['lager.ansehen'] and Lager.uebersicht(f) or nil,
        module = F.branche(f).module,
        regalTyp = F.typOf(f).regal == true, katalog = Config.Grosshandel[F.typOf(f).katalog or ''] ~= nil,
        profil = f.profil, rueckkauf = Gruendung.rueckkauf(f),
        vorgaenge = (r and r.alles) and Audit.liste(f.id, 8) or nil,
        ruf = Ruf.wert(f), sterne = Ruf.sterne(f), npc = #Npc.artenFuer(f) > 0, ag = Anteile.istAG(f),
        bewertung = (function() local sc, n = Bewertungen.schnitt(f) return { schnitt = sc, anzahl = n } end)(),
        rezepte = Config.Rezepte[F.typOf(f).rezepte or ''] ~= nil,
    }
end

local function meineKurz(src)
    local l = {}
    for _, f in ipairs(F.firmenVon(FW.cid(src))) do
        l[#l + 1] = { id = f.id, name = f.name, branche = F.branche(f).label, farbe = f.profil and f.profil.farbe, icon = f.profil and f.profil.icon, dienst = F.dienst[src] == f.id }
    end
    return l
end

---------------------------------------------------------------------------
-- Aktionen: recht (nil = jedes Mitglied), modus ('buero' = nur Büro-PC), firma (false = ohne Firma)
---------------------------------------------------------------------------

API.start = { firma = false, fn = function(src, _, d)
    local l = meineKurz(src)
    local gewuenscht = tonumber(d and d.firma)
    local f = (gewuenscht and F.firmaFuer(src, gewuenscht)) or F.hauptfirma(src)
    local modus, hinweis
    -- Business-Center-Tagespass nur, wenn ausdrücklich gewählt (nicht schon beim Gang zum Gewerbeamt)
    if f then modus, hinweis = F.modus(src, f, d and d.bc == true) end
    return true, { firmen = l, firma = f and uebersicht(src, f, modus) or nil, hinweis = hinweis,
        gewerbeamt = Standorte.amGewerbeamt(src), katalog = Config.RechteKatalog }
end }

API.uebersicht = { fn = function(src, f) return true, uebersicht(src, f, F.modus(src, f, false)) end }
API.dienst = { fn = function(src, f) return Personal.dienst(src, f) end }
API.oeffnen = { recht = 'firma.oeffnen', fn = function(src, f, d) return Lager.oeffnen(src, f, d.offen == true) end }
API.kassieren = { recht = 'kasse.kassieren', fn = function(src, f, d) return Lager.kassieren(src, f, d.ziel, d.betrag, d.zweck) end }

API['personal.liste'] = { recht = 'personal.ansehen', modus = 'buero', fn = function(_, f)
    return true, { mitglieder = Personal.liste(f), rollen = Personal.rollenListe(f), inhaber = f.inhaberName, max = F.branche(f).limits.mitarbeiter }
end }
API['personal.einstellen'] = { recht = 'personal.einstellen', modus = 'buero', fn = function(src, f, d) return Personal.einstellen(src, f, d.ziel) end }
API['personal.entlassen'] = { recht = 'personal.entlassen', modus = 'buero', fn = function(src, f, d) return Personal.entlassen(src, f, tostring(d.cid or '')) end }
API['personal.rolle'] = { recht = 'personal.rollen', modus = 'buero', fn = function(src, f, d) return Personal.rolleSetzen(src, f, tostring(d.cid or ''), d.rolle) end }
API.kuendigen = { fn = function(src, f)
    if f.inhaber == FW.cid(src) then return false, 'Als Inhaber kannst du nicht kündigen – verkaufe oder gib die Firma auf.' end
    return Personal.entlassen(src, f, FW.cid(src))
end }

---Ränge im übernommenen Betrieb (Rollen-Einstellung), nur für Branchen mit passendem Modul
local function betriebsRaenge(f)
    for _, b in ipairs(Config.Betriebe) do
        local jc = Config.BetriebJobs[b.job]
        if jc and F.hatModul(f, b.modul) then
            local l = {}
            for g = 0, jc.maxGrad do l[#l + 1] = { wert = g, label = jc.grade[g] or ('Rang ' .. g) } end
            return { label = jc.label, liste = l }
        end
    end
    return nil
end

API['rollen.liste'] = { modus = 'buero', fn = function(src, f)
    if not (F.darf(src, f, 'personal.ansehen') or F.darf(src, f, 'personal.rollenbearbeiten')) then return false, 'KEIN_RECHT' end
    local ich = F.rolle(src, f)
    local l = {}
    for _, r in ipairs(Personal.rollenListe(f)) do
        local n = 0
        for _, m in pairs(F.mitglieder[f.id] or {}) do if m.rolle == r.id then n = n + 1 end end
        l[#l + 1] = { id = r.id, rang = r.rang, name = r.name, lohn = r.lohn, rechte = r.rechte, alles = r.alles, limit = r.limit, personen = n, jobGrad = r.jobGrad,
            bearbeitbar = F.darf(src, f, 'personal.rollenbearbeiten') and Personal.unterMir(src, f, r.rang) }
    end
    return true, { rollen = l, eigeneRechte = F.rechteSet(src, f), ichInhaber = ich and ich.inhaber == true, eigenerRang = ich and ich.inhaber and 999 or (ich and ich.rang or 0),
        lohnIntervall = Config.Lohn.intervallMin, eigenesLimit = ich and ich.inhaber and Config.LimitMax or (ich and ich.limit or 0), limitMax = Config.LimitMax,
        betriebsRaenge = betriebsRaenge(f), inhaberLohn = Personal.lohnVon(f, { inhaber = true }), inhaberLohnMax = Config.Lohn.inhaberMax }
end }
API['rollen.inhaberLohn'] = { modus = 'buero', fn = function(src, f, d) return Personal.inhaberLohnSetzen(src, f, d.betrag) end }
API['rollen.speichern'] = { recht = 'personal.rollenbearbeiten', modus = 'buero', fn = function(src, f, d) return Personal.rolleSpeichern(src, f, d) end }
API['rollen.loeschen'] = { recht = 'personal.rollenbearbeiten', modus = 'buero', fn = function(src, f, d) return Personal.rolleLoeschen(src, f, d.id) end }

API['profil.speichern'] = { recht = 'firma.profil', modus = 'buero', fn = function(src, f, d)
    f.profil = Gruendung.profilSaeubern(d)
    F.speichern(f)
    Audit.log(f.id, src, 'firma.profil', f.profil)
    return true, 'Profil gespeichert.'
end }

API['verkauf.stadt'] = { modus = 'buero', schwer = true, fn = function(src, f) return Gruendung.verkaufenStadt(src, f) end }
API['verkauf.person'] = { modus = 'buero', schwer = true, fn = function(src, f, d) return Gruendung.verkaufenAn(src, f, d.ziel, d.preis) end }
API['audit.liste'] = { modus = 'buero', fn = function(src, f)
    local r = F.rolle(src, f)
    if not (r and r.alles) then return false, 'KEIN_RECHT' end
    return true, Audit.liste(f.id, 50)
end }

API['gruendung.daten'] = { firma = false, fn = function(src)
    if not Standorte.amGewerbeamt(src) then return false, 'Gründen geht nur im Gewerbeamt.' end
    return true, Gruendung.daten(src)
end }
API['gruendung.name'] = { firma = false, fn = function(_, _, d) return Gruendung.namePruefen(d.name) end }
API['gruendung.gruenden'] = { firma = false, schwer = true, fn = function(src, _, d) return Gruendung.gruenden(src, d) end }

---------------------------------------------------------------------------
-- Endpunkt
---------------------------------------------------------------------------

local function antwort(ok, wert)
    if ok then return { ok = true, daten = wert } end
    local code = type(wert) == 'string' and MELDUNG[wert] and wert or 'FEHLER'
    return { ok = false, fehler = code, meldung = MELDUNG[wert] or wert or 'Nicht möglich.' }
end

---Ein API-Aufruf mit allen Prüfungen (Ratenlimit, Mitgliedschaft, Recht, Büro) – NUI und Handy-App
function F.apiAufruf(src, aktion, firmaId, daten)
    if not F.geladen then return antwort(false, 'NICHT_BEREIT') end
    local a = type(aktion) == 'string' and API[aktion]
    if not a then return antwort(false, 'UNGUELTIG') end
    -- Ratenlimit: 8 Anfragen je Sekunde, schwere Aktionen (Gründung) 1 je 3 Sekunden
    local t = GetGameTimer()
    local z = zaehler[src] or { t = t, n = 0, schwer = 0 }
    if t - z.t > 1000 then z.t, z.n = t, 0 end
    z.n = z.n + 1
    zaehler[src] = z
    if z.n > 8 or (a.schwer and t - z.schwer < 3000) then return antwort(false, 'ZU_SCHNELL') end
    if a.schwer then z.schwer = t end
    daten = type(daten) == 'table' and daten or {}
    local f
    if a.firma ~= false then
        f = F.firmaFuer(src, firmaId)
        if not f then return antwort(false, 'KEINE_FIRMA') end
        if a.recht and not F.darf(src, f, a.recht) then return antwort(false, 'KEIN_RECHT') end
        if a.modus == 'buero' and F.modus(src, f, false) ~= 'buero' then return antwort(false, 'NUR_BUERO') end
    end
    local ok, a1, a2 = pcall(a.fn, src, f, daten)
    if not ok then
        print(('^1[ds_firmen] API-Fehler in „%s“: %s^0'):format(aktion, tostring(a1)))
        return antwort(false, 'Interner Fehler – bitte beim Team melden.')
    end
    if a1 and type(a2) == 'string' then return { ok = true, meldung = a2 } end
    return antwort(a1, a2)
end

lib.callback.register('ds_firmen:server:api', function(src, aktion, firmaId, daten) return F.apiAufruf(src, aktion, firmaId, daten) end)

AddEventHandler('playerDropped', function() zaehler[source] = nil end)
