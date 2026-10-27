-- Tests Phase 6a: Restaurant (Speisekarte, Bons, Küche, Servieren, Abrechnen) und Logistik (Fracht mit Kiste, Aufbrechen)
local ok, nicht, meldungen = 0, 0, {}
local function pruefe(bed, text) if bed then ok = ok + 1 else nicht = nicht + 1 meldungen[#meldungen + 1] = text end end
local F = Firmen
F.geladen = true
local amt = Standorte.gewerbeamtOrt()
local api = CALLBACKS['ds_firmen:server:api']
local function rufe(src, aktion, firma, daten) ZEIT_MS = (ZEIT_MS or 100000) + 5000 return api(src, aktion, firma, daten or {}) end
local function konto(f) return KONTEN['firma_' .. f.id] end
local function punkte(x) local p = { x = x, y = 0, z = 0 } return { theke = p, lager = p, buero = p, station = p } end
F.standorte[801] = { id = 801, name = 'Imbiss Strand', typ = 'imbiss', preis = 0, pacht = 0, punkte = punkte(1000) }
F.standorte[802] = { id = 802, name = 'Brauhaus', typ = 'brauerei', preis = 0, pacht = 0, punkte = punkte(5000) }
F.standorte[803] = { id = 803, name = 'Spedition Hof', typ = 'dienstleister', preis = 0, pacht = 0, punkte = punkte(9000) }

-- Restaurant gründen, Kellner und Koch einstellen
spieler(1, 'CID1', 500000) POS[1] = vec3(amt.x, amt.y, amt.z)
local _, r = Gruendung.gruenden(1, { branche = 'imbiss', name = 'Strandgrill', sitz = 'standort', standort = 801, startkapital = 10000 })
local R = F.liste[type(r) == 'table' and r.id or -1]
if not R then return 0, 1, { 'Gründung fehlgeschlagen: ' .. tostring(r) } end
R.daten.bcBis = os.time() + 3600
pruefe(F.hatModul(R, 'gastro') and not F.hatModul(R, 'logistik'), 'Modul gastro für Imbiss')
local kellner, koch, gast = spieler(2, 'CID2', 0), spieler(3, 'CID3', 0), spieler(4, 'CID4', 1000)
POS[1], POS[2], POS[3], POS[4] = vec3(1000, 0, 0), vec3(1001, 0, 0), vec3(1002, 0, 0), vec3(1001, 1, 0)
Personal.einstellen(1, R, 2) Personal.einstellen(1, R, 3)
pruefe(F.darf(2, R, 'gastro.bedienen') and F.darf(3, R, 'gastro.kueche'), 'Vorlage gibt Gastro-Rechte')

-- Speisekarte über den Artikelstamm
POS[1] = vec3(amt.x, amt.y, amt.z)
local a = rufe(1, 'lager.artikel', R.id, { item = 'burger', vk = 12, karte = true, kategorie = 'speisen' })
pruefe(a.ok and Lager.artikel(R, 'burger').karte == true, 'Burger auf der Karte: ' .. tostring(a.meldung))
rufe(1, 'lager.artikel', R.id, { item = 'ecola', vk = 4, karte = true, kategorie = 'getraenke' })
pruefe(rufe(1, 'lager.artikel', R.id, { item = 'pommes', vk = 0, karte = true }).ok == false, 'Karte nur mit Preis')
pruefe(#Gastro.karte(R) == 2 and Gastro.karte(R)[1].item == 'burger', 'Karte sortiert nach Kategorie')

-- Bon aufnehmen: Dienst und Ort nötig, nur Karte
a = rufe(2, 'gastro.aufnehmen', R.id, { tisch = 4, positionen = { { item = 'burger', menge = 2 } } })
pruefe(a.ok == false, 'Bon nur im Dienst')
F.dienst[2], F.dienst[3] = R.id, R.id
pruefe(rufe(2, 'gastro.aufnehmen', R.id, { tisch = 4, positionen = { { item = 'steak', menge = 1 } } }).ok == false, 'nur was auf der Karte steht')
a = rufe(2, 'gastro.aufnehmen', R.id, { tisch = 4, gast = 4, positionen = { { item = 'burger', menge = 2, notiz = 'ohne Zwiebeln' }, { item = 'ecola', menge = 1 } } })
pruefe(a.ok, 'Bon aufgenommen: ' .. tostring(a.meldung))
local bid
for id in pairs(BONS) do bid = id end
pruefe(BONS[bid].summe == 28 and BONS[bid].gast == 'CID4', 'Summe 2×12 + 4, Gast erfasst')

-- Küche: Kellner darf nicht fertig melden; fehlende Gerichte → Meldung, nichts verbraucht
local rolleK = F.rollen[R.id][F.mitglieder[R.id]['CID2'].rolle]
local alteRechte = rolleK.rechte
rolleK.rechte = { 'gastro.bedienen' }
pruefe(rufe(2, 'gastro.status', R.id, { id = bid, status = 'fertig' }).ok == false, 'ohne Küchenrecht nicht fertig melden')
rolleK.rechte = alteRechte
pruefe(rufe(3, 'gastro.status', R.id, { id = bid, status = 'zubereitung' }).ok and BONS[bid].status == 'zubereitung', 'Zubereitung')
INV[3] = { burger = 1 }
a = rufe(3, 'gastro.status', R.id, { id = bid, status = 'fertig' })
pruefe(a.ok == false and INV[3].burger == 1, 'fehlender Burger → nichts verbraucht: ' .. tostring(a.meldung))
INV[3].burger = 2
local lagerR = F.lagerId(R, F.standorte[801])
INV[lagerR] = { ecola = 10 }
a = rufe(3, 'gastro.status', R.id, { id = bid, status = 'fertig' })
pruefe(a.ok and INV[3].burger == 0 and INV[lagerR].ecola == 9 and BONS[bid].status == 'fertig', 'fertig: Burger vom Koch, Cola aus dem Lager')
pruefe(LAGERJOURNAL[#LAGERJOURNAL].item == 'ecola' and LAGERJOURNAL[#LAGERJOURNAL].menge == -1, 'Lagerjournal für die Cola')

-- Servieren an den Gast am Tisch
pruefe(rufe(4, 'gastro.status', R.id, { id = bid, status = 'serviert' }).ok == false, 'Gast (kein Mitglied) serviert nicht')
a = rufe(2, 'gastro.status', R.id, { id = bid, status = 'serviert' })
pruefe(a.ok and (INV[4] or {}).burger == 2 and INV[4].ecola == 1, 'serviert an den Gast')
pruefe(rufe(2, 'gastro.status', R.id, { id = bid, status = 'storniert' }).ok == false, 'servierter Bon nicht stornierbar')

-- Storno nach „fertig“: Gerichte zurück ins Lager
rufe(2, 'gastro.aufnehmen', R.id, { tisch = 5, positionen = { { item = 'ecola', menge = 2 } } })
local bid2 for id, b in pairs(BONS) do if b.tisch == 5 then bid2 = id end end
rufe(3, 'gastro.status', R.id, { id = bid2, status = 'fertig' })
pruefe(INV[lagerR].ecola == 7, 'zweiter Bon fertig aus dem Lager')
pruefe(rufe(2, 'gastro.status', R.id, { id = bid2, status = 'storniert' }).ok and INV[lagerR].ecola == 9, 'Storno legt zurück')

-- Abrechnen am Tisch mit Trinkgeld (Kasse)
local vor, gastVor = konto(R), gast.PlayerData.money.bank
a = rufe(2, 'gastro.abrechnen', R.id, { tisch = 4, gast = 4, art = 'kasse', trinkgeld = 5 })
pruefe(a.ok and BONS[bid].status == 'bezahlt', 'Tisch bezahlt: ' .. tostring(a.meldung))
pruefe(gast.PlayerData.money.bank == gastVor - 33 and konto(R) == vor + 25 and kellner.PlayerData.money.bank == 5, 'Gast zahlt 28 + 5, Firma netto 25 (10 % USt.), Kellner 5 Trinkgeld')
pruefe(rufe(2, 'gastro.abrechnen', R.id, { tisch = 4, gast = 4, art = 'kasse' }).ok == false, 'Tisch nicht doppelt abrechnen')
pruefe(rufe(2, 'gastro.abrechnen', R.id, { tisch = 4, gast = 4, art = 'kasse', trinkgeld = 999 }).ok == false, 'Trinkgeld begrenzt / nichts offen')
-- Gast lehnt ab → Bons bleiben offen
rufe(2, 'gastro.aufnehmen', R.id, { tisch = 6, gast = 4, positionen = { { item = 'ecola', menge = 1 } } })
local bid3 for id, b in pairs(BONS) do if b.tisch == 6 then bid3 = id end end
rufe(3, 'gastro.status', R.id, { id = bid3, status = 'fertig' }) rufe(2, 'gastro.status', R.id, { id = bid3, status = 'serviert' })
ZUSTIMMUNG = false
pruefe(rufe(2, 'gastro.abrechnen', R.id, { tisch = 6, gast = 4, art = 'kasse' }).ok == false and BONS[bid3].status == 'serviert', 'Gast lehnt ab → Tisch bleibt offen')
ZUSTIMMUNG = true
a = rufe(2, 'gastro.abrechnen', R.id, { tisch = 6, gast = 4, art = 'rechnung' })
pruefe(a.ok and BONS[bid3].status == 'abgerechnet' and BONS[bid3].rechnung and RECHNUNGEN[BONS[bid3].rechnung].empfaenger == 'CID4', 'Rechnung an den Gast')
pruefe(journalSaldo(R.id) == konto(R), 'Journal Restaurant stimmt')

-- Logistik: Brauerei verkauft an das Restaurant, Spedition fährt
spieler(5, 'CID5', 500000) POS[5] = vec3(amt.x, amt.y, amt.z)
local _, r5 = Gruendung.gruenden(5, { branche = 'brauerei', name = 'Brauhaus Nord', sitz = 'standort', standort = 802, startkapital = 10000 })
local BR = F.liste[r5.id]
BR.daten.bcBis = os.time() + 3600
spieler(6, 'CID6', 500000) POS[6] = vec3(amt.x, amt.y, amt.z)
local _, r6 = Gruendung.gruenden(6, { branche = 'spedition', name = 'Blitz Logistik', sitz = 'standort', standort = 803, startkapital = 1000 })
local SP = F.liste[type(r6) == 'table' and r6.id or -1]
pruefe(SP and F.hatModul(SP, 'logistik'), 'Spedition mit Logistik-Modul: ' .. tostring(type(r6) == 'table' and r6.meldung or r6))
if not SP then return ok, nicht, meldungen end
local lagerBR = F.lagerId(BR, F.standorte[802])
INV[lagerBR] = { beer = 50 }
rufe(5, 'lager.artikel', BR.id, { item = 'beer', b2b = 3 })
POS[1] = vec3(amt.x, amt.y, amt.z)
rufe(1, 'einkauf.bestellen', R.id, { lieferant = BR.id, standort = 801, positionen = { { item = 'beer', menge = 20 } } })
local best for id, b in pairs(BESTELLUNGEN) do if b.kaeufer == R.id then best = id end end
pruefe(rufe(5, 'bestellungen.versenden', BR.id, { id = best, spedition = BR.id, preis = 100 }).ok == false, 'nicht an sich selbst versenden')
pruefe(rufe(5, 'bestellungen.versenden', BR.id, { id = best, spedition = SP.id, preis = 5 }).ok == false, 'Mindestfrachtpreis')
a = rufe(5, 'bestellungen.versenden', BR.id, { id = best, spedition = SP.id, preis = 100 })
pruefe(a.ok and BESTELLUNGEN[best].status == 'versand', 'Frachtauftrag: ' .. tostring(a.meldung))
pruefe(rufe(5, 'bestellungen.liefern', BR.id, { id = best }).ok == false, 'während Versand nicht direkt liefern')
local fid for id in pairs(FRACHT) do fid = id end
-- Fahrer
local fahrer = spieler(7, 'CID7', 0)
POS[6], POS[7] = vec3(9000, 0, 0), vec3(9001, 0, 0)
Personal.einstellen(6, SP, 7)
F.dienst[7] = SP.id
pruefe(rufe(7, 'fracht.abholen', SP.id, { id = fid }).ok == false, 'erst annehmen')
pruefe(rufe(7, 'fracht.annehmen', SP.id, { id = fid }).ok == false, 'Fahrer disponiert nicht (Recht)')
pruefe(rufe(6, 'fracht.annehmen', SP.id, { id = fid }).ok and FRACHT[fid].status == 'angenommen', 'Spedition nimmt an')
a = rufe(7, 'fracht.abholen', SP.id, { id = fid })
pruefe(a.ok == false, 'Abholen nur am Lager des Lieferanten')
POS[7] = vec3(5001, 0, 0)
a = rufe(7, 'fracht.abholen', SP.id, { id = fid })
pruefe(a.ok and INV[lagerBR].beer == 30 and #(exports.ox_inventory:Search(7, 'slots', 'frachtkiste')) == 1 and FRACHT[fid].status == 'abgeholt', 'abgeholt: Kiste im Inventar: ' .. tostring(a.meldung))
pruefe(rufe(7, 'fracht.abholen', SP.id, { id = fid }).ok == false and INV[lagerBR].beer == 30, 'nicht doppelt abholen')
a = rufe(7, 'fracht.zustellen', SP.id, { id = fid })
pruefe(a.ok == false, 'Zustellen nur am Ziel')
POS[7] = vec3(1001, 0, 0)
local rVor = 0 for _ in pairs(RECHNUNGEN) do rVor = rVor + 1 end
a = rufe(7, 'fracht.zustellen', SP.id, { id = fid })
pruefe(a.ok and INV[lagerR].beer == 20 and FRACHT[fid].status == 'zugestellt' and BESTELLUNGEN[best].status == 'geliefert', 'zugestellt: ' .. tostring(a.meldung))
pruefe(#(exports.ox_inventory:Search(7, 'slots', 'frachtkiste')) == 0, 'Kiste abgegeben')
local rNach = 0 for _ in pairs(RECHNUNGEN) do rNach = rNach + 1 end
pruefe(rNach == rVor + 2, 'zwei Rechnungen: Ware und Fracht')
pruefe(RECHNUNGEN[FRACHT[fid].rechnung].empfaenger == 'firma:' .. BR.id and RECHNUNGEN[FRACHT[fid].rechnung].betrag == 100, 'Frachtrechnung an den Lieferanten')

-- Zweite Fracht wird aufgebrochen
rufe(1, 'einkauf.bestellen', R.id, { lieferant = BR.id, standort = 801, positionen = { { item = 'beer', menge = 10 } } })
local best2 for id, b in pairs(BESTELLUNGEN) do if b.kaeufer == R.id and b.status == 'offen' then best2 = id end end
rufe(5, 'bestellungen.versenden', BR.id, { id = best2, spedition = SP.id, preis = 100 })
local fid2 for id, x in pairs(FRACHT) do if x.bestellung == best2 then fid2 = id end end
rufe(6, 'fracht.annehmen', SP.id, { id = fid2 })
POS[7] = vec3(5001, 0, 0)
rufe(7, 'fracht.abholen', SP.id, { id = fid2 })
local kiste = exports.ox_inventory:Search(7, 'slots', 'frachtkiste')[1]
Logistik.aufbrechen(7, kiste.slot)
pruefe(FRACHT[fid2].status == 'aufgebrochen' and BESTELLUNGEN[best2].status == 'verloren' and (INV[7] or {}).beer == 10, 'aufgebrochen: Inhalt beim Täter, Bestellung verloren')
pruefe(rufe(7, 'fracht.zustellen', SP.id, { id = fid2 }).ok == false, 'aufgebrochene Fracht nicht zustellbar')

return ok, nicht, meldungen
