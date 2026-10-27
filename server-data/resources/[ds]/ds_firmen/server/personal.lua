-- Personal: Rollen (Tabelle ds_firmen_rollen), Rechte, Mitglieder, Einstellen/Entlassen, Dienst, Lohn.
Personal = {}
local F = Firmen
local BEKANNT = RechteLib.bekannt(Config.RechteKatalog)
local INHABER = { name = 'Inhaber/in', rang = math.huge, alles = true, rechte = {}, lohn = 0, inhaber = true, limit = math.huge }

---------------------------------------------------------------------------
-- Laden
---------------------------------------------------------------------------

local function rolleAusZeile(r)
    return { id = r.id, rang = r.rang, name = r.name, lohn = r.lohn, rechte = RechteLib.bereinigen(F.dec(r.rechte) or {}, BEKANNT), alles = r.alles == 1 or r.alles == true,
        limit = tonumber(r.limit_tag) or Config.LimitStandard, jobGrad = tonumber(r.job_grad) }
end

function Personal.laden()
    for _, r in ipairs(MySQL.query.await('SELECT * FROM ds_firmen_rollen') or {}) do
        if F.liste[r.firma] then
            F.rollen[r.firma] = F.rollen[r.firma] or {}
            F.rollen[r.firma][r.id] = rolleAusZeile(r)
        end
    end
    for _, r in ipairs(MySQL.query.await("SELECT firma, citizenid, name, rolle_id, UNIX_TIMESTAMP(seit) AS seit FROM ds_firmen_mitglieder WHERE status = 'aktiv'") or {}) do
        local f = F.liste[r.firma]
        if f then
            F.mitglieder[r.firma] = F.mitglieder[r.firma] or {}
            local rid = r.rolle_id
            if not (F.rollen[r.firma] and F.rollen[r.firma][rid]) then rid = Personal.niedrigsteRolle(f) end
            F.mitglieder[r.firma][r.citizenid] = { name = r.name, rolle = rid, seit = r.seit }
            F.indexSetzen(r.citizenid, r.firma, true)
        end
    end
end

---------------------------------------------------------------------------
-- Rollen und Rechte
---------------------------------------------------------------------------

