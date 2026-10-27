-- Tests: Gründung (mit Rückerstattung), Namen eindeutig, Rechte und Rollen, Personal, API-Rechte und Modus
local ok, nicht, meldungen = 0, 0, {}
local function pruefe(bed, text) if bed then ok = ok + 1 else nicht = nicht + 1 meldungen[#meldungen + 1] = text end end
local F = Firmen
F.geladen = true
Config.AdminAce = 'x'
local amt = Standorte.gewerbeamtOrt()

-- Spieler 1 gründet am Gewerbeamt
local p1 = spieler(1, 'CID1', 20000)
POS[1] = vec3(amt.x, amt.y, amt.z)
local g, r = Gruendung.gruenden(1, { branche = 'kurier', name = 'Kraft Express', sitz = 'keiner', startkapital = 5000, profil = { farbe = '#3ddc97', icon = 'lkw' } })
pruefe(g == true, 'Gründung klappt: ' .. tostring(type(r) == 'table' and r.meldung or r))
local id = g and r.id
local f = id and F.liste[id]
pruefe(f ~= nil and f.sitzArt == 'keiner' and f.branche == 'kurier', 'Firma im Speicher')
pruefe(p1.PlayerData.money.bank == 20000 - 250 - 5000, 'Kosten abgezogen: ' .. p1.PlayerData.money.bank)
pruefe(KONTEN['firma_' .. tostring(id)] == 5000, 'Startkapital auf Firmenkonto')
pruefe(KONTEN.staat == 250, 'Gebühr an Staatskasse')
local rollen = Personal.rollenListe(f)
pruefe(#rollen == 3 and rollen[3].alles == true, 'Rollen aus Vorlage dienstleister')

-- gleicher Name (andere Schreibweise) → abgelehnt, kein Geld weg
local p2 = spieler(2, 'CID2', 20000)
POS[2] = vec3(amt.x, amt.y, amt.z)
local g2, r2 = Gruendung.gruenden(2, { branche = 'kurier', name = 'kraft-EXPRESS', sitz = 'keiner', startkapital = 0 })
pruefe(g2 == false and p2.PlayerData.money.bank == 20000, 'Doppelter Name abgelehnt ohne Kosten: ' .. tostring(r2))
-- nicht am Gewerbeamt
POS[2] = vec3(9999, 0, 0)
pruefe(Gruendung.gruenden(2, { branche = 'kurier', name = 'Berger Logistik', sitz = 'keiner' }) == false, 'Gründung nur im Gewerbeamt')
POS[2] = vec3(amt.x, amt.y, amt.z)
-- Branche braucht Gewerbefläche
pruefe(Gruendung.gruenden(2, { branche = 'imbiss', name = 'Berger Grill', sitz = 'keiner' }) == false, 'Imbiss ohne Fläche abgelehnt')
-- gesperrter Name
pruefe(Gruendung.gruenden(2, { branche = 'kurier', name = 'LSPD Kurier', sitz = 'keiner' }) == false, 'Behördenname abgelehnt')
-- Bank kaputt beim Aktivieren → volle Erstattung, Name wieder frei
BANK_KAPUTT = true
local g3, r3 = Gruendung.gruenden(2, { branche = 'kurier', name = 'Berger Logistik', sitz = 'keiner', startkapital = 1000 })
BANK_KAPUTT = false
pruefe(g3 == false and p2.PlayerData.money.bank == 20000, 'Fehler beim Aktivieren → Erstattung: ' .. tostring(r3) .. ' / ' .. p2.PlayerData.money.bank)
pruefe(select(1, Gruendung.namePruefen('Berger Logistik')) == true, 'Name nach Fehler wieder frei')
local zahl = 0 for _ in pairs(F.liste) do zahl = zahl + 1 end
pruefe(zahl == 1, 'keine halbe Firma im Speicher')

-- Personal: Spieler 2 einstellen (steht daneben, stimmt zu)
POS[1] = vec3(0, 0, 0) POS[2] = vec3(1, 0, 0)
local e1 = Personal.einstellen(1, f, 2)
pruefe(e1 == true and F.istMitglied('CID2', f), 'Einstellen')
pruefe(F.rolle(2, f).name == 'Mitarbeiter/in', 'neue Person in niedrigster Rolle')
-- Mitarbeiter (Rang 1) darf keine Rollen bearbeiten und nicht entlassen
pruefe(Personal.rolleSpeichern(2, f, { name = 'Boss', rang = 1, lohn = 0, rechte = { 'finanzen.konto' } }) == false, 'Mitarbeiter: keine Rollen bearbeiten')
pruefe(Personal.entlassen(2, f, 'CID1') == false, 'Mitarbeiter entlässt nicht den Inhaber')
-- Teamleitung (Rang 2, hat personal.*, aber kein finanzen.konto)
local tl = rollen[2]
Personal.rolleSetzen(1, f, 'CID2', tl.id)
pruefe(F.rolle(2, f).id == tl.id, 'Inhaber setzt Rolle')
-- Teamleitung legt eine Rolle an: Rechte, die sie selbst nicht hat, werden abgelehnt
F.rollen[f.id][tl.id].rechte[#F.rollen[f.id][tl.id].rechte + 1] = 'personal.rollenbearbeiten'
pruefe(Personal.rolleSpeichern(2, f, { name = 'Kasse', rang = 1, lohn = 50, rechte = { 'finanzen.konto' } }) == false, 'keine fremden Rechte vergeben')
pruefe(Personal.rolleSpeichern(2, f, { name = 'Gleich', rang = 2, lohn = 50, rechte = {} }) == false, 'nicht auf eigenem Rang')
pruefe(Personal.rolleSpeichern(2, f, { name = 'Fahrer', rang = 1, lohn = 50, rechte = { 'kasse.kassieren' } }) == true, 'eigene Rechte unterhalb vergeben')
pruefe(Personal.rolleSpeichern(2, f, { name = 'GF2', rang = 1, lohn = 50, rechte = {}, alles = true }) == false, '„alles“ nur Inhaber')
-- Teamleitung darf sich nicht selbst befördern
local gf = rollen[3]
pruefe(Personal.rolleSetzen(2, f, 'CID2', gf.id) == false, 'keine Selbstbeförderung')

-- API: Rechte und Büro-Modus
local api = CALLBACKS['ds_firmen:server:api']
local a = api(2, 'personal.liste', f.id, {})
pruefe(a.ok == false and a.fehler == 'NUR_BUERO', 'Personal nur am Büro-PC (Tablet): ' .. tostring(a.fehler))
POS[2] = vec3(amt.x, amt.y, amt.z)
f.daten.bcBis = os.time() + 3600
a = api(2, 'personal.liste', f.id, {})
pruefe(a.ok == true, 'Business-Center mit gültigem Pass = Büro')
local fremd = spieler(3, 'CID3', 0)
a = api(3, 'uebersicht', f.id, {})
pruefe(a.ok == false and a.fehler == 'KEINE_FIRMA', 'Fremde sehen nichts')
a = api(2, 'gibtsnicht', f.id, {})
pruefe(a.ok == false and a.fehler == 'UNGUELTIG', 'unbekannte Aktion abgelehnt')
a = api(2, 'verkauf.stadt', f.id, {})
pruefe(a.ok == false, 'Mitarbeiter kann Firma nicht aufgeben')

-- Business-Center-Pass: nur mit bc=true abbuchen
f.daten.bcBis = 0
local vorher = KONTEN['firma_' .. f.id]
a = api(1, 'start', nil, { firma = f.id })
pruefe(KONTEN['firma_' .. f.id] == vorher, 'kein Pass beim bloßen Öffnen')
POS[1] = vec3(amt.x, amt.y, amt.z)
a = api(1, 'start', nil, { firma = f.id, bc = true })
pruefe(KONTEN['firma_' .. f.id] == vorher - Config.BusinessCenter.gebuehr and a.daten.firma.modus == 'buero', 'Pass bei Business-Center-Wahl')

-- Mehrere Firmen: Spieler 2 gründet eigene (Immobilie)
IMMO[5] = { id = 5, name = 'Büro Alta', adresse = 'Alta St 1', besitzer = 'CID2', typ = 'wohnung' }
p2.PlayerData.money.bank = 20000
local g4, r4 = Gruendung.gruenden(2, { branche = 'werbung', name = 'Berger Media', sitz = 'immobilie', immobilie = 5 })
pruefe(g4 == true and #F.firmenVon('CID2') == 2, 'zweite Firma (Sitz Immobilie): ' .. tostring(type(r4) == 'table' and r4.meldung or r4))
local g5 = Gruendung.gruenden(1, { branche = 'werbung', name = 'Fremde Media', sitz = 'immobilie', immobilie = 5 })
pruefe(g5 == false, 'fremde Immobilie abgelehnt')

-- Kündigen und Auflösen
pruefe(Personal.entlassen(2, f, 'CID2') == true and not F.istMitglied('CID2', f), 'selbst kündigen')
F.aufloesen(f, 'Test', true, 1)
pruefe(F.liste[f.id] == nil and #F.firmenVon('CID1') == 0, 'aufgelöst, Index leer')
pruefe(select(1, Gruendung.namePruefen('Kraft Express')) == true, 'Name nach Auflösung frei')

return ok, nicht, meldungen
