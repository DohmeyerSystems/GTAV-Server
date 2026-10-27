-- Tests Phase 8: Hof und Mühle (Lieferkette), Lieferverträge mit Vertragsstrafe, Bewertungen durch Spieler
local ok, nicht, meldungen = 0, 0, {}
local function pruefe(bed, text) if bed then ok = ok + 1 else nicht = nicht + 1 meldungen[#meldungen + 1] = text end end
local F = Firmen
F.geladen = true
local amt = Standorte.gewerbeamtOrt()
local api = CALLBACKS['ds_firmen:server:api']
local function rufe(src, aktion, firma, daten) ZEIT_MS = (ZEIT_MS or 100000) + 5000 return api(src, aktion, firma, daten or {}) end
local function konto(f) return KONTEN['firma_' .. f.id] end
local function punkte(x) local p = { x = x, y = 0, z = 0 } return { theke = p, lager = p, buero = p, station = p } end
F.standorte[901] = { id = 901, name = 'Hof Grapeseed', typ = 'farm', preis = 0, pacht = 0, punkte = punkte(1000) }
F.standorte[902] = { id = 902, name = 'Mühle Sandy', typ = 'muehle', preis = 0, pacht = 0, punkte = punkte(2000) }
F.standorte[903] = { id = 903, name = 'Bäckerei Davis', typ = 'baeckerei', preis = 0, pacht = 0, punkte = punkte(3000) }

local function gruenden(src, cid, branche, name, standort)
    spieler(src, cid, 1000000) POS[src] = vec3(amt.x, amt.y, amt.z)
    local _, r = Gruendung.gruenden(src, { branche = branche, name = name, sitz = 'standort', standort = standort, startkapital = 20000 })
    local f = F.liste[type(r) == 'table' and r.id or -1]
    if f then f.daten.bcBis = os.time() + 3600 end
    return f, r
end
local H, rh = gruenden(1, 'CID1', 'farm', 'Hof Sonnenfeld', 901)
local M = gruenden(2, 'CID2', 'muehle', 'Mühle Wind', 902)
local Bk = gruenden(3, 'CID3', 'baeckerei', 'Bäckerei Korn', 903)
if not (H and M and Bk) then return 0, 1, { 'Gründung fehlgeschlagen: ' .. tostring(rh) } end

-- Branchen und Rezepte
pruefe(F.typOf(H).rezepte == 'farm' and F.typOf(M).rezepte == 'muehle', 'Hof und Mühle haben Rezepte')
local getreide
for _, r in ipairs(Config.Rezepte.farm) do if r.item == 'getreide' then getreide = r end end
pruefe(getreide and getreide.zutaten.saatgut == 1 and getreide.menge == 12, 'Hof: 1 Saatgut → 12 Getreide')
pruefe(Config.Grosshandel.farm[1].item == 'saatgut' and Config.Grosshandel.muehle[1].item == 'getreide', 'Großhandel: Saatgut für den Hof, Getreide (teuer) für die Mühle')

-- Lieferkette: Mühle braucht Getreide, Hof stellt es her
local k = Kette.daten(M)
local mehl
for _, r in ipairs(k.rezepte) do if r.item == 'mehl' then mehl = r end end
pruefe(mehl and mehl.moeglich == 0 and mehl.zutaten[1].item == 'getreide', 'Mühle: ohne Getreide kein Mehl')
local q = k.quellen[1]
pruefe(q.item == 'getreide' and q.grosshandel == 1.5 and #q.hersteller == 1 and q.hersteller[1].id == H.id, 'Quelle: Großhandel 1,50 je Stück, Hof stellt her')
INV[F.lagerId(H, F.standorte[901])] = { getreide = 120 }
Lager.artikelSpeichern(H, 'getreide', { b2b = 1 })
k = Kette.daten(M)
pruefe(k.quellen[1].angebote[1] and k.quellen[1].angebote[1].firma == H.id and k.quellen[1].angebote[1].lager == 120, 'Hof bietet Getreide an (1 $, 120 im Lager)')
local kh = Kette.daten(H)
local ab
for _, a in ipairs(kh.abnehmer) do if a.item == 'getreide' then ab = a end end
pruefe(ab and ab.b2b == 1 and ab.firmen[1].id == M.id, 'Hof sieht die Mühle als Abnehmer')
INV[F.lagerId(M, F.standorte[902])] = { getreide = 13 }
k = Kette.daten(M)
for _, r in ipairs(k.rezepte) do if r.item == 'mehl' then mehl = r end end
pruefe(mehl.moeglich == 2, '13 Getreide reichen für 2 Durchgänge Mehl')
local d = rufe(2, 'kette.daten', M.id)
pruefe(d.ok and #d.daten.rezepte == 2, 'API Lieferkette')

-- Liefervertrag: Mühle kauft beim Hof alle 1 Tag 30 Getreide à 1 $, 20 % Strafe
local a = rufe(2, 'vertraege.anbieten', M.id, { lieferant = H.id, standort = 902, item = 'getreide', menge = 30, preis = 1, rhythmus = 1, wochen = 2, strafe = 20 })
local vid
for id, v in pairs(VERTRAEGE_DB) do if v.kaeufer == M.id then vid = id end end
pruefe(a.ok and VERTRAEGE_DB[vid].status == 'angeboten', 'Vertrag angeboten: ' .. tostring(a.meldung))
pruefe(rufe(2, 'vertraege.anbieten', M.id, { lieferant = H.id, standort = 902, item = 'getreide', menge = 30, preis = 1, rhythmus = 9, wochen = 2 }).ok == false, 'Rhythmus begrenzt')
pruefe(rufe(2, 'vertraege.annehmen', M.id, { id = vid }).ok == false, 'Käufer kann nicht selbst annehmen')
a = rufe(1, 'vertraege.annehmen', H.id, { id = vid })
local v = VERTRAEGE_DB[vid]
local b1 = v.bestellung and BESTELLUNGEN[v.bestellung]
pruefe(a.ok and v.status == 'aktiv' and b1 and b1.status == 'angenommen' and b1.summe == 30 and b1.vertrag == vid, 'Angenommen: erste Lieferung als angenommene Bestellung')
pruefe(v.frist > os.time() and v.naechste > os.time() and v.lieferungen == 1, 'Frist und nächster Termin gesetzt')
-- Hof liefert pünktlich → keine Strafe
POS[1] = vec3(1000, 0, 0)
local okL, mL = Einkauf.liefern(1, H, b1.id, 901)
pruefe(okL and b1.status == 'geliefert' and INV[F.lagerId(M, F.standorte[902])].getreide == 43, 'Geliefert: Getreide im Mühlenlager: ' .. tostring(mL))
local kh0, km0 = konto(H), konto(M)
v.frist = os.time() - 1
Vertraege.takt()
pruefe(v.frist == 0 and v.ausfaelle == 0 and konto(H) == kh0, 'Pünktlich: keine Strafe')
-- Nächster Termin: nicht geliefert → Ausfall mit Strafe und Ruf
v.naechste = os.time() - 1
Vertraege.takt()
local b2 = BESTELLUNGEN[v.bestellung]
pruefe(b2 and b2.id ~= b1.id and b2.status == 'angenommen' and v.lieferungen == 2, 'Neue Lieferung zum Termin')
v.frist = os.time() - 1
Vertraege.takt()
pruefe(b2.status == 'ausgefallen' and v.ausfaelle == 1, 'Ausfall nach der Frist')
pruefe(konto(H) == kh0 - 6 and konto(M) == km0 + 6, 'Vertragsstrafe 20 % (6 $) vom Hof an die Mühle')
pruefe(Ruf.wert(H) == 47, 'Ruf des Lieferanten −3')
-- Kündigung: keine neuen Lieferungen
a = rufe(2, 'vertraege.beenden', M.id, { id = vid })
local vorher = v.lieferungen
v.naechste = os.time() - 1
Vertraege.takt()
pruefe(a.ok and v.status == 'gekuendigt' and v.lieferungen == vorher, 'Gekündigt: keine neue Bestellung')
-- Laufzeitende
rufe(3, 'vertraege.anbieten', Bk.id, { lieferant = M.id, standort = 903, item = 'mehl', menge = 10, preis = 3, rhythmus = 2, wochen = 1, strafe = 0 })
local v2
for _, x in pairs(VERTRAEGE_DB) do if x.kaeufer == Bk.id then v2 = x end end
rufe(2, 'vertraege.annehmen', M.id, { id = v2.id })
v2.bis, v2.naechste = os.time() - 1, os.time() - 1
local n0 = v2.lieferungen
Vertraege.takt()
pruefe(v2.status == 'beendet' and v2.lieferungen == n0, 'Laufzeit vorbei: Vertrag beendet')
d = rufe(2, 'vertraege.liste', M.id)
pruefe(d.ok and #d.daten.vertraege == 2, 'API: Verträge als Käufer und Lieferant')

-- Bewertungen
spieler(7, 'CID7', 500)
pruefe(select(1, Bewertungen.abgeben(7, Bk.id, 5, 'Toll')) == false, 'ohne Anlass keine Bewertung')
Rechnungen.bezahlt({ id = 77, firma = Bk.id, betrag = 100, grund = 'Torte', empfaenger = 'CID7', empfaenger_name = 'Kunde' }, 'Kunde')
local offen = Bewertungen.offen('CID7')
pruefe(#offen == 1 and offen[1].firma == Bk.id and offen[1].anlass == 'Rechnung bezahlt', 'Bezahlte Rechnung → darf bewerten')
local r0 = Ruf.wert(Bk)
local okB = Bewertungen.abgeben(7, Bk.id, 5, 'Beste Brötchen der Stadt')
pruefe(okB and Ruf.wert(Bk) == r0 + 2, '5 Sterne: Ruf +2')
Bewertungen.anlass('CID7', Bk, 'Einkauf')
pruefe(select(1, Bewertungen.abgeben(7, Bk.id, 1, 'nochmal')) == false and #Bewertungen.offen('CID7') == 0, 'nur eine Bewertung je Woche')
Bewertungen.anlass('CID3', Bk, 'Einkauf')
pruefe(#Bewertungen.offen('CID3') == 0, 'Inhaber bewertet die eigene Firma nicht')
spieler(8, 'CID8', 500)
Bewertungen.anlass('CID8', Bk, 'Einkauf an der Kasse')
Bewertungen.abgeben(8, Bk.id, 2, '')
d = rufe(3, 'bewertungen.liste', Bk.id)
pruefe(d.ok and d.daten.anzahl == 2 and d.daten.schnitt == 3.5 and d.daten.verteilung[5] == 1 and d.daten.verteilung[2] == 1, 'Übersicht: Schnitt 3,5 aus 2')
pruefe(Ruf.wert(Bk) == r0 + 1, '2 Sterne: Ruf −1')
local ex = EXPORTIERT.Bewertungen(Bk.id)
pruefe(ex and ex.anzahl == 2, 'Export für Handy/Website')

return ok, nicht, meldungen
