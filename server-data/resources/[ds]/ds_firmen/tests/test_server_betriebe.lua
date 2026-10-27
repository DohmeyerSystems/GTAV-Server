-- Tests Phase 6b: Übernahme von Job-Betrieben (LS Customs), Dienst mit Qbox-Job auf Zeit, Konto-Exporte, Rückgabe
local ok, nicht, meldungen = 0, 0, {}
local function pruefe(bed, text) if bed then ok = ok + 1 else nicht = nicht + 1 meldungen[#meldungen + 1] = text end end
local F = Firmen
F.geladen = true
local amt = Standorte.gewerbeamtOrt()
local api = CALLBACKS['ds_firmen:server:api']
local function rufe(src, aktion, firma, daten) ZEIT_MS = (ZEIT_MS or 100000) + 5000 return api(src, aktion, firma, daten or {}) end
local function konto(f) return KONTEN['firma_' .. f.id] end
local BURTON, SANDY = 'mechanic:burton', 'mechanic:sandy'

-- Werkstatt-Firma (ohne Gewerbefläche) und ein Laden gründen
spieler(1, 'CID1', 1000000) POS[1] = vec3(amt.x, amt.y, amt.z)
local _, r = Gruendung.gruenden(1, { branche = 'werkstatt', name = 'Benny Motors', sitz = 'keiner', startkapital = 300000 })
local W = F.liste[type(r) == 'table' and r.id or -1]
if not W then return 0, 1, { 'Gründung fehlgeschlagen: ' .. tostring(r) } end
W.daten.bcBis = os.time() + 3600
pruefe(F.hatModul(W, 'werkstatt'), 'Branche Kfz-Werkstatt hat Modul werkstatt')
spieler(9, 'CID9', 1000000) POS[9] = vec3(amt.x, amt.y, amt.z)
local _, r2 = Gruendung.gruenden(9, { branche = 'kurier', name = 'Kraft Kurier', sitz = 'keiner', startkapital = 300000 })
local K = F.liste[type(r2) == 'table' and r2.id or -1]
K.daten.bcBis = os.time() + 3600

-- Hinweis im Gründungsassistenten (Kfz-Werkstatt)
local gd = Gruendung.daten(1)
local wb
for _, x in ipairs(gd.branchen) do if x.key == 'werkstatt' then wb = x end end
pruefe(wb and #wb.betriebe == 4 and wb.betriebe[1].frei and not wb.betriebe[3].eingerichtet, 'Assistent: Werkstatt-Branche zeigt übernehmbare Werkstätten')

-- Übernahme
local l = rufe(1, 'betriebe.liste', W.id)
pruefe(l.ok and #l.daten.betriebe == 4 and l.daten.betriebe[1].passt and not l.daten.betriebe[1].betreiber, 'Liste: vier Betriebe')
pruefe(l.daten.betriebe[1].eingerichtet and not l.daten.betriebe[3].eingerichtet and l.daten.betriebe[3].coords == nil, 'Tuner ohne Punkte: nicht eingerichtet, keine Karte')
local nichtDa = rufe(1, 'betriebe.kaufen', W.id, { betrieb = 'mechanic:tuner', key = 'kauf-tuner-1' })
pruefe(nichtDa.ok == false and tostring(nichtDa.meldung):find('eingerichtet'), 'nicht eingerichtete Werkstatt nicht übernehmbar: ' .. tostring(nichtDa.meldung))
pruefe(rufe(9, 'betriebe.kaufen', K.id, { betrieb = BURTON, key = 'kauf-kurier-1' }).ok == false, 'Kurierdienst darf keine Werkstatt übernehmen')
local vorher = konto(W)
local a = rufe(1, 'betriebe.kaufen', W.id, { betrieb = BURTON, key = 'kauf-burton-1' })
pruefe(a.ok, 'Burton übernommen: ' .. tostring(a.meldung))
pruefe(konto(W) == vorher - 180000 and Betriebe.firma(BURTON) == W and BETRIEBE_DB[BURTON].firma == W.id, 'Kaufpreis vom Konto, Betreiber gesetzt')
pruefe(GlobalState.ds_betriebe[BURTON] and GlobalState.ds_betriebe[BURTON].name == 'Benny Motors', 'GlobalState für Clients')
pruefe(rufe(1, 'betriebe.kaufen', W.id, { betrieb = BURTON, key = 'kauf-burton-1' }).ok == false and konto(W) == vorher - 180000, 'kein Doppelkauf')
pruefe(Standorte.pacht(W) == 1800, 'Wochenpacht enthält den Betrieb')
pruefe(EXPORTIERT.BetriebsBetreiber('mechanic', 'burton').id == W.id and EXPORTIERT.BetriebsBetreiber('mechanic', 'sandy') == nil, 'Export BetriebsBetreiber')

-- Personal: Azubi (Grad 0) mit eigenem Hauptjob Polizei
local azubi = spieler(2, 'CID2', 0)
azubi.PlayerData.jobs = { police = 1 }
azubi.PlayerData.job = { name = 'police', onduty = true, grade = { level = 1 } }
POS[1], POS[2] = vec3(0, 0, 0), vec3(1, 0, 0)
Personal.einstellen(1, W, 2)
pruefe(F.darf(2, W, 'werkstatt.arbeiten') and not F.darf(2, W, 'betriebe.verwalten'), 'Vorlage Werkstatt: Azubi darf arbeiten, nicht übernehmen')
pruefe(PSTATE[2] and PSTATE[2].state.ds_betriebe and PSTATE[2].state.ds_betriebe[1] == BURTON, 'Client kennt Stempeluhr-Betrieb')
pruefe(select(1, EXPORTIERT.BetriebDienst(2, 'mechanic', 'sandy')) == false, 'Sandy ist Staatsbetrieb')

local d1, m1 = EXPORTIERT.BetriebDienst(2, 'mechanic', 'burton')
local pd = azubi.PlayerData
pruefe(d1 and pd.job.name == 'mechanic' and pd.job.onduty and pd.job.grade.level == 0 and pd.jobs.police == 1, 'Dienst: Job mechanic Grad 0, Polizei bleibt: ' .. tostring(m1))
pruefe(F.dienst[2] == W.id and BDIENST_DB.CID2 and BDIENST_DB.CID2.vorher_job == 'police', 'Firmendienst + Merkzettel')
local bd = EXPORTIERT.BetriebsDienst(2)
pruefe(bd and bd.firma == W.id and bd.kennung == 'burton' and bd.konto == 'firma_' .. W.id, 'Export BetriebsDienst')
pruefe(EXPORTIERT.BetriebsDienst(1) == nil, 'Inhaber ohne Dienst: kein Betriebsdienst')

-- Geld über das Journal
vorher = konto(W)
pruefe(EXPORTIERT.BetriebBuchen(2, 'aus', 500, 'einkauf', '2x Reifen', 'Großhandel') == true and konto(W) == vorher - 500, 'Einkauf vom Firmenkonto')
pruefe(EXPORTIERT.BetriebBuchen(2, 'aus', 500, 'lohn', 'x') == false, 'nur Einkauf/Verkauf')
pruefe(EXPORTIERT.BetriebBuchen(1, 'aus', 500, 'einkauf', 'x') == false, 'nur im Betriebsdienst')
pruefe(EXPORTIERT.BetriebBuchen(2, 'ein', 180, 'verkauf', 'Wrack') == true and konto(W) == vorher - 320, 'Erlös ohne Steuer')
local journalOk = false
for _, b in pairs(BUCHUNGEN) do if b.firma == W.id and b.kategorie == 'einkauf' and b.betrag == 500 and b.akteur == 'CID2' then journalOk = true end end
pruefe(journalOk, 'Einkauf steht im Journal mit Akteur')

-- Rang folgt der Rolle, ohne Dienstende
local rolle = F.rollen[W.id][F.mitglieder[W.id].CID2.rolle]
rolle.jobGrad = 2
Betriebe.rolleGeaendert(W)
pruefe(pd.jobs.mechanic == 2 and pd.job.onduty and Betriebe.dienst[2], 'Rang 2 nach Rollenänderung, weiter im Dienst')
rolle.jobGrad = 9
Betriebe.pruefen()
pruefe(pd.jobs.mechanic == 3, 'Rang höchstens Meister (kein Chef-Grad)')

-- Recht entzogen → Dienst endet, Polizei wieder Hauptjob
local alteRechte = rolle.rechte
rolle.rechte = { 'lager.ansehen' }
Betriebe.pruefen()
pruefe(not Betriebe.dienst[2] and pd.job.name == 'police' and pd.jobs.mechanic == nil and not BDIENST_DB.CID2 and F.dienst[2] == nil, 'Rechteentzug: Job zurück')
rolle.rechte = alteRechte

-- /duty aus (Qbox) → Dienst im Betrieb endet sauber
EXPORTIERT.BetriebDienst(2, 'mechanic', 'burton')
pd.job.onduty = false
Betriebe.pruefen()
pruefe(not Betriebe.dienst[2] and pd.job.name == 'police' and pd.jobs.mechanic == nil, '/duty aus: Job zurück')

-- Büro-PC „Dienst beenden“ beendet auch den Betriebsdienst
EXPORTIERT.BetriebDienst(2, 'mechanic', 'burton')
a = rufe(2, 'dienst', W.id)
pruefe(a.ok and not Betriebe.dienst[2] and pd.job.name == 'police', 'Büro-PC: Dienst beendet, Job zurück')

-- Stempeluhr zweimal = ein- und ausstempeln
EXPORTIERT.BetriebDienst(2, 'mechanic', 'burton')
EXPORTIERT.BetriebDienst(2, 'mechanic', 'burton')
pruefe(not Betriebe.dienst[2] and pd.job.name == 'police', 'Stempeluhr schaltet um')

-- Grenzen: zu wenige Job-Plätze, staatlich angestellt, Fremde
MAX_JOBS = 1
local d2, m2 = EXPORTIERT.BetriebDienst(2, 'mechanic', 'burton')
pruefe(d2 == false and m2:find('max_jobs_per_player') and not BDIENST_DB.CID2 and pd.job.name == 'police', 'max_jobs zu klein: klare Meldung, nichts geändert')
MAX_JOBS = 2
local staat = spieler(3, 'CID3', 0)
staat.PlayerData.jobs = { mechanic = 1 }
staat.PlayerData.job = { name = 'mechanic', onduty = true, grade = { level = 1 } }
POS[3] = vec3(2, 0, 0)
Personal.einstellen(1, W, 3)
pruefe(EXPORTIERT.BetriebDienst(3, 'mechanic', 'burton') == false, 'Staatsmechaniker kann nicht zusätzlich für die Firma stempeln')
spieler(4, 'CID4', 0)
pruefe(EXPORTIERT.BetriebDienst(4, 'mechanic', 'burton') == false, 'Fremde dürfen nicht stempeln')

-- Absturz: Spieler weg, später offline zurückgesetzt
EXPORTIERT.BetriebDienst(2, 'mechanic', 'burton')
SPIELER[2] = nil
OFFLINE.CID2 = azubi
source = 2
EVENT_HANDLERS.playerDropped()
pruefe(not Betriebe.dienst[2] and pd.job.name == 'police' and pd.jobs.mechanic == nil and not BDIENST_DB.CID2, 'Absturz: offline zurückgesetzt')
OFFLINE.CID2 = nil
SPIELER[2] = azubi

-- Einloggen mit liegengebliebenem Merkzettel (z. B. Serverabsturz)
local alt = spieler(5, 'CID5', 0)
alt.PlayerData.jobs = { mechanic = 1 }
alt.PlayerData.job = { name = 'mechanic', onduty = true, grade = { level = 1 } }
BDIENST_DB.CID5 = { citizenid = 'CID5', betrieb = BURTON, firma = W.id, job = 'mechanic', vorher_job = 'unemployed' }
EVENT_HANDLERS['QBCore:Server:PlayerLoaded'](alt)
pruefe(alt.PlayerData.job.name == 'unemployed' and alt.PlayerData.jobs.mechanic == nil and not BDIENST_DB.CID5, 'Login: Job auf Zeit entfernt')

-- Rückgabe: Dienst endet, Rückkauf 50 %
EXPORTIERT.BetriebDienst(2, 'mechanic', 'burton')
POS[1] = vec3(amt.x, amt.y, amt.z)
vorher = konto(W)
a = rufe(1, 'betriebe.rueckgabe', W.id, { betrieb = BURTON, key = 'rueckgabe-burton-1' })
pruefe(a.ok and konto(W) == vorher + 90000 and Betriebe.firma(BURTON) == nil and not BETRIEBE_DB[BURTON], 'Rückgabe mit 50 % Rückkauf: ' .. tostring(a.meldung))
pruefe(not Betriebe.dienst[2] and pd.job.name == 'police' and GlobalState.ds_betriebe[BURTON] == nil, 'Rückgabe beendet den Dienst')
pruefe(Standorte.pacht(W) == 0, 'keine Pacht mehr')

-- Limit je Firma und Auflösung
a = rufe(1, 'betriebe.kaufen', W.id, { betrieb = SANDY, key = 'kauf-sandy-1' })
pruefe(a.ok and Betriebe.firma(SANDY) == W, 'Sandy übernommen')
EXPORTIERT.BetriebDienst(2, 'mechanic', 'sandy')
F.aufloesen(W, 'Test', true)
pruefe(Betriebe.firma(SANDY) == nil and not BETRIEBE_DB[SANDY] and not Betriebe.dienst[2] and pd.job.name == 'police', 'Auflösung gibt Betriebe zurück und beendet den Dienst')

return ok, nicht, meldungen