function Personal.rollenListe(f)
    local l = {}
    for _, r in pairs(F.rollen[f.id] or {}) do l[#l + 1] = r end
    table.sort(l, function(a, b) return a.rang == b.rang and a.id < b.id or a.rang < b.rang end)
    return l
end

function Personal.niedrigsteRolle(f)
    local l = Personal.rollenListe(f)
    return l[1] and l[1].id or nil
end

---Rolle eines Spielers in einer Firma (Inhaber = alle Rechte)
function F.rolle(src, f)
    local cid = FW.cid(src)
    if not cid or not f then return nil end
    if f.inhaber == cid then return INHABER end
    local m = F.mitglieder[f.id] and F.mitglieder[f.id][cid]
    if not m then return nil end
    return F.rollen[f.id] and F.rollen[f.id][m.rolle] or { name = '?', rang = 0, rechte = {}, lohn = 0 }
end

function F.darf(src, f, recht) return RechteLib.hat(F.rolle(src, f), recht) end

---Rechte als Menge (für Client/NUI)
function F.rechteSet(src, f)
    local r = F.rolle(src, f)
    local out = {}
    if not r then return out end
    for k in pairs(BEKANNT) do if RechteLib.hat(r, k) then out[k] = true end end
    return out
end

---Rollen aus einer Vorlage anlegen (neue Firma)
function Personal.rollenAnlegen(f, vorlage)
    F.rollen[f.id] = F.rollen[f.id] or {}
    for _, r in ipairs(Config.RollenVorlagen[vorlage] or Config.RollenVorlagen.standard) do
        local rechte = RechteLib.bereinigen(r.rechte, BEKANNT)
        local limit = r.limit or Config.LimitStandard
        local id = MySQL.insert.await('INSERT INTO ds_firmen_rollen (firma, rang, name, lohn, rechte, alles, limit_tag, job_grad) VALUES (?, ?, ?, ?, ?, ?, ?, NULLIF(?, -1))',
            { f.id, r.rang, r.name, r.lohn, json.encode(rechte), r.alles and 1 or 0, limit, r.grad or -1 })
        F.rollen[f.id][id] = { id = id, rang = r.rang, name = r.name, lohn = r.lohn, rechte = rechte, alles = r.alles == true, limit = limit, jobGrad = r.grad }
    end
end

---Darf src an dieser Rolle/diesem Rang etwas ändern? (nur strikt unterhalb der eigenen Rolle)
local function unterMir(src, f, rang)
    local r = F.rolle(src, f)
    return r ~= nil and (r.inhaber or (rang < r.rang))
end
Personal.unterMir = unterMir

---Rolle anlegen/bearbeiten: Name, Rang, Lohn, Rechte (nur eigene Rechte vergeben, nur unterhalb des eigenen Rangs)
function Personal.rolleSpeichern(src, f, d)
    if not F.darf(src, f, 'personal.rollenbearbeiten') then return false, 'KEIN_RECHT' end
    local ich = F.rolle(src, f)
    local name = Validierung.text(d.name, 2, 40)
    local rang = Validierung.zahl(d.rang, 1, 99)
    local lohn = Validierung.zahl(d.lohn, 0, Config.MaxLohn or 1000)
    local limit = Validierung.zahl(d.limit == nil and math.min(Config.LimitStandard, ich.limit or 0) or d.limit, 0, Config.LimitMax)
    if not name or not rang or not lohn then return false, 'Name (2–40 Zeichen), Rang (1–99) und Lohn (0–1.000) angeben.' end
    if not limit then return false, 'Tageslimit 0 bis 1.000.000.' end
    if not ich.inhaber and limit > (ich.limit or 0) then return false, 'Das Tageslimit darf nicht über deinem eigenen liegen.' end
    if not unterMir(src, f, rang) then return false, 'Nur Rollen unterhalb deiner eigenen.' end
    local rechte = RechteLib.bereinigen(d.rechte, BEKANNT)
    if not RechteLib.teilmenge(rechte, ich) then return false, 'Du kannst nur Rechte vergeben, die du selbst hast.' end
    local alles = d.alles == true
    if alles and not ich.inhaber then return false, '„Alle Rechte“ vergibt nur der Inhaber.' end
    -- Rang im übernommenen Betrieb (z. B. Werkstatt): leer = automatisch aus den Rechten
    local jobGrad = d.jobGrad ~= nil and d.jobGrad ~= '' and Validierung.zahl(d.jobGrad, 0, 9) or nil
    if d.jobGrad ~= nil and d.jobGrad ~= '' and not jobGrad then return false, 'Ungültiger Rang im Betrieb.' end
    local id = tonumber(d.id)
    local alt = id and F.rollen[f.id] and F.rollen[f.id][id]
    if id and not alt then return false, 'NICHT_GEFUNDEN' end
    if alt and not unterMir(src, f, alt.rang) then return false, 'Nur Rollen unterhalb deiner eigenen.' end
    if alt then
        MySQL.update.await('UPDATE ds_firmen_rollen SET name = ?, rang = ?, lohn = ?, rechte = ?, alles = ?, limit_tag = ?, job_grad = NULLIF(?, -1) WHERE id = ? AND firma = ?',
            { name, rang, lohn, json.encode(rechte), alles and 1 or 0, limit, jobGrad or -1, id, f.id })
        alt.name, alt.rang, alt.lohn, alt.rechte, alt.alles, alt.limit, alt.jobGrad = name, rang, lohn, rechte, alles, limit, jobGrad
    else
        local n = 0
        for _ in pairs(F.rollen[f.id] or {}) do n = n + 1 end
        if n >= Config.MaxRollen then return false, ('Höchstens %d Rollen.'):format(Config.MaxRollen) end
        id = MySQL.insert.await('INSERT INTO ds_firmen_rollen (firma, rang, name, lohn, rechte, alles, limit_tag, job_grad) VALUES (?, ?, ?, ?, ?, ?, ?, NULLIF(?, -1))',
            { f.id, rang, name, lohn, json.encode(rechte), alles and 1 or 0, limit, jobGrad or -1 })
        F.rollen[f.id] = F.rollen[f.id] or {}
        F.rollen[f.id][id] = { id = id, rang = rang, name = name, lohn = lohn, rechte = rechte, alles = alles, limit = limit, jobGrad = jobGrad }
    end
    Audit.log(f.id, src, alt and 'rolle.bearbeiten' or 'rolle.anlegen', { id = id, name = name, rang = rang, lohn = lohn, rechte = rechte, alles = alles, limit = limit, jobGrad = jobGrad })
    Betriebe.rolleGeaendert(f)
    Finanzen.kontoZugriff(f)
    F.mitgliederSenden(f)
    return true, 'Rolle gespeichert.'
end

function Personal.rolleLoeschen(src, f, id)
    if not F.darf(src, f, 'personal.rollenbearbeiten') then return false, 'KEIN_RECHT' end
    local r = F.rollen[f.id] and F.rollen[f.id][tonumber(id) or 0]
    if not r then return false, 'NICHT_GEFUNDEN' end
    if not unterMir(src, f, r.rang) then return false, 'Nur Rollen unterhalb deiner eigenen.' end
    local n = 0
    for _ in pairs(F.rollen[f.id]) do n = n + 1 end
    if n <= 1 then return false, 'Mindestens eine Rolle muss bleiben.' end
    for _, m in pairs(F.mitglieder[f.id] or {}) do if m.rolle == r.id then return false, 'Diese Rolle hat noch jemand.' end end
    MySQL.query.await('DELETE FROM ds_firmen_rollen WHERE id = ? AND firma = ?', { r.id, f.id })
    F.rollen[f.id][r.id] = nil
    Audit.log(f.id, src, 'rolle.loeschen', { id = r.id, name = r.name })
    return true, 'Rolle gelöscht.'
end

---------------------------------------------------------------------------
-- Mitglieder
---------------------------------------------------------------------------

function Personal.liste(f)
    local l = {}
    for cid, m in pairs(F.mitglieder[f.id] or {}) do
        local s = FW.srcVonCid(cid)
        local r = F.rollen[f.id] and F.rollen[f.id][m.rolle]
        l[#l + 1] = { cid = cid, name = m.name, rolle = m.rolle, rolleName = r and r.name or '?', rang = r and r.rang or 0, lohn = r and r.lohn or 0,
            online = s ~= nil, dienst = s ~= nil and F.dienst[s] == f.id, seit = m.seit }
    end
    table.sort(l, function(a, b) return a.rang == b.rang and a.name < b.name or a.rang > b.rang end)
    return l
end

local function speicherMitglied(f, cid, name, rolleId)
    MySQL.insert.await([[INSERT INTO ds_firmen_mitglieder (firma, citizenid, name, rang, rolle_id, status, seit) VALUES (?, ?, ?, ?, ?, 'aktiv', NOW())
        ON DUPLICATE KEY UPDATE name = VALUES(name), rang = VALUES(rang), rolle_id = VALUES(rolle_id), status = 'aktiv', seit = NOW()]],
        { f.id, cid, name, F.rollen[f.id][rolleId].rang, rolleId })
end

function Personal.einstellen(src, f, ziel)
    if not F.darf(src, f, 'personal.einstellen') then return false, 'KEIN_RECHT' end
    ziel = tonumber(ziel)
    if not ziel or ziel == src or not FW.spieler(ziel) then return false, 'Person nicht gefunden.' end
    if #(FW.pos(src) - FW.pos(ziel)) > 5.0 then return false, 'Die Person muss neben dir stehen.' end
    local cid, name = FW.cid(ziel), FW.name(ziel)
    if F.istMitglied(cid, f) then return false, 'Die Person gehört schon zur Firma.' end
    if F.anzahlMitgliedschaften(cid) >= Config.MaxMitgliedschaften then return false, ('Die Person ist schon in %d Firmen.'):format(Config.MaxMitgliedschaften) end
    if F.anzahlMitarbeiter(f) >= (F.branche(f).limits.mitarbeiter or 25) then return false, 'Die Firma hat die maximale Zahl an Mitarbeitern.' end
    local rolle = Personal.niedrigsteRolle(f)
    if not rolle then return false, 'Erst eine Rolle anlegen.' end
    local rName = F.rollen[f.id][rolle].name
    if not F.zustimmung(ziel, ('%s möchte dich bei „%s“ als %s einstellen. Annehmen?'):format(FW.name(src), f.name, rName)) then return false, 'Abgelehnt.' end
    if F.istMitglied(cid, f) then return false, 'Die Person gehört schon zur Firma.' end
    speicherMitglied(f, cid, name, rolle)
    F.mitglieder[f.id] = F.mitglieder[f.id] or {}
    F.mitglieder[f.id][cid] = { name = name, rolle = rolle, seit = os.time() }
    F.indexSetzen(cid, f.id, true)
    F.meineSenden(ziel)
    Finanzen.kontoZugriff(f)
    FW.notify(ziel, ('Willkommen bei „%s“!'):format(f.name), 'success')
    FW.mail(cid, f.name, 'Arbeitsvertrag', ('Hallo %s,\n\nwillkommen bei „%s“! Du bist ab sofort als %s eingestellt.\n\nViele Grüße\n%s'):format(name, f.name, rName, FW.name(src)))
    Audit.log(f.id, src, 'personal.einstellen', { cid = cid, name = name, rolle = rName })
    FW.log(('%s stellt %s bei „%s“ ein'):format(FW.name(src), name, f.name), { source = src, target = ziel })
    return true, ('%s eingestellt.'):format(name)
end

function Personal.entlassen(src, f, cid)
    local m = F.mitglieder[f.id] and F.mitglieder[f.id][cid]
    if not m then return false, 'NICHT_GEFUNDEN' end
    local selbst = cid == FW.cid(src)
    if not selbst then
        if not F.darf(src, f, 'personal.entlassen') then return false, 'KEIN_RECHT' end
        local r = F.rollen[f.id][m.rolle]
        if not unterMir(src, f, r and r.rang or 0) then return false, 'Nur Mitarbeiter mit niedrigerer Rolle.' end
    end
    MySQL.update.await("UPDATE ds_firmen_mitglieder SET status = 'ehemalig' WHERE firma = ? AND citizenid = ?", { f.id, cid })
    F.mitglieder[f.id][cid] = nil
    F.indexSetzen(cid, f.id, false)
    local p = FW.srcVonCid(cid)
    if p then
        if Betriebe.dienst[p] and Betriebe.dienst[p].firma == f.id then Betriebe.dienstBeenden(p) end
        if F.dienst[p] == f.id then F.dienst[p] = nil end
        F.meineSenden(p)
        if not selbst then FW.notify(p, ('Du wurdest bei „%s“ entlassen.'):format(f.name), 'warning') end
    end
    if not selbst then FW.mail(cid, f.name, 'Kündigung', ('Hallo %s,\n\nhiermit beenden wir das Arbeitsverhältnis bei „%s“ mit sofortiger Wirkung.\n\n%s'):format(m.name, f.name, f.name)) end
    Finanzen.kontoZugriff(f)
    Audit.log(f.id, src, selbst and 'personal.kuendigen' or 'personal.entlassen', { cid = cid, name = m.name })
    FW.log(('%s %s bei „%s“'):format(FW.name(src), selbst and 'kündigt' or ('entlässt ' .. m.name), f.name), { source = src })
    return true, selbst and 'Du hast gekündigt.' or ('%s entlassen.'):format(m.name)
end

function Personal.rolleSetzen(src, f, cid, rolleId)
    if not F.darf(src, f, 'personal.rollen') then return false, 'KEIN_RECHT' end
    local m = F.mitglieder[f.id] and F.mitglieder[f.id][cid]
    local neu = F.rollen[f.id] and F.rollen[f.id][tonumber(rolleId) or 0]
    if not m or not neu then return false, 'NICHT_GEFUNDEN' end
    local alt = F.rollen[f.id][m.rolle]
    if not unterMir(src, f, alt and alt.rang or 0) or not unterMir(src, f, neu.rang) then return false, 'Nur unterhalb deiner eigenen Rolle.' end
    m.rolle = neu.id
    MySQL.update.await('UPDATE ds_firmen_mitglieder SET rolle_id = ?, rang = ? WHERE firma = ? AND citizenid = ?', { neu.id, neu.rang, f.id, cid })
    local p = FW.srcVonCid(cid)
    if p then F.meineSenden(p) FW.notify(p, ('Neue Rolle bei „%s“: %s'):format(f.name, neu.name), 'inform') end
    FW.mail(cid, f.name, 'Neue Position', ('Hallo %s,\n\ndu bist bei „%s“ ab sofort %s.\n\n%s'):format(m.name, f.name, neu.name, f.name))
    Finanzen.kontoZugriff(f)
    Audit.log(f.id, src, 'personal.rolle', { cid = cid, name = m.name, von = alt and alt.name, zu = neu.name })
    Betriebe.rolleGeaendert(f)
    return true, ('%s ist jetzt %s.'):format(m.name, neu.name)
end

---------------------------------------------------------------------------
-- Dienst (höchstens eine Firma) und Lohn
---------------------------------------------------------------------------

function Personal.dienst(src, f)
    -- Dienst in einem übernommenen Betrieb (Stempeluhr dort) endet auch hier, Job wird zurückgesetzt
    local bd = Betriebe.dienst[src]
    if bd then
        Betriebe.dienstBeenden(src)
        if bd.firma == f.id then return true, 'Dienst beendet.' end
    end
    if F.dienst[src] == f.id then
        F.dienst[src] = nil
        F.meineSenden(src)
        return true, 'Dienst beendet.'
    end
    if F.typOf(f).garage ~= true and F.anFirmenstandort(src, f, 30.0) == false then return false, 'Dienstbeginn nur an einem Standort der Firma.' end
    local vorher = F.dienst[src] and F.liste[F.dienst[src]]
    F.dienst[src] = f.id
    F.meineSenden(src)
    return true, vorher and ('Dienst bei „%s“ beendet, bei „%s“ begonnen.'):format(vorher.name, f.name) or 'Dienst begonnen.'
end

---Lohn einer Rolle je Intervall; der Inhaber bekommt sein selbst festgelegtes Geschäftsführergehalt (höchstens Config.Lohn.inhaberMax)
function Personal.lohnVon(f, r)
    if r and r.inhaber then return math.max(0, math.min(math.floor(tonumber(f.daten and f.daten.inhaberLohn) or 0), Config.Lohn.inhaberMax)) end
    return r and r.lohn or 0
end

---Geschäftsführergehalt festlegen (nur der Inhaber selbst)
function Personal.inhaberLohnSetzen(src, f, betrag)
    if f.inhaber ~= FW.cid(src) then return false, 'Das Geschäftsführergehalt legt der Inhaber fest.' end
    betrag = Validierung.zahl(betrag, 0, Config.Lohn.inhaberMax)
    if not betrag then return false, ('Zwischen %s und %s je %d Min.'):format(F.money(0), F.money(Config.Lohn.inhaberMax), Config.Lohn.intervallMin) end
    f.daten.inhaberLohn = betrag
    F.speichern(f)
    Audit.log(f.id, src, 'personal.inhaberlohn', { betrag = betrag })
    return true, ('Geschäftsführergehalt: %s je %d Min. im Dienst.'):format(F.money(betrag), Config.Lohn.intervallMin)
end

---Lohnrunde: jede Person im Dienst einzeln geschützt (ein Fehler betrifft nur sie)
function Personal.lohnRunde()
    Takt.jeweils('Lohn', F.dienst, function(id, src)
        local f = F.liste[id]
        local r = f and F.rolle(src, f)
        if not r then
            F.dienst[src] = nil
        elseif not Betriebe.dienst[src] and F.typOf(f).garage ~= true and F.anFirmenstandort(src, f, Config.Lohn.dienstradius) == false then
            F.dienst[src] = nil
            F.meineSenden(src)
            FW.notify(src, ('Dienst bei „%s“ beendet – du warst nicht am Arbeitsplatz.'):format(f.name), 'warning')
        elseif Personal.lohnVon(f, r) > 0 then
            local lohn = Personal.lohnVon(f, r)
            local ok, _, buchung = Finanzen.abbuchen(f, lohn, 'Lohn', ('%s %s'):format(r.inhaber and 'Geschäftsführergehalt' or 'Lohn', FW.name(src)), FW.name(src), 'lohn',
                { gegen = { typ = 'person', id = FW.cid(src), name = FW.name(src) } })
            if ok then
                if FW.gutschreiben(src, 'bank', lohn, ('Lohn %s'):format(f.name)) then
                    FW.notify(src, ('Lohn von „%s“: %s'):format(f.name, F.money(lohn)), 'success')
                elseif buchung then
                    Finanzen.zurueck(f, buchung, lohn)
                end
            else
                FW.notify(src, ('„%s“ konnte deinen Lohn nicht zahlen (Firmenkonto leer).'):format(f.name), 'error')
                local inh = FW.srcVonCid(f.inhaber)
                if inh then FW.notify(inh, ('Lohn für %s konnte nicht gezahlt werden – Firmenkonto leer!'):format(FW.name(src)), 'error') end
            end
        end
    end)
end

Takt.neu('Lohn', Config.Lohn.intervallMin * 60000, Personal.lohnRunde)
