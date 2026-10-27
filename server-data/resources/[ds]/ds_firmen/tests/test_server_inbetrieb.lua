-- Tests Phase 10: Inbetriebnahme – Vorlagen als Entwurf, Prüfung der Punkte, Freigabe, Kaufsperre, /firmentakt
local ok, nicht, meldungen = 0, 0, {}
local function pruefe(bed, text) if bed then ok = ok + 1 else nicht = nicht + 1 meldungen[#meldungen + 1] = text end end
local F = Firmen
F.geladen = true
ADMINS = { [50] = true }
spieler(50, 'TEAM', 0)
spieler(51, 'CID51', 0)
local amt = Standorte.gewerbeamtOrt()

-- Vorlagen
local n = #Config.StandortVorlagen
pruefe(n >= 15, 'mindestens 15 Vorlagen: ' .. n)
for _, v in ipairs(Config.StandortVorlagen) do pruefe(not (v.notiz or ''):find('%[forge%]'), 'keine Vorlage für [forge] (nicht gestartet): ' .. v.key) end
local typen = {}
for _, v in ipairs(Config.StandortVorlagen) do typen[v.typ] = true pruefe(Config.Typen[v.typ] ~= nil, 'Vorlage mit gültiger Art: ' .. v.key) end
pruefe(typen.farm and typen.muehle and typen.imbiss and typen.bar and typen.weingut and typen.dienstleister, 'Vorlagen decken Lieferkette, Gastro und Dienstleister ab')
pruefe(CALLBACKS['ds_firmen:server:adminVorlagen'](51) == false, 'Import nur fürs Team')
local okI, mI = CALLBACKS['ds_firmen:server:adminVorlagen'](50)
local entwuerfe = {}
for _, s in pairs(F.standorte) do if s.status == 'entwurf' then entwuerfe[s.vorlage] = s end end
local anzahl = 0
for _ in pairs(entwuerfe) do anzahl = anzahl + 1 end
pruefe(okI and anzahl == n, 'alle Vorlagen als Entwurf angelegt: ' .. tostring(mI))
pruefe(Inbetrieb.importieren(50) == 0 and #Inbetrieb.neueVorlagen() == 0, 'zweiter Import legt nichts doppelt an')
-- Veraltete Vorlage (aus der Config entfernt) → Aufräumen löscht nur diesen Entwurf
local alt = MySQL.insert.await("INSERT INTO ds_firmen_standorte (name, typ, preis, pacht, punkte, status, vorlage) VALUES (?, ?, ?, ?, ?, 'entwurf', ?)", { 'Alt-MLO', 'imbiss', 1, 1, '{}', 'imbiss_entfernt' })
F.standorte[alt] = { id = alt, name = 'Alt-MLO', typ = 'imbiss', preis = 1, pacht = 1, punkte = {}, status = 'entwurf', vorlage = 'imbiss_entfernt' }
pruefe(#Inbetrieb.veralteteVorlagen() == 1, 'veralteter Entwurf erkannt')
pruefe(CALLBACKS['ds_firmen:server:adminVorlagenAufraeumen'](51) == false, 'Aufräumen nur fürs Team')
local okA = CALLBACKS['ds_firmen:server:adminVorlagenAufraeumen'](50)
pruefe(okA and F.standorte[alt] == nil and entwuerfe.farm_oneil and F.standorte[entwuerfe.farm_oneil.id] ~= nil, 'Aufräumen löscht nur den veralteten Entwurf')
local hof = entwuerfe.farm_oneil
pruefe(hof and hof.punkte.anker and hof.punkte.anker.genau == 'grob' and hof.preis == Config.Typen.farm.preis, 'Hof: Anker und Standardpreis')

-- Entwurf ist nicht kaufbar
local frei = false
for _, x in ipairs(Standorte.freie('farm')) do if x.id == hof.id then frei = true end end
pruefe(not frei, 'Entwurf erscheint nicht im Gewerbeamt')
spieler(52, 'CID52', 1000000) POS[52] = vec3(amt.x, amt.y, amt.z)
local okG = Gruendung.gruenden(52, { branche = 'farm', name = 'Hof Vorschnell', sitz = 'standort', standort = hof.id, startkapital = 20000 })
pruefe(okG == false, 'Gründung auf einem Entwurf abgelehnt')

-- Prüfung und Freigabe
local okF, mF = CALLBACKS['ds_firmen:server:adminFreigeben'](50, hof.id)
pruefe(okF == false and mF:find('Theke') and mF:find('Arbeitsplatz'), 'Freigabe ohne Punkte abgelehnt: ' .. tostring(mF))
local function p(x, y) return { x = x, y = y, z = 46.8 } end
hof.punkte.theke, hof.punkte.lager, hof.punkte.buero, hof.punkte.station = p(2441, 4976), p(2450, 4980), p(2445, 4970), p(2600, 4976)
local r = Inbetrieb.pruefen(hof)
pruefe(not r.ok and r.fehler[1] and r.fehler[1]:find('auseinander'), 'Punkt 159 m daneben wird erkannt')
hof.punkte.station = p(2460, 4990)
r = Inbetrieb.pruefen(hof)
pruefe(r.ok and #r.hinweise == 0, 'alle Punkte gesetzt und nah beieinander')
okF, mF = CALLBACKS['ds_firmen:server:adminFreigeben'](50, hof.id)
pruefe(okF and hof.status == 'bereit', 'Freigabe: ' .. tostring(mF))
frei = false
for _, x in ipairs(Standorte.freie('farm')) do if x.id == hof.id then frei = true end end
pruefe(frei, 'freigegeben: im Gewerbeamt kaufbar')
local gleich = { id = 999, name = 'Test', typ = 'laden', punkte = { theke = p(1, 1), lager = p(1, 1), buero = p(1, 1) } }
r = Inbetrieb.pruefen(gleich)
pruefe(r.ok and r.hinweise[1] and r.hinweise[1]:find('derselben Stelle'), 'NPC-Laden: gleiche Punkte nur ein Hinweis')
local werkstattDL = { id = 998, name = 'Büro', typ = 'dienstleister', punkte = { theke = p(1, 1), lager = p(2, 2), buero = p(3, 3) } }
r = Inbetrieb.pruefen(werkstattDL)
pruefe(not r.ok and table.concat(r.fehlt, ','):find('Parkplatz'), 'Dienstleister braucht Parkplatz und Ausparkplatz')

-- Zurückstellen
okF = CALLBACKS['ds_firmen:server:adminZurueckstellen'](50, hof.id)
pruefe(okF and hof.status == 'entwurf', 'freier Standort zurück auf Entwurf')
CALLBACKS['ds_firmen:server:adminFreigeben'](50, hof.id)
local H = select(2, Gruendung.gruenden(52, { branche = 'farm', name = 'Hof Richtig', sitz = 'standort', standort = hof.id, startkapital = 20000 }))
pruefe(type(H) == 'table' and F.liste[H.id], 'Gründung auf freigegebenem Standort')
okF = CALLBACKS['ds_firmen:server:adminZurueckstellen'](50, hof.id)
pruefe(okF == false, 'belegter Standort bleibt freigegeben')

-- Admin-Liste: Entwürfe zuerst, mit Prüfung und Notiz
local liste = CALLBACKS['ds_firmen:server:adminListe'](50)
pruefe(liste.standorte[1].status == 'entwurf' and liste.standorte[1].pruefung and liste.vorlagenNeu == 0, 'Admin-Liste: Entwürfe oben, Prüfung dabei')
local mitNotiz = false
for _, s in ipairs(liste.standorte) do if s.notiz and s.notiz:find('fmfranco') then mitNotiz = true end end
pruefe(mitNotiz, 'Notiz (Interior) in der Admin-Liste')

-- /firmenstatus zeigt Standorte, /firmentakt führt aus
local st = Wartung.status()
local zeile
for _, z in ipairs(st.zeilen) do if z:find('^Standorte') then zeile = z end end
pruefe(zeile and zeile:find(('%d Entwürfe'):format(n - 1)), 'Status: Standorte und Entwürfe – ' .. tostring(zeile))
local laeufe = Takt.liste['Wartung'].laeufe
local gedruckt
local printAlt = print
print = function(t) gedruckt = t end
BEFEHLE.firmentakt(0, { name = 'wart' })
BEFEHLE.firmentakt(0, {})
print = printAlt
pruefe(Takt.liste['Wartung'].laeufe == laeufe + 1, '/firmentakt wartung führt die Wartung aus')
pruefe(gedruckt and gedruckt:find('Lohn') and gedruckt:find('Pacht'), '/firmentakt ohne Namen listet die Takte')
Takt.liste['Wartung'].laeuft = true
pruefe(select(1, Takt.jetzt('Wartung')) == false, 'Takt läuft nicht doppelt')
Takt.liste['Wartung'].laeuft = nil

return ok, nicht, meldungen
