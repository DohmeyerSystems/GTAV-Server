-- Tests: Journal (Idempotenz, Fehler, Rückbuchung), Ein-/Auszahlung mit Tageslimit, Überweisung, Aufträge, Rechnungen (Ausgang/Eingang)
local ok, nicht, meldungen = 0, 0, {}
local function pruefe(bed, text) if bed then ok = ok + 1 else nicht = nicht + 1 meldungen[#meldungen + 1] = text end end
local F = Firmen
F.geladen = true
local amt = Standorte.gewerbeamtOrt()
local api = CALLBACKS['ds_firmen:server:api']
local function rufe(src, aktion, firma, daten) ZEIT_MS = (ZEIT_MS or 100000) + 5000 return api(src, aktion, firma, daten or {}) end
local function konto(f) return KONTEN['firma_' .. f.id] end

-- zwei Firmen (Business-Center, Pass gültig = Büro)
local p1 = spieler(1, 'CID1', 50000)
local p2 = spieler(2, 'CID2', 50000)
POS[1] = vec3(amt.x, amt.y, amt.z) POS[2] = vec3(amt.x, amt.y, amt.z)
local _, r1 = Gruendung.gruenden(1, { branche = 'kurier', name = 'Kraft Express', sitz = 'keiner', startkapital = 5000 })
local _, r2 = Gruendung.gruenden(2, { branche = 'werbung', name = 'Berger Media', sitz = 'keiner', startkapital = 1000 })
local A, B = F.liste[r1.id], F.liste[r2.id]
A.daten.bcBis = os.time() + 3600
B.daten.bcBis = os.time() + 3600
pruefe(konto(A) == 5000 and journalSaldo(A.id) == 5000, 'Startkapital im Journal')

-- Verkauf: 10 % USt an den Staat, Journal netto
local staatVorher = KONTEN.staat
Finanzen.einnahme(A, 100, 'Test', 'Kunde')
pruefe(konto(A) == 5090 and KONTEN.staat == staatVorher + 10 and journalSaldo(A.id) == 5090, 'Verkauf mit Umsatzsteuer')

-- Idempotenz: gleicher Schlüssel → keine zweite Buchung
local o1 = Finanzen.buchen({ firma = A, richtung = 'aus', betrag = 50, kategorie = 'gebuehr', schluessel = 'test:1' })
local o2, e2 = Finanzen.buchen({ firma = A, richtung = 'aus', betrag = 50, kategorie = 'gebuehr', schluessel = 'test:1' })
pruefe(o1 == true and o2 == false and e2 == 'DOPPELT' and konto(A) == 5040, 'Schlüssel verhindert Doppelbuchung')
-- zu wenig Guthaben → fehlgeschlagen, nichts bewegt
local o3 = Finanzen.abbuchen(A, 999999, 'X', 'zu viel', 'Y', 'gebuehr')
pruefe(o3 == false and konto(A) == 5040 and journalSaldo(A.id) == 5040, 'Abbuchung über Guthaben abgelehnt')
-- unbekannte Kategorie
pruefe(Finanzen.buchen({ firma = A, richtung = 'aus', betrag = 1, kategorie = 'quatsch' }) == false, 'unbekannte Kategorie abgelehnt')

-- Umbuchung: Gutschrift scheitert → Rückbuchung beim Absender
KONTEN['firma_' .. B.id] = nil
BANK_KAPUTT = true
local u = Finanzen.umbuchen({ von = A, nach = B, betrag = 300, kategorie = 'ueberweisung', schluessel = 'test:u1' })
BANK_KAPUTT = false
KONTEN['firma_' .. B.id] = 1000
pruefe(u == false and konto(A) == 5040 and journalSaldo(A.id) == 5040, 'Umbuchung mit Fehler zurückgebucht')

-- Einzahlen über die API: Schlüssel Pflicht, kein doppeltes Abziehen
local a = rufe(1, 'finanzen.einzahlen', A.id, { betrag = 1000 })
pruefe(a.ok == false and a.fehler == 'UNGUELTIG', 'Einzahlung ohne Schlüssel abgelehnt')
local bankVorher = p1.PlayerData.money.bank
a = rufe(1, 'finanzen.einzahlen', A.id, { betrag = 1000, key = 'abcdefgh1' })
pruefe(a.ok and konto(A) == 6040 and p1.PlayerData.money.bank == bankVorher - 1000, 'Einzahlung')
a = rufe(1, 'finanzen.einzahlen', A.id, { betrag = 1000, key = 'abcdefgh1' })
pruefe(a.ok == false and p1.PlayerData.money.bank == bankVorher - 1000 and konto(A) == 6040, 'gleiche Einzahlung nicht doppelt')

-- Mitarbeiter mit Auszahlungsrecht und Tageslimit 100
local p3 = spieler(3, 'CID3', 0)
POS[1] = vec3(0, 0, 0) POS[3] = vec3(1, 0, 0)
Personal.einstellen(1, A, 3)
local rolle = Personal.rollenListe(A)[1]
rolle.rechte = { 'finanzen.auszahlen', 'finanzen.ansehen', 'auftraege.bearbeiten', 'rechnungen.erstellen', 'kunden.ansehen' }
rolle.limit = 100
POS[1] = vec3(amt.x, amt.y, amt.z) POS[3] = vec3(amt.x, amt.y, amt.z)
a = rufe(3, 'finanzen.auszahlen', A.id, { betrag = 150, key = 'auszahl001' })
pruefe(a.ok == false and konto(A) == 6040, 'über Tageslimit abgelehnt: ' .. tostring(a.meldung))
a = rufe(3, 'finanzen.auszahlen', A.id, { betrag = 80, key = 'auszahl002' })
pruefe(a.ok and konto(A) == 5960 and p3.PlayerData.money.bank == 80, 'Auszahlung im Limit')
a = rufe(3, 'finanzen.auszahlen', A.id, { betrag = 30, key = 'auszahl003' })
pruefe(a.ok == false, 'Limit zählt den ganzen Tag')
a = rufe(3, 'finanzen.einzahlen', A.id, { betrag = 10, key = 'einzahl004' })
pruefe(a.ok == false and a.fehler == 'KEIN_RECHT', 'ohne Recht keine Einzahlung')
-- Tablet (kein Büro): Finanzen gesperrt
POS[3] = vec3(9999, 0, 0)
a = rufe(3, 'finanzen.journal', A.id, {})
pruefe(a.ok == false and a.fehler == 'NUR_BUERO', 'Journal nur am Büro-PC')
POS[3] = vec3(amt.x, amt.y, amt.z)

-- Kontakte: Person (stimmt zu) und Firma; Überweisung an die Person
POS[1] = vec3(0, 0, 0) POS[2] = vec3(1, 0, 0)
local p4 = spieler(4, 'CID4', 0) POS[4] = vec3(1, 1, 0)
a = rufe(1, 'kontakte.person', A.id, { ziel = 4 })
pruefe(a.ok, 'Kontakt Person: ' .. tostring(a.meldung))
a = rufe(1, 'kontakte.firma', A.id, { firma = B.id })
pruefe(a.ok, 'Kontakt Firma')
local kPerson, kFirma
for _, k in pairs(KONTAKTE) do if k.firma == A.id then if k.typ == 'person' then kPerson = k else kFirma = k end end end
POS[1] = vec3(amt.x, amt.y, amt.z)
a = rufe(1, 'finanzen.ueberweisen', A.id, { kontakt = kPerson.id, betrag = 200, zweck = 'Vorschuss', key = 'ueberw0001' })
pruefe(a.ok and p4.PlayerData.money.bank == 200 and konto(A) == 5760, 'Überweisung an Person')
a = rufe(1, 'finanzen.ueberweisen', A.id, { kontakt = 9999, betrag = 200, key = 'ueberw0002' })
pruefe(a.ok == false, 'Überweisung nur an Kontakte')

-- Auftrag: anlegen, zuweisen, Status, Abschluss, Rechnung, Zahlung durch die Person
a = rufe(1, 'auftraege.speichern', A.id, { kontakt = kPerson.id, titel = 'Paket nach Paleto', positionen = { { text = 'Expresslieferung', menge = 2, preis = 250 } } })
pruefe(a.ok, 'Auftrag angelegt: ' .. tostring(a.meldung))
local auf
for _, x in pairs(AUFTRAEGE) do auf = x end
pruefe(auf.summe == 500, 'Auftragssumme vom Server')
pruefe(rufe(3, 'auftraege.status', A.id, { id = auf.id, status = 'in_arbeit' }).ok == false, 'fremder Auftrag ohne Zuweisung gesperrt')
pruefe(rufe(1, 'auftraege.zuweisen', A.id, { id = auf.id, cid = 'CID3' }).ok, 'zuweisen')
pruefe(rufe(3, 'auftraege.status', A.id, { id = auf.id, status = 'in_arbeit' }).ok, 'eigener Auftrag: in Arbeit')
pruefe(rufe(3, 'auftraege.status', A.id, { id = auf.id, status = 'bezahlt' }).ok == false, 'bezahlt nicht per Knopf')
pruefe(rufe(3, 'auftraege.status', A.id, { id = auf.id, status = 'abnahme' }).ok, 'zur Abnahme')
pruefe(rufe(3, 'auftraege.status', A.id, { id = auf.id, status = 'abgeschlossen' }).ok == false, 'Abschluss ohne Recht verboten')
pruefe(rufe(3, 'rechnungen.erstellen', A.id, { auftrag = auf.id }).ok == false, 'Rechnung erst nach Abschluss')
pruefe(rufe(1, 'auftraege.status', A.id, { id = auf.id, status = 'abgeschlossen' }).ok, 'Inhaber schließt ab')
a = rufe(3, 'rechnungen.erstellen', A.id, { auftrag = auf.id })
pruefe(a.ok and auf.status == 'abgerechnet', 'Rechnung zum Auftrag: ' .. tostring(a.meldung))
local bill
for _, b in pairs(RECHNUNGEN) do bill = b end
pruefe(bill.betrag == 500 and bill.job == 'firma_' .. A.id and bill.empfaenger == 'CID4' and bill.auftrag == auf.id, 'Rechnungsdaten')
pruefe(rufe(3, 'rechnungen.erstellen', A.id, { auftrag = auf.id }).ok == false, 'keine zweite Rechnung zum Auftrag')
-- Zahlung (ds_billing ruft RechnungBezahlt): +450 netto, 50 USt, Auftrag bezahlt; zweiter Aufruf bucht nicht doppelt
local vorher = konto(A)
pruefe(Rechnungen.bezahlt(bill, 'Kunde Vier') == true and konto(A) == vorher + 450 and auf.status == 'bezahlt', 'Zahlungseingang verbucht')
pruefe(Rechnungen.bezahlt(bill, 'Kunde Vier') == true and konto(A) == vorher + 450, 'Zahlungseingang nicht doppelt')

-- Storno setzt den Auftrag zurück
a = rufe(1, 'auftraege.speichern', A.id, { kontakt = kPerson.id, titel = 'Zweiter Auftrag', positionen = { { text = 'Kurierfahrt', menge = 1, preis = 100 } } })
local auf2
for _, x in pairs(AUFTRAEGE) do if x.titel == 'Zweiter Auftrag' then auf2 = x end end
auf2.status = 'abgeschlossen'
rufe(1, 'rechnungen.erstellen', A.id, { auftrag = auf2.id })
pruefe(auf2.status == 'abgerechnet', 'zweiter Auftrag abgerechnet')
pruefe(rufe(1, 'rechnungen.stornieren', A.id, { id = auf2.rechnung }).ok and auf2.status == 'abgeschlossen', 'Storno → Auftrag wieder abgeschlossen')

-- Firma → Firma: A stellt B eine Rechnung, B bezahlt (Eingang), Journal beider Seiten stimmt
a = rufe(1, 'rechnungen.erstellen', A.id, { kontakt = kFirma.id, grund = 'Flyer verteilen', positionen = { { text = 'Verteilung', menge = 1, preis = 400 } } })
pruefe(a.ok, 'Rechnung an Firma: ' .. tostring(a.meldung))
local billB
for _, b in pairs(RECHNUNGEN) do if b.empfaenger == 'firma:' .. B.id then billB = b end end
local aVor, bVor = konto(A), konto(B)
POS[2] = vec3(amt.x, amt.y, amt.z)
a = rufe(2, 'rechnungen.bezahlen', B.id, { id = billB.id })
pruefe(a.ok and konto(B) == bVor - 400 and konto(A) == aVor + 360 and billB.status == 'bezahlt', 'Eingangsrechnung bezahlt: ' .. tostring(a.meldung))
a = rufe(2, 'rechnungen.bezahlen', B.id, { id = billB.id })
pruefe(a.ok == false and konto(B) == bVor - 400, 'Eingangsrechnung nicht doppelt')
pruefe(rufe(1, 'rechnungen.bezahlen', A.id, { id = billB.id }).ok == false, 'fremde Eingangsrechnung nicht bezahlbar')

-- Abgleich: Journal = Kontostand (keine Bewegung außerhalb)
pruefe(journalSaldo(A.id) == konto(A), ('Journal A stimmt (%d / %d)'):format(journalSaldo(A.id), konto(A)))
pruefe(journalSaldo(B.id) == konto(B), ('Journal B stimmt (%d / %d)'):format(journalSaldo(B.id), konto(B)))
local d = rufe(1, 'finanzen.daten', A.id, {})
pruefe(d.ok and d.daten.ausserhalb == 0 and d.daten.limitFrei == -1, 'Finanzdaten: nichts außerhalb, Inhaber ohne Limit')

-- Eröffnung: Firma ohne Journal bekommt einmalig den aktuellen Kontostand
Finanzen.journalDa[B.id] = nil
local n = 0 for _ in pairs(BUCHUNGEN) do n = n + 1 end
Finanzen.eroeffnen(B, { [B.id] = true })
local n2 = 0 for _ in pairs(BUCHUNGEN) do n2 = n2 + 1 end
pruefe(n2 == n, 'keine Eröffnung, wenn schon Buchungen da sind')

return ok, nicht, meldungen
