-- Übernehmbare Job-Betriebe (Phase 6b, Betreiber-Adapter): Kauf/Rückgabe, Wochenpacht, Dienst mit Qbox-Job auf Zeit.
-- Ein Betrieb ohne Betreiber läuft als Staatsbetrieb weiter. Mit Betreiber fragt die Fach-Resource (ds_mechaniker)
-- über die Exporte unten nach Konto und Arbeitgeber; Geld läuft über das Journal (Finanzen.buchen).
-- Dienst: Firmenmitglieder mit dem Recht des Jobs bekommen an der Stempeluhr den Qbox-Job (z. B. mechanic) als Primärjob,
-- beim Dienstende den vorherigen zurück. ds_firmen_betriebsdienst merkt sich den alten Job, damit Absturz und Neustart nichts verlieren.
Betriebe = { betreiber = {}, dienst = {}, reserviert = {} } -- betreiber[key] = { firma, preis, seit }; dienst[src] = { firma, key, job, cid, grad }
local F = Firmen

local DEF = {}
for _, b in ipairs(Config.Betriebe) do DEF[b.key] = b end
function Betriebe.def(key) return DEF[key] end

---Firma, die den Betrieb führt (nil = Staatsbetrieb)
function Betriebe.firma(key)
    local b = Betriebe.betreiber[key]
    return b and F.liste[b.firma] or nil
end

