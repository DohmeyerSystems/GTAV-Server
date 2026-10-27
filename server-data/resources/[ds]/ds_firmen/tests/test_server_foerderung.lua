-- Tests: Gründungskredit (Eigenanteil, Fläche aus dem Kredit, tilgungsfrei, Entnahmesperre) und Gründungszuschuss (einmalig, nur arbeitslos)
local ok, nicht, meldungen = 0, 0, {}
local function pruefe(bed, text) if bed then ok = ok + 1 else nicht = nicht + 1 meldungen[#meldungen + 1] = text end end
local F = Firmen
F.geladen = true
local amt = Standorte.gewerbeamtOrt()
KONTEN[Config.Staatskonto] = 10000000
local G = Config.Kredite.gruendung
local function rufe(src, aktion, firma, daten) ZEIT_MS = (ZEIT_MS or 100000) + 5000 return F.apiAufruf(src, aktion, firma, daten or {}) end
local function p(x) return { x = x, y = 5, z = 0 } end
F.standorte[961] = { id = 961, name = 'Grillhaus Förder', typ = 'imbiss', preis = 90000, pacht = 1200, punkte = { theke = p(1), lager = p(2), buero = p(3), station = p(4) } }

-- Arbeitslos mit 40.000 auf der Bank
local a = spieler(71, 'ARBEITSLOS', 40000) POS[71] = vec3(amt.x, amt.y, amt.z)
local info = Gruendung.daten(71).foerderung
pruefe(info and info.kredit.max == 150000 and info.zuschuss.moeglich == true, 'Assistent: Kredit bis 150.000, Zuschuss möglich (arbeitslos)')

-- Eigenanteil zu klein: 20.000 eigen reichen für höchstens 80.000 Kredit
local okE, mE = Gruendung.gruenden(71, { branche = 'imbiss', name = 'Zu Wenig Eigen', sitz = 'standort', standort = 961, startkapital = 20000, kredit = { betrag = 120000, wochen = 20 } })
pruefe(okE == false and tostring(mE):find('Eigenanteil'), 'Eigenanteil 20 % geprüft: ' .. tostring(mE))
pruefe(a.PlayerData.money.bank == 40000, 'abgelehnt: nichts abgebucht')
-- über dem Höchstbetrag
pruefe(Gruendung.gruenden(71, { branche = 'imbiss', name = 'Zu Viel', sitz = 'standort', standort = 961, startkapital = 40000, kredit = { betrag = 160000, wochen = 20 } }) == false, 'über 150.000 abgelehnt')

-- Gründung mit 30.000 eigen + 120.000 Kredit + Zuschuss; Fläche (90.000) aus dem Kredit
local staatVorher = KONTEN[Config.Staatskonto]
local okG, r = Gruendung.gruenden(71, { branche = 'imbiss', name = 'Förder Grill', sitz = 'standort', standort = 961, startkapital = 30000,
    kredit = { betrag = 120000, wochen = 20 }, zuschuss = true })
local f = F.liste[type(r) == 'table' and r.id or -1]
pruefe(okG and f ~= nil, 'Gründung mit Gründungskredit: ' .. tostring(type(r) == 'table' and r.meldung or r))
if not f then return ok, nicht + 1, meldungen end
pruefe(a.PlayerData.money.bank == 40000 - 30000 - Config.Branchen.imbiss.gruendung.kosten, 'privat bezahlt: nur Gebühr + eigenes Startkapital (Fläche nicht privat)')
pruefe(KONTEN['firma_' .. f.id] == 30000 + 120000 - 90000 + 3000, 'Firmenkonto: Startkapital + Kredit − Fläche + Zuschuss = ' .. tostring(KONTEN['firma_' .. f.id]))
local kr
for _, x in pairs(KREDITE_DB) do if x.schuldner == tostring(f.id) and x.art == 'gruendung' then kr = x end end
pruefe(kr and kr.status == 'aktiv' and kr.betrag == 120000 and kr.zins == math.floor(120000 * G.zinsProWoche * 20 + 0.5), 'Kredit aktiv, Zins 1 %/Woche')
pruefe(kr and kr.faellig >= os.time() + (1 + G.tilgungsfreiWochen) * 7 * 86400 - 5, 'erste Rate nach den tilgungsfreien Wochen')
pruefe(KONTEN[Config.Staatskonto] == staatVorher - 120000 + 90000 - 3000 + Config.Branchen.imbiss.gruendung.kosten, 'Staatskasse: −Kredit +Fläche −Zuschuss +Gebühr')
pruefe(F.standorte[961].besitzer == f.id, 'Fläche gehört der neuen Firma')

-- Sperren, solange der Kredit läuft
f.daten.bcBis = os.time() + 3600
local aus = rufe(71, 'finanzen.auszahlen', f.id, { betrag = 1000, key = 'auszahl-gk-1' })
pruefe(aus.ok == false and tostring(aus.meldung):find('Gründungskredit'), 'Auszahlung an den Inhaber gesperrt: ' .. tostring(aus.meldung))
pruefe(Kredite.gruendungOffen(f), 'gruendungOffen erkennt den Kredit')
kr.status = 'getilgt'
pruefe(not Kredite.gruendungOffen(f), 'nach Tilgung frei')
kr.status = 'aktiv'

-- Geschäftsführergehalt: Inhaber legt es selbst fest (max. 650), wird im Dienst gezahlt – auch während des Gründungskredits
pruefe(Personal.inhaberLohnSetzen(71, f, 700) == false, 'über 650 abgelehnt')
pruefe(Personal.inhaberLohnSetzen(71, f, 650) and f.daten.inhaberLohn == 650, 'Geschäftsführergehalt 650 gesetzt')
pruefe(EXPORTIERT.HatFirma(71) == true and EXPORTIERT.HatFirma(72) == false, 'HatFirma: Inhaber ja, ohne Firma nein (kein Arbeitslosengeld)')
F.dienst[71] = f.id
POS[71] = vec3(2, 5, 0)
local bankVor, kontoVor = a.PlayerData.money.bank, KONTEN['firma_' .. f.id]
Personal.lohnRunde()
pruefe(a.PlayerData.money.bank == bankVor + 650 and KONTEN['firma_' .. f.id] == kontoVor - 650, 'Geschäftsführergehalt im Dienst vom Firmenkonto')

-- Zuschuss nur einmal je Charakter
pruefe(Kredite.zuschussMoeglich(71) == false, 'Zuschuss nur einmal')
-- mit Job kein Zuschuss
local b = spieler(72, 'MITJOB', 10000)
b.PlayerData.job = { name = 'police', onduty = false, grade = { level = 0 } }
pruefe(Kredite.zuschussMoeglich(72) == false, 'mit Job kein Zuschuss')
-- Ausfall sperrt den Gründungskredit
KREDITE_DB[9999] = { id = 9999, schuldner_typ = 'person', schuldner = 'MITJOB', status = 'abgeschrieben' }
pruefe(Kredite.gruendungPruefen('MITJOB', 50000, 20000, 10) == false, 'nach Zahlungsausfall kein Gründungskredit')

-- Kredit + Startkapital reichen nicht für die Fläche
F.standorte[962] = { id = 962, name = 'Teure Fläche', typ = 'imbiss', preis = 200000, pacht = 1200, punkte = { theke = p(1), lager = p(2), buero = p(3), station = p(4) } }
spieler(73, 'KLEIN', 50000) POS[73] = vec3(amt.x, amt.y, amt.z)
pruefe(Gruendung.gruenden(73, { branche = 'imbiss', name = 'Zu Teuer', sitz = 'standort', standort = 962, startkapital = 30000, kredit = { betrag = 100000, wochen = 12 } }) == false,
    'Fläche teurer als Kredit + Startkapital: abgelehnt')

return ok, nicht, meldungen
