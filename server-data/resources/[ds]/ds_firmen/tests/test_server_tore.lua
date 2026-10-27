-- Tests: Tore an Gewerbeflächen – eintragen (Recht standorte.verwalten / Team), Abstand, Doppelte, Schalten nur für Mitglieder
local ok, nicht, meldungen = 0, 0, {}
local function pruefe(bed, text) if bed then ok = ok + 1 else nicht = nicht + 1 meldungen[#meldungen + 1] = text end end
local F = Firmen
F.geladen = true
ADMINS = { [60] = true }
local amt = Standorte.gewerbeamtOrt()
local function punkte(x) local p = { x = x, y = 5, z = 0 } return { theke = p, lager = { x = x + 5, y = 5, z = 0 }, buero = p, station = p } end
F.standorte[951] = { id = 951, name = 'Imbiss Toreck', typ = 'imbiss', preis = 0, pacht = 0, punkte = punkte(500) }
F.standorte[952] = { id = 952, name = 'Imbiss Nachbar', typ = 'imbiss', preis = 0, pacht = 0, punkte = punkte(900) }
spieler(41, 'TORCHEF', 1000000) POS[41] = vec3(amt.x, amt.y, amt.z)
local _, r = Gruendung.gruenden(41, { branche = 'imbiss', name = 'Torgrill', sitz = 'standort', standort = 951, startkapital = 20000 })
local f = F.liste[type(r) == 'table' and r.id or -1]
if not f then return 0, 1, { 'Gründung fehlgeschlagen: ' .. tostring(r) } end
local s = F.standorte[951]
spieler(42, 'TORAZUBI', 0) POS[42] = POS[41]
Personal.einstellen(41, f, 42)
spieler(43, 'FREMD', 0)
spieler(60, 'TEAM', 0)

local tor = { model = 12345, x = 510, y = 8, z = 0 }
POS[41], POS[42], POS[43], POS[60] = vec3(505, 6, 0), vec3(505, 6, 0), vec3(505, 6, 0), vec3(505, 6, 0)

-- Eintragen
pruefe(Tore.eintragen(42, s, tor) == false, 'Mitarbeiter ohne standorte.verwalten darf kein Tor eintragen')
pruefe(Tore.eintragen(43, s, tor) == false, 'Fremder darf kein Tor eintragen')
local a, am = Tore.eintragen(41, s, tor)
pruefe(a and #s.tore == 1 and s.tore[1].zu == true, 'Inhaber trägt Tor ein (abgeschlossen): ' .. tostring(am))
pruefe(Tore.eintragen(41, s, tor) == false, 'gleiches Tor nicht doppelt')
pruefe(Tore.eintragen(41, s, { model = 1, x = 600, y = 8, z = 0 }) == false, 'Tor zu weit von der Fläche abgelehnt')
pruefe(Tore.eintragen(41, s, { model = 1, x = 540, y = 8, z = 0 }) == false, 'Spieler zu weit vom Tor abgelehnt')
POS[41] = vec3(900, 6, 0)
pruefe(select(2, Tore.eintragen(41, F.standorte[952], { model = 12345, x = 905, y = 8, z = 0 })) ~= nil and not F.standorte[952].tore, 'fremde Fläche: nicht erlaubt')
POS[41] = vec3(505, 6, 0)
pruefe(Tore.eintragen(60, s, { model = 777, x = 503, y = 2, z = 0 }), 'Team darf Tore eintragen')

-- Schalten
pruefe(Tore.schalten(43, s, 1) == false and s.tore[1].zu == true, 'Fremder kann nicht öffnen')
local sOk = Tore.schalten(42, s, 1)
pruefe(sOk and s.tore[1].zu == false, 'Mitarbeiter öffnet das Tor')
POS[42] = vec3(560, 6, 0)
pruefe(Tore.schalten(42, s, 1) == false and s.tore[1].zu == false, 'außer Reichweite nicht schaltbar')

-- Ändern
pruefe(Tore.aendern(42, s, 1, 'umkehren') == false, 'Mitarbeiter darf nicht umkehren')
pruefe(Tore.aendern(41, s, 1, 'umkehren') and s.tore[1].umgekehrt == true, 'Inhaber kehrt Richtung um')
pruefe(Tore.aendern(41, s, 2, 'entfernen') and #s.tore == 1, 'Tor ausgetragen')
pruefe(F.oeffentlich(s).tore == s.tore, 'Tore gehen an die Clients (öffentliche Daten)')

return ok, nicht, meldungen
