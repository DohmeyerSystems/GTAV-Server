-- Tests Phase 5: Filialen, Artikelstamm, Lagerjournal/Entnahmerecht, Inventur, Bestellungen zwischen Firmen, Fuhrpark
local ok, nicht, meldungen = 0, 0, {}
local function pruefe(bed, text) if bed then ok = ok + 1 else nicht = nicht + 1 meldungen[#meldungen + 1] = text end end
local F = Firmen
F.geladen = true
local amt = Standorte.gewerbeamtOrt()
local api = CALLBACKS['ds_firmen:server:api']
local function rufe(src, aktion, firma, daten) ZEIT_MS = (ZEIT_MS or 100000) + 5000 return api(src, aktion, firma, daten or {}) end
local function konto(f) return KONTEN['firma_' .. f.id] end
local function punkte(x) local p = { x = x, y = 0, z = 0 } return { theke = p, lager = p, buero = p, station = p } end
for i = 1, 4 do F.standorte[900 + i] = { id = 900 + i, name = 'Imbiss ' .. i, typ = 'imbiss', preis = 20000, pacht = 500, punkte = punkte(i * 1000) } end
F.standorte[910] = { id = 910, name = 'Brauhaus', typ = 'brauerei', preis = 30000, pacht = 600, punkte = punkte(9000) }

-- Gründung mit Gewerbefläche → Besitzer gesetzt
local p1 = spieler(1, 'CID1', 500000)
POS[1] = vec3(amt.x, amt.y, amt.z)
local g, r = Gruendung.gruenden(1, { branche = 'imbiss', name = 'Grillhaus', sitz = 'standort', standort = 901, startkapital = 100000 })
pruefe(g == true, 'Gründung Imbiss: ' .. tostring(type(r) == 'table' and r.meldung or r))
local A = F.liste[type(r) == 'table' and r.id or -1]
if not A then return 0, 1, { 'Gründung fehlgeschlagen: ' .. tostring(r) } end
A.daten.bcBis = os.time() + 3600
pruefe(F.standorte[901].besitzer == A.id and #F.standorteVon(A) == 1, 'Hauptsitz gehört der Firma')
pruefe(F.lagerId(A, F.standorte[901]) == ('firma_%d_lager'):format(A.id), 'Hauptsitz behält die alte Lager-ID')

-- Filiale kaufen (Limit 3 Flächen), Pacht summiert, eigene Lager-IDs
local a = rufe(1, 'standorte.kaufen', A.id, { standort = 902, key = 'filiale0001' })
pruefe(a.ok and F.standorte[902].besitzer == A.id and konto(A) == 80000, 'Filiale gekauft: ' .. tostring(a.meldung))
a = rufe(1, 'standorte.kaufen', A.id, { standort = 902, key = 'filiale0002' })
pruefe(a.ok == false and konto(A) == 80000, 'gleiche Fläche nicht doppelt')
pruefe(rufe(1, 'standorte.kaufen', A.id, { standort = 903, key = 'filiale0003' }).ok, 'zweite Filiale')
a = rufe(1, 'standorte.kaufen', A.id, { standort = 904, key = 'filiale0004' })
pruefe(a.ok == false, 'Limit 3 Flächen je Branche')
pruefe(rufe(1, 'standorte.kaufen', A.id, { standort = 910, key = 'filiale0005' }).ok == false, 'falscher Flächentyp')
pruefe(Standorte.pacht(A) == 1500, 'Pacht aller Flächen')
local S2 = F.standorte[902]
pruefe(F.lagerId(A, S2) == ('firma_%d_lager_902'):format(A.id) and F.shopTyp(A, S2) == ('firma_%d_902'):format(A.id), 'Filiale mit eigenen IDs')
local ff, fs = Lager.firmaVonShop(('firma_%d_902'):format(A.id))
pruefe(ff == A and fs == S2, 'Shop der Filiale erkannt')
local sf, ss, art = Lager.stashInfo(('firma_%d_regal_902'):format(A.id))
pruefe(sf == A and ss == S2 and art == 'regal', 'Regal der Filiale erkannt')
pruefe(Lager.stashInfo(('firma_%d_lager_999'):format(A.id)) == nil, 'fremde Fläche nicht erkannt')

-- Herstellung/Büro an der Filiale
POS[1] = vec3(2000, 0, 0)
pruefe(F.standortAmPunkt(1, A, 'station', 4.0) == S2, 'Arbeitsplatz der Filiale zählt')
pruefe(F.modus(1, A, false) == 'buero', 'Büro-PC der Filiale zählt')
POS[1] = vec3(amt.x, amt.y, amt.z)

-- Großhandel an die Filiale: Lager, Journal, EK
a = rufe(1, 'einkauf.grosshandel', A.id, { index = 2, gebinde = 2, standort = 902, key = 'gross00001' })
pruefe(a.ok and INV[F.lagerId(A, S2)].hackfleisch == 20, 'Großhandel liefert in die Filiale: ' .. tostring(a.meldung))
pruefe(Lager.artikel(A, 'hackfleisch').ek == 1, 'EK je Stück gespeichert')
local j = LAGERJOURNAL[#LAGERJOURNAL]
pruefe(j.item == 'hackfleisch' and j.menge == 20 and j.art == 'einkauf' and j.standort == 902, 'Lagerjournal Einkauf')
a = rufe(1, 'einkauf.grosshandel', A.id, { index = 2, gebinde = 2, standort = 902, key = 'gross00001' })
pruefe(a.ok == false and INV[F.lagerId(A, S2)].hackfleisch == 20, 'gleiche Großhandelsbestellung nicht doppelt')
KEIN_PLATZ = F.lagerId(A, S2)
local vor = konto(A)
pruefe(rufe(1, 'einkauf.grosshandel', A.id, { index = 2, gebinde = 1, standort = 902, key = 'gross00002' }).ok == false and konto(A) == vor, 'kein Platz → kein Geld weg')
KEIN_PLATZ = nil

-- Artikelstamm: Preise und Mindestbestand
a = rufe(1, 'lager.artikel', A.id, { item = 'burger', vk = 12, b2b = 8, mindest = 10 })
pruefe(a.ok and Lager.artikel(A, 'burger').vk == 12 and Lager.artikel(A, 'burger').b2b == 8, 'Artikel gespeichert')
pruefe(rufe(1, 'lager.artikel', A.id, { item = 'gibtsnicht', vk = 1 }).ok == false, 'unbekannter Artikel abgelehnt')
pruefe(#Lager.unterMindest(A) == 1, 'Burger unter Mindestbestand')
INV[F.lagerId(A, F.standorte[901])] = { burger = 6 }
INV[F.regalId(A, S2)] = { burger = 5 }
pruefe(#Lager.unterMindest(A) == 0 and Lager.gesamt(A).burger == 11, 'Mindestbestand über alle Flächen')

-- Mitarbeiter ohne Entnahmerecht: Einräumen ja, Entnehmen nein
local p2 = spieler(2, 'CID2', 0)
POS[1] = vec3(0, 0, 0) POS[2] = vec3(1, 0, 0)
Personal.einstellen(1, A, 2)
local rolle = F.rollen[A.id][F.mitglieder[A.id]['CID2'].rolle]
rolle.rechte = { 'lager.ansehen', 'lager.verwalten', 'fuhrpark.nutzen' }
local lagerS2 = F.lagerId(A, S2)
pruefe(Lager.bewegungPruefen({ source = 2, fromInventory = lagerS2, toInventory = 2, fromSlot = { name = 'hackfleisch', count = 5 }, count = 5 }) == false, 'Entnahme ohne Recht verboten')
pruefe(Lager.bewegungPruefen({ source = 2, fromInventory = 2, toInventory = lagerS2, fromSlot = { name = 'salat', count = 3 }, count = 3 }) == true, 'Einräumen erlaubt')
local n0 = #LAGERJOURNAL
Lager.bewegungVerbuchen({ source = 2, action = 'move', fromInventory = 2, toInventory = lagerS2, fromSlot = { name = 'salat', count = 3 }, count = 3 })
pruefe(#LAGERJOURNAL == n0 + 1 and LAGERJOURNAL[#LAGERJOURNAL].art == 'einlage' and LAGERJOURNAL[#LAGERJOURNAL].menge == 3, 'Einlage im Journal')
rolle.rechte[#rolle.rechte + 1] = 'lager.entnehmen'
pruefe(Lager.bewegungPruefen({ source = 2, fromInventory = lagerS2, toInventory = 2, fromSlot = { name = 'hackfleisch', count = 5 }, count = 5 }) == true, 'Entnahme mit Recht')
Lager.bewegungVerbuchen({ source = 2, action = 'swap', fromInventory = lagerS2, toInventory = 2, fromSlot = { name = 'hackfleisch', count = 5 }, toSlot = { name = 'salat', count = 2 }, count = 5 })
pruefe(LAGERJOURNAL[#LAGERJOURNAL - 1].art == 'entnahme' and LAGERJOURNAL[#LAGERJOURNAL].art == 'einlage' and LAGERJOURNAL[#LAGERJOURNAL].item == 'salat', 'Tausch: beide Richtungen')

-- Inventur: erste = Anfangsbestand, danach Differenzen
INV[lagerS2] = { hackfleisch = 15, salat = 5 }
POS[1] = vec3(amt.x, amt.y, amt.z)
a = rufe(1, 'lager.inventur', A.id, { standort = 902 })
pruefe(a.ok and a.daten.erste == true, 'erste Inventur')
local soll = {}
for _, r in ipairs(LAGERJOURNAL) do if r.firma == A.id and r.standort == 902 then soll[r.item] = (soll[r.item] or 0) + r.menge end end
pruefe(soll.hackfleisch == 15 and soll.salat == 5, 'Soll = Ist nach Anfangsbestand')
INV[lagerS2].hackfleisch = 13 -- 2 Stück fehlen
a = rufe(1, 'lager.inventur', A.id, { standort = 902 })
pruefe(a.ok and a.daten.erste == false and a.daten.abweichungen == 1, 'Inventur findet die Differenz')
local d
for _, x in ipairs(a.daten.positionen) do if x.item == 'hackfleisch' then d = x end end
pruefe(d and d.diff == -2 and d.wert == 13, 'Differenz −2, Lagerwert mit EK')
pruefe(rufe(2, 'lager.inventur', A.id, { standort = 902 }).ok == false, 'Inventur nur mit Recht')

-- Filiale zurückgeben: nur leer, Rückkauf aufs Firmenkonto
a = rufe(1, 'standorte.rueckgabe', A.id, { standort = 902, key = 'rueck00001' })
pruefe(a.ok == false, 'Rückgabe nur mit leerem Lager')
INV[lagerS2], INV[F.regalId(A, S2)] = nil, nil
vor = konto(A)
a = rufe(1, 'standorte.rueckgabe', A.id, { standort = 902, key = 'rueck00002' })
pruefe(a.ok and S2.besitzer == nil and konto(A) == vor + 10000, 'Filiale zurückgegeben, 50 % Rückkauf')
pruefe(rufe(1, 'standorte.rueckgabe', A.id, { standort = 901, key = 'rueck00003' }).ok == false, 'Hauptsitz nicht einzeln zurückgeben')
pruefe(journalSaldo(A.id) == konto(A), 'Journal stimmt nach Kauf/Rückgabe')

-- Bestellung bei anderer Firma: Brauerei B liefert Bier an A
local p3 = spieler(3, 'CID3', 500000)
POS[3] = vec3(amt.x, amt.y, amt.z)
local _, r3 = Gruendung.gruenden(3, { branche = 'brauerei', name = 'Brauhaus Vinewood', sitz = 'standort', standort = 910, startkapital = 1000 })
local B = F.liste[r3.id]
B.daten.bcBis = os.time() + 3600
local lagerB = F.lagerId(B, F.standorte[910])
INV[lagerB] = { beer = 100 }
rufe(3, 'lager.artikel', B.id, { item = 'beer', vk = 0, b2b = 3 })
local liste = rufe(1, 'einkauf.lieferanten', A.id, { q = 'beer' })
pruefe(liste.ok and #liste.daten == 1 and liste.daten[1].preis == 3 and liste.daten[1].lager == 100, 'Lieferanten-Katalog')
a = rufe(1, 'einkauf.bestellen', A.id, { lieferant = B.id, standort = 901, positionen = { { item = 'beer', menge = 40 } } })
pruefe(a.ok, 'Bestellung angelegt: ' .. tostring(a.meldung))
pruefe(rufe(1, 'einkauf.bestellen', A.id, { lieferant = B.id, standort = 901, positionen = { { item = 'whiskey', menge = 1 } } }).ok == false, 'nur angebotene Artikel')
local bid
for id, x in pairs(BESTELLUNGEN) do if x.kaeufer == A.id then bid = id end end
pruefe(BESTELLUNGEN[bid].summe == 120, 'Summe vom Lieferantenpreis')
pruefe(rufe(1, 'bestellungen.liefern', A.id, { id = bid }).ok == false, 'Käufer kann nicht selbst liefern')
INV[lagerB].beer = 10
a = rufe(3, 'bestellungen.liefern', B.id, { id = bid })
pruefe(a.ok == false and INV[lagerB].beer == 10 and BESTELLUNGEN[bid].status == 'offen', 'zu wenig Bestand → nichts passiert')
INV[lagerB].beer = 100
pruefe(rufe(3, 'bestellungen.annehmen', B.id, { id = bid }).ok and BESTELLUNGEN[bid].status == 'angenommen', 'angenommen')
pruefe(rufe(1, 'einkauf.stornieren', A.id, { id = bid }).ok == false, 'angenommene Bestellung nicht mehr stornierbar')
local lagerA = F.lagerId(A, F.standorte[901])
a = rufe(3, 'bestellungen.liefern', B.id, { id = bid })
pruefe(a.ok and INV[lagerB].beer == 60 and INV[lagerA].beer == 40 and BESTELLUNGEN[bid].status == 'geliefert', 'geliefert: ' .. tostring(a.meldung))
local bill = RECHNUNGEN[BESTELLUNGEN[bid].rechnung]
pruefe(bill and bill.empfaenger == 'firma:' .. A.id and bill.betrag == 120 and bill.firma == B.id, 'Rechnung an den Käufer')
pruefe(Lager.artikel(A, 'beer').ek == 3, 'EK beim Käufer')
pruefe(rufe(3, 'bestellungen.liefern', B.id, { id = bid }).ok == false and INV[lagerA].beer == 40, 'nicht doppelt liefern')
local aVor, bVor = konto(A), konto(B)
pruefe(rufe(1, 'rechnungen.bezahlen', A.id, { id = bill.id }).ok and konto(A) == aVor - 120 and konto(B) == bVor + 108, 'Rechnung bezahlt (10 % USt.)')

-- Fuhrpark: Einbringen, Zuweisen, Schlüssel beim Ausparken, Limit beim Kauf
FAHRZEUGE[77] = { id = 77, citizenid = 'CID2', modelName = 'speedo', props = { plate = 'AB 123' } }
POS[2] = vec3(amt.x, amt.y, amt.z)
a = rufe(2, 'fuhrpark.einbringen', A.id, { fahrzeug = 77 })
pruefe(a.ok and FAHRZEUGE[77].citizenid == 'CID1' and Fuhrpark.liste[77].firma == A.id, 'eingebracht, Halter = Inhaber')
pruefe(rufe(2, 'fuhrpark.einbringen', A.id, { fahrzeug = 77 }).ok == false, 'nicht doppelt')
FAHRZEUGE[78] = { id = 78, citizenid = 'CID9', modelName = 'speedo', props = { plate = 'XY 1' } }
pruefe(rufe(2, 'fuhrpark.einbringen', A.id, { fahrzeug = 78 }).ok == false, 'fremdes Fahrzeug nicht einbringen')
ENTITY[5000] = { state = { vehicleid = 77 }, pos = vec3(amt.x + 2, amt.y, amt.z) }
EVENT_HANDLERS['qbx_garages:server:vehicleSpawned'](5000)
pruefe(TEMPKEYS[2] and TEMPKEYS[2]['AB 123'], 'Schlüssel beim Ausparken')
pruefe(rufe(2, 'fuhrpark.zuweisen', A.id, { fahrzeug = 77, cid = 'CID1' }).ok == false, 'zuweisen nur mit Recht')
pruefe(rufe(1, 'fuhrpark.zuweisen', A.id, { fahrzeug = 77, cid = 'CID1' }).ok, 'Inhaber weist zu')
TEMPKEYS[2] = nil
EVENT_HANDLERS['qbx_garages:server:vehicleSpawned'](5000)
pruefe(not TEMPKEYS[2], 'zugewiesenes Fahrzeug: kein Schlüssel für andere')
pruefe(rufe(2, 'fuhrpark.schluessel', A.id, { fahrzeug = 77 }).ok == false, 'Schlüsselkasten respektiert Zuweisung')
rolle.rechte[#rolle.rechte + 1] = 'fuhrpark.verwalten'
rolle.limit = 1000
local kok, kerr = Fuhrpark.kaufBezahlen(2, A.id, 5000, 'Speedo', nil)
pruefe(kok == false and kerr and kerr:find('Tageslimit'), 'Fahrzeugkauf über Tageslimit abgelehnt: ' .. tostring(kerr))
vor = konto(A)
local kok2, _, buchung, halter = Fuhrpark.kaufBezahlen(1, A.id, 5000, 'Speedo', nil)
pruefe(kok2 and halter == 'CID1' and konto(A) == vor - 5000, 'Inhaber kauft auf Firma')
Fuhrpark.kaufErstatten(A.id, buchung, 5000)
pruefe(konto(A) == vor, 'Erstattung bei fehlgeschlagener Auslieferung')

-- Auflösen: Flächen frei, Fuhrpark leer
F.aufloesen(A, 'Test', true, 1)
pruefe(F.standorte[901].besitzer == nil and F.standorte[903].besitzer == nil, 'alle Flächen frei')
pruefe(Fuhrpark.liste[77] == nil and FZ[77] == nil, 'Fuhrpark aufgelöst')
pruefe(Standorte.frei(F.standorte[903]), 'Filiale wieder kaufbar')

return ok, nicht, meldungen
