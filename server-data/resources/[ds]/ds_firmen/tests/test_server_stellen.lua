-- Tests Phase 11: Stellenanzeigen, Bewerbungen, Firmenverzeichnis, Handy-Schnittstelle (nur freigegebene Aktionen)
local ok, nicht, meldungen = 0, 0, {}
local function pruefe(bed, text) if bed then ok = ok + 1 else nicht = nicht + 1 meldungen[#meldungen + 1] = text end end
local F = Firmen
F.geladen = true
local amt = Standorte.gewerbeamtOrt()
local MAILS, PUSH = {}, {}
exports.ds_handy.Mail = function(_, cid, von, betreff, text) MAILS[#MAILS + 1] = { cid = cid, von = von, betreff = betreff, text = text } return true end
exports.ds_handy.Mitteilung = function(_, src, app, titel, text) PUSH[#PUSH + 1] = { src = src, app = app, titel = titel, text = text } return true end
exports.ds_handy.NummerVon = function(_, src) return '555-' .. src end
local function rufe(src, aktion, firma, daten) ZEIT_MS = (ZEIT_MS or 100000) + 5000 return F.apiAufruf(src, aktion, firma, daten or {}) end
local function handy(src, aktion, firma, daten) ZEIT_MS = (ZEIT_MS or 100000) + 5000 return EXPORTIERT.HandyApi(src, aktion, firma, daten or {}) end
local function bewirb(src, stelle, text) ZEIT_MS = (ZEIT_MS or 100000) + 5000 return EXPORTIERT.Bewerben(src, stelle, text) end
local function punkte(x) local p = { x = x, y = 5, z = 0 } return { theke = p, lager = p, buero = p, station = p } end
F.standorte[931] = { id = 931, name = 'Café Vespucci', typ = 'cafe', preis = 0, pacht = 0, punkte = punkte(100) }
spieler(1, 'CHEF', 1000000) POS[1] = vec3(amt.x, amt.y, amt.z)
local _, r = Gruendung.gruenden(1, { branche = 'cafe', name = 'Café Sonnenschein', sitz = 'standort', standort = 931, startkapital = 20000 })
local C = F.liste[type(r) == 'table' and r.id or -1]
if not C then return 0, 1, { 'Gründung fehlgeschlagen: ' .. tostring(r) } end
C.daten.bcBis = os.time() + 3600
C.profil = { beschreibung = 'Bester Kaffee am Strand', zeiten = 'täglich 18–22 Uhr', farbe = '#ff7a45', icon = 'gebaeude' }
spieler(2, 'BEWERBER', 100)
spieler(3, 'ZWEITER', 100)

-- Stellen anlegen
local a = rufe(1, 'stellen.speichern', C.id, { titel = 'Barista', text = 'Du machst Kaffee, bedienst Gäste und hältst die Theke sauber.' })
local sid
for id, x in pairs(STELLEN_DB) do if x.firma == C.id then sid = id end end
pruefe(a.ok and sid and STELLEN_DB[sid].status == 'offen', 'Stellenanzeige angelegt: ' .. tostring(a.meldung))
pruefe(rufe(1, 'stellen.speichern', C.id, { titel = 'X', text = 'kurz' }).ok == false, 'zu kurzer Titel/Text abgelehnt')
pruefe(rufe(2, 'stellen.speichern', C.id, { titel = 'Barista 2', text = 'Fremde dürfen keine Anzeigen schalten, auch nicht über die API.' }).ok == false, 'Nicht-Mitglied darf keine Anzeige anlegen')
for i = 1, 4 do rufe(1, 'stellen.speichern', C.id, { titel = 'Aushilfe ' .. i, text = 'Aushilfe für die Abendschicht, auch ohne Erfahrung.' }) end
pruefe(rufe(1, 'stellen.speichern', C.id, { titel = 'Zuviel', text = 'Die sechste offene Anzeige ist eine zu viel für eine Firma.' }).ok == false, 'höchstens 5 offene Anzeigen')

-- Verzeichnis und Profil
local v = EXPORTIERT.Verzeichnis()
local e
for _, x in ipairs(v) do if x.id == C.id then e = x end end
pruefe(e and e.stellen == 5 and e.branche == 'Café' and e.ort and e.ort.x == 100 and e.beschreibung:find('Kaffee'), 'Verzeichnis: Branche, Ort, Profil, 5 Stellen')
Stellen.cache = nil
local pr = EXPORTIERT.FirmaProfil(C.id)
pruefe(pr and #pr.stellenListe == 5 and pr.zeiten:find('18'), 'Profil mit offenen Stellen und Öffnungszeiten')
pruefe(#EXPORTIERT.OffeneStellen() >= 5, 'Jobbörse: alle offenen Stellen')

-- Bewerben
pruefe(select(1, bewirb(2, sid, 'zu kurz')) == false, 'Bewerbungstext zu kurz abgelehnt')
local okB, mB = bewirb(2, sid, 'Ich habe drei Jahre im Bean Machine gearbeitet und kann abends ab 18 Uhr.')
local bid
for id, b in pairs(BEWERB_DB) do if b.citizenid == 'BEWERBER' then bid = id end end
pruefe(okB and bid and BEWERB_DB[bid].nummer == '555-2' and BEWERB_DB[bid].titel == 'Barista', 'Bewerbung mit Nummer und Titel gespeichert: ' .. tostring(mB))
pruefe(#PUSH == 1 and PUSH[1].src == 1 and PUSH[1].text:find('Barista'), 'Inhaber bekommt Mitteilung aufs Handy')
local mailChef = false
for _, m in ipairs(MAILS) do if m.cid == 'CHEF' and m.betreff:find('Bewerbung') then mailChef = true end end
pruefe(mailChef, 'Inhaber bekommt Mail (auch offline)')
pruefe(select(1, bewirb(2, sid, 'Noch einmal dieselbe Stelle – das soll nicht doppelt gehen, bitte.')) == false, 'doppelte Bewerbung abgelehnt')
pruefe(select(1, bewirb(1, sid, 'Der Chef bewirbt sich in seiner eigenen Firma, das ergibt keinen Sinn.')) == false, 'Mitglieder bewerben sich nicht')
local andere = {}
for id, x in pairs(STELLEN_DB) do if x.firma == C.id and id ~= sid then andere[#andere + 1] = id end end
bewirb(2, andere[1], 'Zweite Bewerbung bei derselben Firma auf eine andere Stelle, ab 18 Uhr.')
bewirb(2, andere[2], 'Dritte Bewerbung bei derselben Firma auf eine andere Stelle, ab 18 Uhr.')
pruefe(select(1, bewirb(2, andere[3], 'Vierte Bewerbung – mehr als drei offene gleichzeitig sind nicht erlaubt.')) == false, 'höchstens 3 offene Bewerbungen je Person')

-- Entscheiden
local l = rufe(1, 'stellen.liste', C.id)
pruefe(l.ok and #l.daten.bewerbungen == 3 and #l.daten.rollen >= 3, 'Firma sieht Bewerbungen und Rollen')
local n0 = #MAILS
a = rufe(1, 'bewerbung.entscheiden', C.id, { id = bid, status = 'gespraech', antwort = 'Komm morgen um 19 Uhr vorbei.' })
pruefe(a.ok and BEWERB_DB[bid].status == 'gespraech' and #MAILS == n0 + 1 and MAILS[#MAILS].text:find('19 Uhr') and MAILS[#MAILS].text:find('Café Vespucci'), 'Einladung per Mail mit Ort und Text')
a = rufe(1, 'bewerbung.entscheiden', C.id, { id = bid, status = 'angenommen' })
pruefe(a.ok and BEWERB_DB[bid].status == 'angenommen' and MAILS[#MAILS].betreff:find('Zusage'), 'Zusage per Mail')
pruefe(rufe(1, 'bewerbung.entscheiden', C.id, { id = bid, status = 'abgelehnt' }).ok == false, 'entschiedene Bewerbung bleibt entschieden')
pruefe(F.istMitglied('BEWERBER', C) == false, 'Zusage stellt nicht automatisch ein (Einstellung im Büro)')
pruefe(rufe(1, 'bewerbung.entscheiden', C.id, { id = bid, status = 'hack' }).ok == false, 'ungültiger Status abgelehnt')

-- Zurückziehen, Schließen
local meine = EXPORTIERT.MeineBewerbungen(2)
pruefe(#meine == 3 and meine[1].firmaName == 'Café Sonnenschein', 'Person sieht ihre Bewerbungen')
local zweite
for id, b in pairs(BEWERB_DB) do if b.citizenid == 'BEWERBER' and b.stelle == andere[1] then zweite = id end end
pruefe(EXPORTIERT.BewerbungZurueckziehen(2, zweite) and BEWERB_DB[zweite].status == 'zurueckgezogen', 'Bewerbung zurückgezogen')
pruefe(select(1, EXPORTIERT.BewerbungZurueckziehen(3, bid)) == false, 'fremde Bewerbung nicht zurückziehbar')
local dritte
for id, b in pairs(BEWERB_DB) do if b.citizenid == 'BEWERBER' and b.stelle == andere[2] then dritte = id end end
a = rufe(1, 'stellen.schliessen', C.id, { id = andere[2] })
pruefe(a.ok and STELLEN_DB[andere[2]].status == 'geschlossen' and BEWERB_DB[dritte].status == 'abgelehnt', 'Stelle geschlossen → offene Bewerbung bekommt Absage')
pruefe(select(1, bewirb(3, andere[2], 'Bewerbung auf eine geschlossene Stelle darf nicht durchgehen.')) == false, 'geschlossene Stelle: keine Bewerbung')

-- Handy: nur freigegebene Aktionen
local hb = handy(1, 'handy.betrieb', C.id)
pruefe(hb.ok and hb.daten.personal and hb.daten.konto and hb.daten.bewerbungen == 0, 'Handy: Übersicht Mein Betrieb')
pruefe(handy(1, 'finanzen.auszahlen', C.id, { betrag = 100 }).ok == false, 'Handy: Geld bewegen gesperrt')
pruefe(handy(1, 'personal.entlassen', C.id, {}).ok == false, 'Handy: Personalaktionen gesperrt')
pruefe(handy(2, 'stellen.liste', C.id).ok == false, 'Handy: fremde Firma gesperrt')
pruefe(handy(1, 'stellen.liste', C.id).ok, 'Handy: Bewerbungen ansehen erlaubt')

-- Auflösung: Anzeigen schließen, offene Bewerbungen absagen
bewirb(3, andere[3], 'Ich möchte gern bei euch anfangen, abends und am Wochenende.')
F.aufloesen(C, 'Test', true)
local offen = 0
for _, x in pairs(STELLEN_DB) do if x.firma == C.id and x.status == 'offen' then offen = offen + 1 end end
local z
for _, b in pairs(BEWERB_DB) do if b.citizenid == 'ZWEITER' then z = b end end
pruefe(offen == 0 and z and z.status == 'abgelehnt', 'Auflösung: Anzeigen zu, Bewerbung abgesagt')
Stellen.cache = nil
local drin = false
for _, x in ipairs(EXPORTIERT.Verzeichnis()) do if x.id == C.id then drin = true end end
pruefe(not drin, 'aufgelöste Firma nicht im Verzeichnis')

-- Wartung löscht alte erledigte Bewerbungen
for _, b in pairs(BEWERB_DB) do b.zeit = os.time() - 61 * 86400 end
local w = Wartung.runde()
local rest = 0
for _ in pairs(BEWERB_DB) do rest = rest + 1 end
pruefe(w.bewerbungen >= 4 and rest == 0, 'Wartung: erledigte Bewerbungen nach 60 Tagen gelöscht')

return ok, nicht, meldungen
