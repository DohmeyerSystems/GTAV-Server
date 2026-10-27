-- Tests Phase 12: Testmodus (/firmentest nur mit Convar), Testfirmen ohne echtes Geld, Aufräumen, Testprotokoll und Bericht
local ok, nicht, meldungen = 0, 0, {}
local function pruefe(bed, text) if bed then ok = ok + 1 else nicht = nicht + 1 meldungen[#meldungen + 1] = text end end
local F = Firmen
F.geladen = true
ADMINS = { [60] = true }
local admin = spieler(60, 'TEAM60', 1000)
POS[60] = vec3(4000, 4000, 30)
local HINWEISE = {}
FW.notify = function(src, text, art) HINWEISE[#HINWEISE + 1] = { src = src, text = text, art = art } end
local function befehl(args) ZEIT_MS = (ZEIT_MS or 100000) + 5000 BEFEHLE.firmentest(60, args) return HINWEISE[#HINWEISE] end
local staat0 = KONTEN.staat or 0

-- Testmodus aus: nichts passiert
local h = befehl({ szenario = 'firma', wert = 'cafe' })
local anzahl = 0
for _ in pairs(F.liste) do anzahl = anzahl + 1 end
pruefe(h.art == 'error' and h.text:find('Testmodus ist aus') and anzahl == 0, 'ohne Convar kein Testszenario')
spieler(61, 'NORMAL', 0)
KONVARS.ds_firmen_testmodus = '1'
BEFEHLE.firmentest(61, { szenario = 'firma', wert = 'cafe' })
pruefe(HINWEISE[#HINWEISE].src == 61 and HINWEISE[#HINWEISE].art == 'error', 'nur das Team')

-- Testfirma mit Fläche an der eigenen Position
h = befehl({ szenario = 'firma', wert = 'cafe' })
local T
for _, f in pairs(F.liste) do if f.daten.test then T = f end end
pruefe(h.art == 'success' and T and T.branche == 'cafe', 'Testfirma Café angelegt: ' .. tostring(h.text))
local s = T and F.standorte[T.standort]
pruefe(s and s.notiz == '[TEST]' and s.punkte.station and s.punkte.theke.x == 4000, 'Testfläche an der Position, mit Arbeitsplatz')
pruefe(admin.PlayerData.money.bank == 1000, 'Tester zahlt nichts')
pruefe(KONTEN['firma_' .. T.id] == 50000 and (KONTEN.staat or 0) == staat0, '50.000 $ Testgeld, keine Gebühr an die Staatskasse')
local lager = INV[F.lagerId(T, s)] or {}
local waren = 0
for _ in pairs(lager) do waren = waren + 1 end
pruefe(waren >= 5, 'Großhandelsware im Lager: ' .. waren)
pruefe(befehl({ szenario = 'firma', wert = 'gibtsnicht' }).text:find('Branche angeben'), 'unbekannte Branche: Liste der Branchen')
h = befehl({ szenario = 'firma', wert = 'sicherheit' })
local D
for _, f in pairs(F.liste) do if f.daten.test and f.branche == 'sicherheit' then D = f end end
pruefe(D and D.standort == nil, 'Dienstleister ohne Fläche (Sitz „keiner“)')

-- Szenarien für die eigene Firma (Hauptfirma = erste)
F.dienst[60] = T.id
h = befehl({ szenario = 'npc' })
local npc = 0
for _, r in pairs(NPC_DB) do if r.firma == T.id and r.status == 'angeboten' then npc = npc + 1 end end
pruefe(h.art == 'success' and npc == 1, 'Kundenanfrage sofort: ' .. tostring(h.text))
h = befehl({ szenario = 'bewerbung' })
local bw
for _, b in pairs(BEWERB_DB) do if b.firma == T.id then bw = b end end
pruefe(h.art == 'success' and bw and bw.citizenid:sub(1, 5) == 'TEST-' and bw.status == 'offen', 'Testbewerbung mit Teststelle')
T.faellig = os.time() + 9999
befehl({ szenario = 'faellig', wert = 'pacht' })
pruefe(T.faellig <= os.time(), 'Pacht fällig gestellt')
KREDITE_DB[9901] = { id = 9901, schuldner_typ = 'firma', schuldner = tostring(T.id), name = T.name, antragsteller = 'TEAM60', betrag = 60000, wochen = 4, zins = 0, rate = 15000,
    rest = 60000, gezahlt = 0, faellig = os.time() + 86400, mahnstufe = 0, status = 'aktiv' }
befehl({ szenario = 'faellig', wert = 'kredit' })
pruefe(KREDITE_DB[9901].faellig <= os.time(), 'Kreditrate fällig gestellt')
pruefe(befehl({ szenario = 'faellig', wert = 'quatsch' }).art == 'error', 'unbekannter Termin abgelehnt')
befehl({ szenario = 'ruf', wert = '90' })
pruefe(Ruf.wert(T) == 90, 'Ruf gesetzt')
pruefe(befehl({ szenario = 'anlass', wert = tostring(T.id) }).art == 'error', 'eigene Firma nicht bewertbar')
spieler(62, 'FREMD', 1000000) POS[62] = vec3(4100, 4000, 30)
ADMINS[62] = true
ZEIT_MS = ZEIT_MS + 5000
BEFEHLE.firmentest(62, { szenario = 'firma', wert = 'laden' })
local L
for _, f in pairs(F.liste) do if f.daten.test and f.branche == 'laden' then L = f end end
h = befehl({ szenario = 'anlass', wert = tostring(L.id) })
pruefe(h.art == 'success' and ANLASS_DB[L.id .. ':TEAM60'], 'Bewertungsanlass für eine fremde Firma')

-- Aufräumen: Testgeld verschwindet (nicht in die Staatskasse), Kredit ohne Ausfallvermerk
local staatVorher = KONTEN.staat or 0
h = befehl({ szenario = 'aufraeumen' })
local rest = 0
for _, f in pairs(F.liste) do if f.daten.test then rest = rest + 1 end end
pruefe(h.art == 'success' and rest == 0, 'alle Testfirmen aufgelöst: ' .. tostring(h.text))
pruefe(KREDITE_DB[9901].status ~= 'abgeschrieben', 'kein Ausfallvermerk aus Testkrediten: ' .. KREDITE_DB[9901].status)
pruefe((KONTEN.staat or 0) - staatVorher <= 60000, 'Testgeld landet nicht als Insolvenzmasse in der Staatskasse (nur Kreditrückzahlung)')
local flaechen = 0
for _, x in pairs(F.standorte) do if x.notiz == '[TEST]' then flaechen = flaechen + 1 end end
pruefe(flaechen == 0, 'Testflächen gelöscht')
local tb = 0
for _, b in pairs(BEWERB_DB) do if b.citizenid:sub(1, 5) == 'TEST-' then tb = tb + 1 end end
pruefe(tb == 0, 'Testbewerbungen gelöscht')

-- Testprotokoll
pruefe(#Config.Testpunkte >= 100 and Config.TestAbschnitte[1].id == 'O', 'Testpunkte O–W aus der Checkliste')
pruefe(CALLBACKS['ds_firmen:server:testprotokoll'](61) == nil, 'Protokoll nur fürs Team')
local cb = CALLBACKS['ds_firmen:server:testErgebnis']
ZEIT_MS = ZEIT_MS + 1000
pruefe(cb(60, 'O1', 'ok'), 'O1 bestanden')
ZEIT_MS = ZEIT_MS + 1000
pruefe(cb(60, 'O2', 'fehler', 'Doppelklick bucht zweimal'), 'O2 Fehler mit Notiz')
ZEIT_MS = ZEIT_MS + 1000
pruefe(select(1, cb(60, 'Z99', 'ok')) == false and select(1, cb(60, 'O3', 'hack')) == false, 'unbekannter Punkt/Status abgelehnt')
local d = CALLBACKS['ds_firmen:server:testprotokoll'](60)
local o2
for _, p in ipairs(d.punkte) do if p.id == 'O2' then o2 = p end end
pruefe(o2 and o2.status == 'fehler' and o2.tester and o2.notiz:find('Doppelklick'), 'Protokoll zeigt Fehler mit Tester')
KONVARS.ds_firmen_testmodus = nil
BEFEHLE.testbericht(60)
local b = DATEIEN['testbericht.md']
pruefe(b and b:find('1 bestanden') and b:find('1 Fehler') and b:find('## Fehler') and b:find('Doppelklick'), 'Bericht als Datei, Fehler zuerst (auch ohne Testmodus)')
ZEIT_MS = ZEIT_MS + 1000
cb(60, 'O2', 'offen')
pruefe(PROTOKOLL.O2 == nil, 'zurücksetzen')

return ok, nicht, meldungen