---Betriebe einer Firma (Definitionen, nach Konfiguration sortiert)
function Betriebe.von(f)
    local l = {}
    for _, b in ipairs(Config.Betriebe) do
        local e = Betriebe.betreiber[b.key]
        if e and e.firma == f.id then l[#l + 1] = b end
    end
    return l
end

function Betriebe.pacht(f)
    local n = 0
    for _, b in ipairs(Betriebe.von(f)) do n = n + (b.pacht or 0) end
    return n
end

---Für Clients: wer führt welchen Betrieb (Blip-Namen, Stempeluhr)
function Betriebe.senden()
    local g = {}
    for key, e in pairs(Betriebe.betreiber) do
        local f = F.liste[e.firma]
        if f then g[key] = { firma = f.id, name = f.name } end
    end
    GlobalState.ds_betriebe = g
end

---------------------------------------------------------------------------
-- Rang im Betrieb (Qbox-Grad): Rolle legt ihn fest, sonst aus den Rechten; nie der Chef-Grad des Staatsbetriebs
---------------------------------------------------------------------------

function Betriebe.grad(src, f, job)
    local jc = Config.BetriebJobs[job]
    local r = F.rolle(src, f)
    if not jc or not r then return 0 end
    local g
    if r.jobGrad then g = r.jobGrad
    elseif r.inhaber or r.alles or RechteLib.hat(r, 'personal.einstellen') then g = jc.maxGrad
    elseif RechteLib.hat(r, 'einkauf.bestellen') then g = 2
    else g = 1 end
    return F.clamp(math.floor(g), 0, jc.maxGrad)
end

---Darf der Spieler in diesem Betrieb arbeiten? → Firma oder nil, Fehlertext
function Betriebe.darfArbeiten(src, key)
    local b = DEF[key]
    local f = Betriebe.firma(key)
    if not b or not f then return nil, 'Dieser Betrieb wird von der Stadt geführt.' end
    if not F.istMitglied(FW.cid(src), f) then return nil, ('%s gehört „%s“ – du arbeitest dort nicht.'):format(b.label, f.name) end
    local jc = Config.BetriebJobs[b.job]
    if not jc or not F.darf(src, f, jc.recht) then return nil, ('Deine Rolle bei „%s“ darf hier nicht arbeiten.'):format(f.name) end
    return f
end

---Betriebe, in denen der Spieler arbeiten darf (nur Anzeige im Client; der Server prüft jede Aktion selbst)
function Betriebe.spielerStatus(src)
    local l = {}
    for key in pairs(Betriebe.betreiber) do
        if Betriebe.darfArbeiten(src, key) then l[#l + 1] = key end
    end
    Player(src).state:set('ds_betriebe', #l > 0 and l or nil, true)
end

do
    local meineSenden = F.meineSenden
    function F.meineSenden(src)
        meineSenden(src)
        Betriebe.spielerStatus(src)
    end
end

---------------------------------------------------------------------------
-- Dienst mit Qbox-Job auf Zeit
---------------------------------------------------------------------------

---Job zurücksetzen (auch offline): vorherigen Job wieder primär, Job auf Zeit entfernen, Merkzettel löschen
local function jobZurueck(cid, job, vorher)
    local qbx = exports.qbx_core
    pcall(function()
        if not qbx:SetPlayerPrimaryJob(cid, vorher or 'unemployed') then qbx:SetPlayerPrimaryJob(cid, 'unemployed') end
    end)
    pcall(function() qbx:RemovePlayerFromJob(cid, job) end)
    MySQL.query.await('DELETE FROM ds_firmen_betriebsdienst WHERE citizenid = ?', { cid })
end

function Betriebe.dienstBeginnen(src, key)
    local f, err = Betriebe.darfArbeiten(src, key)
    if not f then return false, err end
    local b = DEF[key]
    local p = FW.spieler(src)
    if not p then return false, 'Nicht möglich.' end
    local cid = p.PlayerData.citizenid
    if p.PlayerData.jobs[b.job] then
        return false, 'Du bist in diesem Beruf schon bei der Stadt angestellt – zwei Arbeitgeber im selben Beruf gehen nicht.'
    end
    if Betriebe.dienst[src] then Betriebe.dienstBeenden(src) end
    local vorher = p.PlayerData.job.name
    local grad = Betriebe.grad(src, f, b.job)
    MySQL.insert.await([[INSERT INTO ds_firmen_betriebsdienst (citizenid, betrieb, firma, job, vorher_job) VALUES (?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE betrieb = VALUES(betrieb), firma = VALUES(firma), job = VALUES(job), vorher_job = VALUES(vorher_job), beginn = NOW()]],
        { cid, key, f.id, b.job, vorher })
    local ok, fehler = exports.qbx_core:AddPlayerToJob(cid, b.job, grad)
    if not ok then
        MySQL.query.await('DELETE FROM ds_firmen_betriebsdienst WHERE citizenid = ?', { cid })
        if fehler and fehler.code == 'max_jobs' then return false, 'Server-Einstellung: qbx:max_jobs_per_player muss mindestens 2 sein (bitte beim Team melden).' end
        return false, 'Der Dienst konnte nicht begonnen werden.'
    end
    exports.qbx_core:SetPlayerPrimaryJob(cid, b.job)
    exports.qbx_core:SetJobDuty(src, true)
    Betriebe.dienst[src] = { firma = f.id, key = key, job = b.job, cid = cid, grad = grad, vorher = vorher }
    Player(src).state:set('ds_betrieb', key, true) -- nur Anzeige im Client (Stempeluhr, Lager)
    local vorherFirma = F.dienst[src] and F.dienst[src] ~= f.id and F.liste[F.dienst[src]]
    F.dienst[src] = f.id
    F.meineSenden(src)
    Audit.log(f.id, src, 'betrieb.dienst', { betrieb = b.label, grad = grad })
    FW.log(('%s beginnt den Dienst bei „%s“ in %s (Rang %d)'):format(FW.name(src), f.name, b.label, grad), { source = src })
    local text = ('Dienst bei „%s“ in %s begonnen.'):format(f.name, b.label)
    if vorherFirma then text = ('Dienst bei „%s“ beendet. %s'):format(vorherFirma.name, text) end
    return true, text
end

---Dienst beenden (Stempeluhr, Büro-PC, Kündigung, Rückgabe, Watchdog). grund = Hinweis an den Spieler
function Betriebe.dienstBeenden(src, grund)
    local d = Betriebe.dienst[src]
    if not d then return false, 'Du bist nicht im Dienst.' end
    Betriebe.dienst[src] = nil
    if F.dienst[src] == d.firma then F.dienst[src] = nil end
    jobZurueck(d.cid, d.job, d.vorher)
    if FW.spieler(src) then
        Player(src).state:set('ds_betrieb', nil, true)
        F.meineSenden(src)
        if grund then FW.notify(src, grund, 'warning') end
    end
    return true, 'Dienst beendet.'
end

function Betriebe.dienstUmschalten(src, key)
    local d = Betriebe.dienst[src]
    if d and d.key == key then return Betriebe.dienstBeenden(src) end
    return Betriebe.dienstBeginnen(src, key)
end

---Laufende Dienste prüfen: Rechte, Mitgliedschaft, Betreiber, Job/Dienst in Qbox, Rang (nach Rollenänderung)
function Betriebe.pruefen()
    for src, d in pairs(Betriebe.dienst) do
        local p = FW.spieler(src)
        local f = F.liste[d.firma]
        local b = Betriebe.betreiber[d.key]
        if not p then
            Betriebe.dienst[src] = nil
        elseif not f or not b or b.firma ~= f.id then
            Betriebe.dienstBeenden(src, 'Dienst beendet – der Betrieb gehört nicht mehr deiner Firma.')
        elseif not Betriebe.darfArbeiten(src, d.key) then
            Betriebe.dienstBeenden(src, ('Dienst beendet – deine Rolle bei „%s“ darf dort nicht mehr arbeiten.'):format(f.name))
        elseif F.dienst[src] ~= f.id or p.PlayerData.job.name ~= d.job or not p.PlayerData.job.onduty then
            -- Dienst anderswo beendet (Kündigung, andere Firma, /duty, Admin-Jobwechsel): Job zurücksetzen
            Betriebe.dienstBeenden(src, 'Dienst im Betrieb beendet.')
        else
            local grad = Betriebe.grad(src, f, d.job)
            if grad ~= d.grad then
                d.grad = grad
                exports.qbx_core:AddPlayerToJob(d.cid, d.job, grad)
                exports.qbx_core:SetJobDuty(src, true)
            end
        end
    end
end

function Betriebe.rolleGeaendert(f)
    Betriebe.pruefen()
    F.mitgliederSenden(f)
end

Takt.neu('Betriebsdienst', 20000, Betriebe.pruefen)

---------------------------------------------------------------------------
-- Laden, Spieler-Ereignisse
---------------------------------------------------------------------------

function Betriebe.laden()
    for _, r in ipairs(MySQL.query.await('SELECT betrieb, firma, preis, UNIX_TIMESTAMP(seit) AS seit FROM ds_firmen_betriebe') or {}) do
        if DEF[r.betrieb] and F.liste[r.firma] then
            Betriebe.betreiber[r.betrieb] = { firma = r.firma, preis = r.preis, seit = r.seit }
        else
            -- Betrieb nicht mehr konfiguriert oder Firma aufgelöst: zurück an die Stadt
            MySQL.query.await('DELETE FROM ds_firmen_betriebe WHERE betrieb = ?', { r.betrieb })
        end
    end
    -- Dienste aus der Zeit vor dem Neustart: Job zurücksetzen (Dienst beginnt man an der Stempeluhr neu)
    for _, r in ipairs(MySQL.query.await('SELECT citizenid, job, vorher_job FROM ds_firmen_betriebsdienst') or {}) do
        jobZurueck(r.citizenid, r.job, r.vorher_job)
    end
    Betriebe.senden()
end

-- Beim Einloggen: Job auf Zeit aus einer abgebrochenen Sitzung zurücksetzen
AddEventHandler('QBCore:Server:PlayerLoaded', function(p)
    local cid = p and p.PlayerData and p.PlayerData.citizenid
    if not cid or not F.geladen then return end
    local r = MySQL.single.await('SELECT job, vorher_job FROM ds_firmen_betriebsdienst WHERE citizenid = ?', { cid })
    if r then jobZurueck(cid, r.job, r.vorher_job) end
end)

AddEventHandler('playerDropped', function()
    local d = Betriebe.dienst[source]
    if not d then return end
    Betriebe.dienst[source] = nil
    -- kurz warten, bis Qbox den Spieler gespeichert hat; dann offline zurücksetzen (Merkzettel bleibt bis dahin als Rückfall)
    SetTimeout(5000, function()
        local r = MySQL.single.await('SELECT job, vorher_job FROM ds_firmen_betriebsdienst WHERE citizenid = ?', { d.cid })
        if r and not FW.vonCid(d.cid) then jobZurueck(d.cid, r.job, r.vorher_job) end
    end)
end)

-- Stopp: Jobs sofort zurücksetzen (ohne Datenbank – der Merkzettel räumt beim nächsten Start auf)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, d in pairs(Betriebe.dienst) do
        pcall(function()
            exports.qbx_core:SetPlayerPrimaryJob(d.cid, d.vorher or 'unemployed')
            exports.qbx_core:RemovePlayerFromJob(d.cid, d.job)
        end)
    end
end)

---------------------------------------------------------------------------
-- Übernahme und Rückgabe (Büro-PC, Recht „betriebe.verwalten“)
---------------------------------------------------------------------------

---Ist der Betrieb vor Ort eingerichtet? Werkstätten fragen ds_mechaniker (Punkte per /werkstattpunkt) → ok, coords
function Betriebe.verfuegbar(b)
    if b.job == 'mechanic' and GetResourceState('ds_mechaniker') == 'started' then
        local ok, bereit, c = pcall(function() return exports.ds_mechaniker:WerkstattBereit(b.kennung) end)
        if ok and bereit ~= nil then return bereit == true, c or b.coords end -- nil: ältere ds_mechaniker-Version ohne Export
    end
    return b.coords ~= nil, b.coords
end

function Betriebe.liste(src, f)
    local l = {}
    for _, b in ipairs(Config.Betriebe) do
        local e = Betriebe.betreiber[b.key]
        local fb = e and F.liste[e.firma]
        local da, c = Betriebe.verfuegbar(b)
        l[#l + 1] = { key = b.key, label = b.label, preis = b.preis, pacht = b.pacht, coords = c and { x = c.x, y = c.y } or nil, eingerichtet = da or e ~= nil,
            passt = F.hatModul(f, b.modul), eigen = fb ~= nil and fb.id == f.id, betreiber = fb and fb.name or nil, seit = e and e.seit or nil,
            rueckkauf = e and math.floor((e.preis or 0) * Config.RueckkaufStadt) or nil, imDienst = 0 }
        if fb and fb.id == f.id then
            for _, d in pairs(Betriebe.dienst) do if d.key == b.key then l[#l].imDienst = l[#l].imDienst + 1 end end
        end
    end
    return { betriebe = l, max = Config.MaxBetriebeProFirma, eigene = #Betriebe.von(f), konto = Finanzen.kontostand(f), darf = F.darf(src, f, 'betriebe.verwalten') }
end

function Betriebe.kaufen(src, f, key, schluessel)
    local b = DEF[key]
    if not b then return false, 'NICHT_GEFUNDEN' end
    if not F.hatModul(f, b.modul) then return false, ('Für %s braucht die Firma die passende Branche.'):format(b.label) end
    if Betriebe.betreiber[key] or Betriebe.reserviert[key] then return false, 'Dieser Betrieb hat schon einen Betreiber.' end
    if not Betriebe.verfuegbar(b) then return false, ('%s ist noch nicht eingerichtet (Team: /werkstattpunkt).'):format(b.label) end
    if #Betriebe.von(f) >= Config.MaxBetriebeProFirma then return false, ('Höchstens %d Betriebe je Firma.'):format(Config.MaxBetriebeProFirma) end
    Betriebe.reserviert[key] = true
    local ok, err = Buchhaltung.zahlung(src, f, b.preis, function()
        local gebucht, fehler = Finanzen.buchen({ firma = f, richtung = 'aus', betrag = b.preis, kategorie = 'betrieb', zweck = ('Übernahme %s'):format(b.label),
            gegen = { typ = 'staat', name = 'Stadt Los Santos' }, akteur = src, schluessel = schluessel })
        if not gebucht then return false, fehler == 'DOPPELT' and 'Schon übernommen.' or fehler end
        Finanzen.anStaat(b.preis, 'Betriebsübernahme', ('%s übernimmt %s'):format(f.name, b.label), f.name)
        MySQL.insert.await('INSERT INTO ds_firmen_betriebe (betrieb, firma, preis) VALUES (?, ?, ?)', { key, f.id, b.preis })
        Betriebe.betreiber[key] = { firma = f.id, preis = b.preis, seit = os.time() }
        return true
    end)
    Betriebe.reserviert[key] = nil
    if not ok then return false, err end
    Betriebe.senden()
    F.mitgliederSenden(f)
    TriggerEvent('ds_firmen:betriebGeaendert', key, f.id)
    Audit.log(f.id, src, 'betrieb.kaufen', { name = b.label, betrag = b.preis })
    FW.log(('„%s“ übernimmt %s für %s (%s)'):format(f.name, b.label, F.money(b.preis), FW.name(src)), { source = src })
    return true, ('%s gehört jetzt zu „%s“. Pacht %s pro Woche. Personal mit dem Recht „In übernommenen Werkstätten arbeiten“ stempelt dort ein.')
        :format(b.label, f.name, F.money(b.pacht))
end

---Betrieb an die Stadt zurück (ohne Erstattung bei Auflösung/Team)
function Betriebe.freigeben(key, grund)
    local e = Betriebe.betreiber[key]
    if not e then return false end
    -- sofort (vor dem ersten await) freigeben: ein zweiter, gleichzeitiger Aufruf darf den Rückkauf nicht noch einmal auslösen
    Betriebe.betreiber[key] = nil
    for src, d in pairs(Betriebe.dienst) do
        if d.key == key then Betriebe.dienstBeenden(src, ('Dienst beendet – %s'):format(grund)) end
    end
    MySQL.query.await('DELETE FROM ds_firmen_betriebe WHERE betrieb = ?', { key })
    Betriebe.senden()
    TriggerEvent('ds_firmen:betriebGeaendert', key, nil)
    return true
end

function Betriebe.zurueckgeben(src, f, key, schluessel)
    local b, e = DEF[key], Betriebe.betreiber[key]
    if not b or not e or e.firma ~= f.id then return false, 'NICHT_GEFUNDEN' end
    local erloes = math.floor((e.preis or 0) * Config.RueckkaufStadt)
    if not Betriebe.freigeben(key, ('„%s“ hat %s an die Stadt zurückgegeben.'):format(f.name, b.label)) then return false, 'NICHT_GEFUNDEN' end
    if erloes > 0 then
        Finanzen.buchen({ firma = f, richtung = 'ein', betrag = erloes, kategorie = 'betrieb', zweck = ('Rückgabe %s'):format(b.label),
            gegen = { typ = 'staat', name = 'Stadt Los Santos' }, akteur = src, schluessel = schluessel })
    end
    F.mitgliederSenden(f)
    Audit.log(f.id, src, 'betrieb.rueckgabe', { name = b.label, betrag = erloes })
    FW.log(('„%s“ gibt %s an die Stadt zurück (%s)'):format(f.name, b.label, FW.name(src)), { source = src })
    return true, erloes > 0 and ('%s zurückgegeben – %s Rückkauf aufs Firmenkonto.'):format(b.label, F.money(erloes)) or ('%s zurückgegeben.'):format(b.label)
end

---Firma aufgelöst: alle Betriebe ohne Erstattung zurück an die Stadt
function Betriebe.firmaAufgeloest(f)
    for _, b in ipairs(Betriebe.von(f)) do Betriebe.freigeben(b.key, ('„%s“ wurde aufgelöst.'):format(f.name)) end
end

F.API['betriebe.liste'] = { modus = 'buero', fn = function(src, f) return true, Betriebe.liste(src, f) end }
F.API['betriebe.kaufen'] = { recht = 'betriebe.verwalten', modus = 'buero', schwer = true, fn = function(src, f, d)
    return Betriebe.kaufen(src, f, tostring(d.betrieb or ''), Buchhaltung.schluessel(src, d.key))
end }
F.API['betriebe.rueckgabe'] = { recht = 'betriebe.verwalten', modus = 'buero', schwer = true, fn = function(src, f, d)
    return Betriebe.zurueckgeben(src, f, tostring(d.betrieb or ''), Buchhaltung.schluessel(src, d.key))
end }

---------------------------------------------------------------------------
-- Exporte für die Fach-Resources (ds_mechaniker, qbx_customs)
---------------------------------------------------------------------------

---Betreiber eines Betriebs: { id, name } oder nil (Staatsbetrieb)
exports('BetriebsBetreiber', function(job, kennung)
    local f = Betriebe.firma(('%s:%s'):format(tostring(job), tostring(kennung)))
    return f and { id = f.id, name = f.name } or nil
end)

---Darf der Spieler den Betrieb vor Ort einrichten (z. B. Werkstatt-Tore)? Mitglied der Betreiber-Firma mit „betriebe.verwalten“
exports('BetriebVerwalten', function(src, job, kennung)
    local f = Betriebe.firma(('%s:%s'):format(tostring(job), tostring(kennung)))
    return f ~= nil and F.darf(src, f, 'betriebe.verwalten') == true
end)

---Arbeitgeber eines Spielers im Dienst: { firma, name, betrieb, kennung, job, konto } oder nil (Stadt / kein Betriebsdienst)
exports('BetriebsDienst', function(src)
    local d = Betriebe.dienst[tonumber(src) or -1]
    local f = d and F.liste[d.firma]
    if not f then return nil end
    return { firma = f.id, name = f.name, betrieb = d.key, kennung = DEF[d.key].kennung, job = d.job, konto = F.konto(f) }
end)

---Stempeluhr im Betrieb: Dienst beginnen/beenden → ok, meldung
exports('BetriebDienst', function(src, job, kennung)
    if not F.geladen then return false, 'Das Firmensystem startet noch.' end
    return Betriebe.dienstUmschalten(src, ('%s:%s'):format(tostring(job), tostring(kennung)))
end)

---Kontostand des Arbeitgebers (nur im Betriebsdienst)
exports('BetriebKontostand', function(src)
    local d = Betriebe.dienst[tonumber(src) or -1]
    local f = d and F.liste[d.firma]
    return f and Finanzen.kontostand(f) or 0
end)

---Geld des Arbeitgebers bewegen (nur im Betriebsdienst): Einkauf (aus) oder Verkauf/Erlös (ein, ohne Umsatzsteuer)
---@return boolean ok, string|nil fehler
exports('BetriebBuchen', function(src, richtung, betrag, kategorie, zweck, gegenName)
    local d = Betriebe.dienst[tonumber(src) or -1]
    local f = d and F.liste[d.firma]
    if not f then return false, 'Kein Dienst in einem übernommenen Betrieb.' end
    if not ((richtung == 'aus' and kategorie == 'einkauf') or (richtung == 'ein' and kategorie == 'verkauf')) then return false, 'Ungültige Buchung.' end
    local ok, err = Finanzen.buchen({ firma = f, richtung = richtung, betrag = betrag, kategorie = kategorie, zweck = zweck and tostring(zweck):sub(1, 160) or nil,
        bankTitel = DEF[d.key].label, gegen = { typ = 'extern', name = gegenName or DEF[d.key].label }, akteur = src })
    if not ok then return false, err end
    return true
end)
