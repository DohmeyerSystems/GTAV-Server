-- Tests Phase 7: Kundenaufträge (NPC) mit Ruf und Wochentopf, Kredite (Firma und Person), Anteile
local ok, nicht, meldungen = 0, 0, {}
local function pruefe(bed, text) if bed then ok = ok + 1 else nicht = nicht + 1 meldungen[#meldungen + 1] = text end end
local F = Firmen
F.geladen = true
local amt = Standorte.gewerbeamtOrt()
local api = CALLBACKS['ds_firmen:server:api']
local function rufe(src, aktion, firma, daten) ZEIT_MS = (ZEIT_MS or 100000) + 5000 return api(src, aktion, firma, daten or {}) end
local function konto(f) return KONTEN['firma_' .. f.id] end
local function hin(src, o) POS[src] = vec3(o.x, o.y, o.z) end
local function schritte(id) return json.decode(NPC_DB[id].schritte) end
KONTEN.staat = 1000000

---------------------------------------------------------------------------
-- Kundenaufträge: Fracht (zwei Schritte mit Kiste)
---------------------------------------------------------------------------
spieler(1, 'CID1', 2000000) POS[1] = vec3(amt.x, amt.y, amt.z)
local _, r = Gruendung.gruenden(1, { branche = 'kurier', name = 'Blitz Kurier', sitz = 'keiner', startkapital = 10000 })
local K = F.liste[type(r) == 'table' and r.id or -1]
if not K then return 0, 1, { 'Gründung fehlgeschlagen: ' .. tostring(r) } end
K.daten.bcBis = os.time() + 3600
pruefe(Ruf.wert(K) == 50 and #Npc.artenFuer(K) == 1 and Npc.artenFuer(K)[1] == 'fracht', 'Kurier: Ruf 50, nur Fracht')
local fahrer = spieler(2, 'CID2', 0)
POS[1], POS[2] = vec3(0, 0, 0), vec3(1, 0, 0)
Personal.einstellen(1, K, 2)

local id = Npc.erzeugen(K, 'fracht')
pruefe(id and NPC_DB[id].status == 'angeboten' and #schritte(id) == 2 and NPC_DB[id].preis >= 250, 'Frachtangebot mit zwei Schritten')
local a = rufe(2, 'npc.annehmen', K.id, { id = id })
pruefe(a.ok == false, 'Mitarbeiter ohne Recht kann nicht annehmen')
a = rufe(1, 'npc.annehmen', K.id, { id = id, cid = 'CID2' })
pruefe(a.ok and NPC_DB[id].status == 'angenommen' and NPC_DB[id].fahrer == 'CID2', 'Inhaber teilt Fahrer zu: ' .. tostring(a.meldung))
local meine = Npc.meine(2)
pruefe(#meine == 1 and meine[1].typ == 'abholen', 'Fahrer sieht Ziel „abholen“')
local s1, s2 = schritte(id)[1], schritte(id)[2]
hin(2, s1.ort)
pruefe(select(1, Npc.schritt(2, id)) == false, 'nur im Dienst')
F.dienst[2] = K.id
POS[2] = vec3(s1.ort.x + 50, s1.ort.y, s1.ort.z)
pruefe(select(1, Npc.schritt(2, id)) == false, 'nur am Treffpunkt')
hin(2, s1.ort)
local ok1, m1 = Npc.schritt(2, id)
local kiste
for _, k in pairs(KISTEN[2] or {}) do if k.metadata and k.metadata.npc == id then kiste = k end end
pruefe(ok1 and kiste and kiste.metadata.weight == s1.gewicht, 'Kiste abgeholt: ' .. tostring(m1))
pruefe(select(1, Npc.schritt(2, id)) == false, 'Abliefern nicht am Abholort')
local vorher = konto(K)
hin(2, s2.ort)
local ok2, m2 = Npc.schritt(2, id)
local preis = NPC_DB[id].preis
pruefe(ok2 and NPC_DB[id].status == 'erledigt' and NPC_DB[id].bezahlt == preis, 'Abgeliefert und bezahlt: ' .. tostring(m2))
pruefe(konto(K) == vorher + preis - Finanzen.steuerVon(preis), 'Firmenkonto + Preis − USt.')
pruefe(not (KISTEN[2] or {})[kiste.slot], 'Kiste ist weg')
pruefe(Ruf.wert(K) == 52 and K.ruf == 52, 'pünktlich: Ruf +2')
local topf = 0
for _, v in pairs(TOPF) do topf = topf + v end
pruefe(topf == preis, 'Wochentopf gebucht')

-- verspätet: 60 %
id = Npc.erzeugen(K, 'fracht')
rufe(1, 'npc.annehmen', K.id, { id = id, cid = 'CID2' })
NPC_DB[id].bis = os.time() - 60
hin(2, schritte(id)[1].ort) Npc.schritt(2, id)
hin(2, schritte(id)[2].ort) Npc.schritt(2, id)
pruefe(NPC_DB[id].status == 'erledigt' and NPC_DB[id].bezahlt == math.floor(NPC_DB[id].preis * 0.6) and Ruf.wert(K) == 52, 'verspätet: 60 %, Ruf unverändert')

-- abbrechen, ablaufen, scheitern
id = Npc.erzeugen(K, 'fracht')
rufe(1, 'npc.annehmen', K.id, { id = id, cid = 'CID2' })
hin(2, schritte(id)[1].ort) Npc.schritt(2, id)
a = rufe(2, 'npc.abbrechen', K.id, { id = id })
local kisteDa = false
for _, k in pairs(KISTEN[2] or {}) do if k.metadata and k.metadata.npc == id then kisteDa = true end end
pruefe(a.ok and NPC_DB[id].status == 'abgebrochen' and Ruf.wert(K) == 49 and not kisteDa, 'Abbruch: Ruf −3, Kiste weg')
local offen = Npc.erzeugen(K, 'fracht')
NPC_DB[offen].bis = os.time() - 1
local weg = Npc.erzeugen(K, 'fracht')
rufe(1, 'npc.annehmen', K.id, { id = weg, cid = 'CID2' })
NPC_DB[weg].bis = os.time() - NPC_DB[weg].frist * 60 - 10
Npc.ablauf()
pruefe(NPC_DB[offen].status == 'abgelaufen' and NPC_DB[weg].status == 'gescheitert' and Ruf.wert(K) == 44, 'Ablauf: Angebot verfällt, Auftrag scheitert (Ruf −5)')

-- Tageslimit (angenommene Aufträge) und Wochentopf
local n = Npc.heute(K)
for _ = n + 1, Config.NPC.proFirmaTag.anzahl do local x = Npc.erzeugen(K, 'fracht') rufe(1, 'npc.annehmen', K.id, { id = x, cid = 'CID1' }) end
local zuviel = Npc.erzeugen(K, 'fracht')
a = rufe(1, 'npc.annehmen', K.id, { id = zuviel })
pruefe(a.ok == false and NPC_DB[zuviel].status == 'angeboten', 'Tageslimit: keine weitere Annahme')
for k in pairs(TOPF) do TOPF[k] = Config.NPC.wochenTopf - 40 end
pruefe(Npc.erzeugen(K, 'fracht') == nil, 'Wochentopf leer: kein neues Angebot')
for k in pairs(TOPF) do TOPF[k] = 0 end
local liste = rufe(1, 'npc.liste', K.id).daten
pruefe(liste and liste.ruf == 44 and #liste.angebote >= 1 and liste.heute.anzahl == Config.NPC.proFirmaTag.anzahl, 'API: Liste mit Ruf und Tageszähler')

---------------------------------------------------------------------------
-- Kundenaufträge: Dienstleistung mit Mindestdauer, Catering mit Waren
---------------------------------------------------------------------------
spieler(3, 'CID3', 2000000) POS[3] = vec3(amt.x, amt.y, amt.z)
local _, r3 = Gruendung.gruenden(3, { branche = 'reinigung', name = 'Glanz Reinigung', sitz = 'keiner', startkapital = 5000 })
local G = F.liste[r3.id]
F.dienst[3] = G.id
id = Npc.erzeugen(G)
pruefe(id and NPC_DB[id].art == 'dienst' and NPC_DB[id].titel == 'Büroreinigung' and NPC_DB[id].preis == 460, 'Reinigung: Büroreinigung $450 × Ruffaktor 1,025 = $460')
rufe(3, 'npc.annehmen', G.id, { id = id })
local s = schritte(id)[1]
hin(3, s.ort)
local okA, dauer = Npc.arbeitStart(3, id)
pruefe(okA and dauer == 90, 'Arbeit beginnt (90 s): ' .. tostring(dauer))
pruefe(select(1, Npc.schritt(3, id)) == false, 'zu früh fertig → abgelehnt')
Npc.laufend[3].start = os.time() - 95
pruefe(select(1, Npc.schritt(3, id)) == true and NPC_DB[id].status == 'erledigt', 'nach der Dauer erledigt')

-- Catering: Imbiss braucht eine Gewerbefläche – hier dieselbe Firma vorübergehend als Imbiss (Modul gastro)
local C = G
C.branche = 'imbiss'
Lager.artikelSpeichern(C, 'burger', { vk = 10, karte = true, kategorie = 'speisen' })
id = Npc.erzeugen(C, 'catering')
pruefe(id and NPC_DB[id].art == 'catering', 'Catering-Angebot aus der Speisekarte')
rufe(3, 'npc.annehmen', C.id, { id = id })
s = schritte(id)[1]
hin(3, s.ort)
INV[3] = { burger = 1 }
pruefe(select(1, Npc.schritt(3, id)) == false and INV[3].burger == 1, 'zu wenig Burger → nichts abgegeben')
INV[3].burger = 20
pruefe(select(1, Npc.schritt(3, id)) == true and INV[3].burger == 20 - s.items[1].menge, 'Burger übergeben')
C.branche = 'reinigung'

---------------------------------------------------------------------------
-- Kredite: Firma
---------------------------------------------------------------------------
Finanzen.buchen({ firma = K, richtung = 'ein', betrag = 44000, steuer = 4000, kategorie = 'verkauf', zweck = 'Umsatz' })
local rahmen = Kredite.rahmen('firma', K.id)
pruefe(rahmen > 20000 and rahmen % 100 == 0, 'Kreditrahmen aus den Einnahmen: ' .. tostring(rahmen))
POS[1] = vec3(amt.x, amt.y, amt.z)
pruefe(rufe(2, 'kredite.beantragen', K.id, { betrag = 20000, wochen = 4 }).ok == false, 'ohne Recht kein Antrag')
local staatVorher, kontoVorher = KONTEN.staat, konto(K)
a = rufe(1, 'kredite.beantragen', K.id, { betrag = 20000, wochen = 4, zweck = 'Lieferwagen' })
local kid
for i, x in pairs(KREDITE_DB) do if x.schuldner == tostring(K.id) then kid = i end end
local kr = KREDITE_DB[kid]
pruefe(a.ok and kr.status == 'aktiv' and kr.rate == 5300 and kr.rest == 21200, 'Kredit bewilligt: Rate 5.300, gesamt 21.200: ' .. tostring(a.meldung))
pruefe(konto(K) == kontoVorher + 20000 and KONTEN.staat == staatVorher - 20000, 'Geld von der Staatskasse aufs Firmenkonto')
pruefe(rufe(1, 'kredite.beantragen', K.id, { betrag = 5000, wochen = 2 }).ok == false, 'nur ein Kredit gleichzeitig')
kr.faellig = os.time() - 1
staatVorher = KONTEN.staat
Kredite.faellige()
pruefe(kr.rest == 15900 and kr.gezahlt == 5300 and kr.mahnstufe == 0 and KONTEN.staat == staatVorher + 5300, 'Rate eingezogen, an die Staatskasse')
local tilgung, zinsen = 0, 0
for _, b in pairs(BUCHUNGEN) do
    if b.firma == K.id and b.kategorie == 'kredit' and b.richtung == 'aus' then tilgung = tilgung + b.betrag end
    if b.firma == K.id and b.kategorie == 'zinsen' then zinsen = zinsen + b.betrag end
end
pruefe(tilgung + zinsen == 5300 and zinsen == 300, 'Journal: Tilgung und Zins getrennt')
-- Verzug → Inkasso → Insolvenz
KONTEN['firma_' .. K.id] = 0
for stufe = 1, 4 do
    kr.faellig = os.time() - 1
    if stufe == 3 then KONTEN['firma_' .. K.id] = 1000 end
    Kredite.faellige()
    if stufe == 1 then pruefe(kr.mahnstufe == 1 and kr.rest == 15900 + math.ceil(15900 * 0.02), 'Mahnstufe 1 mit Verzugszins') end
    if stufe == 3 then pruefe(kr.status == 'inkasso' and KONTEN['firma_' .. K.id] == 0, 'Inkasso: Konto gepfändet') end
end
kr.faellig = os.time() - 1
Kredite.faellige()
pruefe(kr.status == 'abgeschrieben' and F.liste[K.id] == nil, 'Mahnstufe 5: Insolvenz, Restschuld abgeschrieben')
-- Zahlungsausfall der eigenen Firma sperrt auch den Privatkredit des Inhabers
local ortB = Config.Kredite.banken[1]
POS[1] = vec3(ortB.x, ortB.y, ortB.z)
ZEIT_MS = (ZEIT_MS or 100000) + 1500
local pkI = CALLBACKS['ds_firmen:server:privatkredit'](1, 'daten', {})
pruefe(pkI.ok and pkI.rahmen == 0 and tostring(pkI.grund):find('Zahlungsausfall'), 'Inhaber nach Firmenausfall: kein Privatkredit – ' .. tostring(pkI.grund))

---------------------------------------------------------------------------
-- Kredite: Person (Bankschalter)
---------------------------------------------------------------------------
local kunde = spieler(4, 'CID4', 1000)
local bankOrt = Config.Kredite.banken[1]
POS[4] = vec3(bankOrt.x, bankOrt.y, bankOrt.z)
local pkRoh = CALLBACKS['ds_firmen:server:privatkredit']
-- Bankschalter ist gedrosselt (1 Aufruf je Sekunde): Zeit weiterdrehen
local function pk(...) ZEIT_MS = (ZEIT_MS or 100000) + 1500 return pkRoh(...) end
local d = pk(4, 'daten', {})
pruefe(d.ok and d.rahmen == 0, 'arbeitslos: kein Kredit')
kunde.PlayerData.job = { name = 'police', onduty = false, grade = { level = 0 } }
d = pk(4, 'daten', {})
pruefe(d.rahmen == 7000, 'Rahmen 5.000 + 2 × Bankguthaben')
POS[4] = vec3(0, 0, 0)
pruefe(pk(4, 'beantragen', { betrag = 3000, wochen = 2 }).ok == false, 'nur am Bankschalter')
POS[4] = vec3(bankOrt.x, bankOrt.y, bankOrt.z)
local alteGrenze = Config.Kredite.freigabeAb
Config.Kredite.freigabeAb = 2000
local b = pk(4, 'beantragen', { betrag = 3000, wochen = 2 })
local pid
for i, x in pairs(KREDITE_DB) do if x.schuldner == 'CID4' then pid = i end end
pruefe(b.ok and KREDITE_DB[pid].status == 'pruefung' and kunde.PlayerData.money.bank == 1000, 'über der Grenze: Prüfung, noch kein Geld')
Config.Kredite.freigabeAb = alteGrenze
pruefe(Kredite.auszahlen(pid, 'Team') and kunde.PlayerData.money.bank == 4000, 'Team bewilligt → Auszahlung aufs Bankkonto')
KREDITE_DB[pid].faellig = os.time() - 1
Kredite.faellige()
pruefe(KREDITE_DB[pid].rest == 3090 - 1545 and kunde.PlayerData.money.bank == 4000 - 1545, 'Rate vom Bankkonto (auch per Bürger-ID)')
b = pk(4, 'tilgen', { id = pid })
pruefe(b.ok and KREDITE_DB[pid].status == 'getilgt' and kunde.PlayerData.money.bank == 4000 - 3090, 'Sondertilgung')

---------------------------------------------------------------------------
-- Anteile
---------------------------------------------------------------------------
spieler(5, 'CID5', 2000000) POS[5] = vec3(amt.x, amt.y, amt.z)
local _, r5 = Gruendung.gruenden(5, { branche = 'it', name = 'Byte Werk', sitz = 'keiner', startkapital = 20000 })
local A = F.liste[r5.id]
A.daten.bcBis = os.time() + 3600
local investor = spieler(6, 'CID6', 100000)
POS[6] = vec3(amt.x + 1, amt.y, amt.z)
local kontoA = konto(A)
a = rufe(5, 'anteile.umwandeln', A.id)
pruefe(a.ok and A.rechtsform == 'ag' and Anteile.von(A, 'CID5') == 100 and konto(A) == kontoA - 2500, 'Umwandlung: 100 Anteile beim Inhaber, Gebühr')
pruefe(Gruendung.verkaufenAn(5, A, 6, 1000) == false, 'AG: kein Firmenverkauf am Stück')
local bank5 = SPIELER[5].PlayerData.money.bank
a = rufe(5, 'anteile.verkaufen', A.id, { ziel = 6, anzahl = 30, preis = 15000 })
pruefe(a.ok and Anteile.von(A, 'CID6') == 30 and Anteile.von(A, 'CID5') == 70 and investor.PlayerData.money.bank == 85000 and SPIELER[5].PlayerData.money.bank == bank5 + 15000,
    '30 Anteile verkauft, Geld bewegt: ' .. tostring(a.meldung))
pruefe(A.inhaber == 'CID5', 'Mehrheit bleibt beim Gründer')
pruefe(rufe(5, 'anteile.verkaufen', A.id, { ziel = 6, anzahl = 80, preis = 1 }).ok == false, 'nicht mehr verkaufen als man hat')
-- Depot (ohne Mitgliedschaft) → Mehrheit wechselt
local dep = CALLBACKS['ds_firmen:server:depot'](6)
pruefe(#dep == 1 and dep[1].anteile == 30, 'Depot zeigt die Anteile')
local okV = CALLBACKS['ds_firmen:server:anteilVerkaufen'](5, A.id, 6, 25, 20000)
pruefe(okV and A.inhaber == 'CID6' and F.mitglieder[A.id].CID5 ~= nil, 'Mehrheit (55) → Investor ist Inhaber, Gründer bleibt mit höchster Rolle')
local kontoVor = konto(A)
pruefe(select(1, Anteile.ausschuetten(5, A, 1000)) == false, 'nur der Inhaber schüttet aus')
local b5, b6 = SPIELER[5].PlayerData.money.bank, investor.PlayerData.money.bank
local okA2 = Anteile.ausschuetten(6, A, 1050)
pruefe(okA2 and konto(A) == kontoVor - 1000 and investor.PlayerData.money.bank == b6 + 550 and SPIELER[5].PlayerData.money.bank == b5 + 450, 'Ausschüttung anteilig (auf 100er abgerundet)')
-- Auflösung: Rest an alle Anteilseigner
local rest = konto(A)
b5, b6 = SPIELER[5].PlayerData.money.bank, investor.PlayerData.money.bank
F.aufloesen(A, 'Test', true)
pruefe(investor.PlayerData.money.bank == b6 + math.floor(rest * 0.55) and SPIELER[5].PlayerData.money.bank == b5 + math.floor(rest * 0.45), 'Auflösung: Restguthaben nach Anteilen')
local reste = 0
for _, x in pairs(ANTEILE_DB) do if x.firma == A.id then reste = reste + 1 end end
pruefe(reste == 0 and Anteile.cache[A.id] == nil, 'Register gelöscht')

return ok, nicht, meldungen
