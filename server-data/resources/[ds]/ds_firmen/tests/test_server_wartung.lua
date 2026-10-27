-- Tests Phase 9: geschützte Hintergrundtakte, Aufräumen bei Auflösung (Kredite, Kundenaufträge, Verträge, Bestellungen), Wartung, /firmenstatus
local ok, nicht, meldungen = 0, 0, {}
local function pruefe(bed, text) if bed then ok = ok + 1 else nicht = nicht + 1 meldungen[#meldungen + 1] = text end end
local F = Firmen
F.geladen = true
local amt = Standorte.gewerbeamtOrt()
local api = CALLBACKS['ds_firmen:server:api']
local function rufe(src, aktion, firma, daten) ZEIT_MS = (ZEIT_MS or 100000) + 5000 return api(src, aktion, firma, daten or {}) end
local function punkte(x) local p = { x = x, y = 0, z = 0 } return { theke = p, lager = p, buero = p, station = p } end
F.standorte[911] = { id = 911, name = 'Hof Paleto', typ = 'farm', preis = 0, pacht = 0, punkte = punkte(1000) }
F.standorte[912] = { id = 912, name = 'Mühle Paleto', typ = 'muehle', preis = 0, pacht = 0, punkte = punkte(2000) }
F.standorte[913] = { id = 913, name = 'Mühle Senora', typ = 'muehle', preis = 0, pacht = 0, punkte = punkte(4000) }
local function gruenden(src, cid, branche, name, standort)
    spieler(src, cid, 1000000) POS[src] = vec3(amt.x, amt.y, amt.z)
    local _, r = Gruendung.gruenden(src, { branche = branche, name = name, sitz = 'standort', standort = standort, startkapital = 20000 })
    local f = F.liste[type(r) == 'table' and r.id or -1]
    if f then f.daten.bcBis = os.time() + 3600 end
    return f
end

-- Takt: ein Fehler trifft nur ein Element, wird gezählt und gemeldet
local gesehen = {}
Takt.jeweils('Wartung', { 1, 2, 3 }, function(v) if v == 2 then error('kaputt') end gesehen[#gesehen + 1] = v end)
local tw = Takt.liste['Wartung']
pruefe(#gesehen == 2 and gesehen[2] == 3, 'Fehler in Element 2 stoppt Element 3 nicht')
pruefe(tw and tw.fehler == 1 and tw.letzterFehler:find('kaputt'), 'Fehler wird am Takt vermerkt')
local namen = {}
for _, t in ipairs(Takt.status()) do namen[t.name] = true end
pruefe(namen['Lohn'] and namen['Pacht'] and namen['Kreditraten'] and namen['Lieferverträge'] and namen['Kundenaufträge: Ablauf'] and namen['Betriebsdienst'] and namen['Wartung'],
    'alle Hintergrundschleifen laufen über Takt')

local H = gruenden(1, 'CID1', 'farm', 'Hof Abriss', 911)
local M = gruenden(2, 'CID2', 'muehle', 'Mühle Bleibt', 912)
if not (H and M) then return ok, nicht + 1, { 'Gründung fehlgeschlagen' } end

-- Lohnrunde: eine kaputte Dienstzeile (Rolle wirft) hält die anderen nicht auf
local rolleAlt = F.rolle
F.dienst[1], F.dienst[2] = H.id, M.id
F.rolle = function(src, f) if src == 1 then error('Rolle kaputt') end return rolleAlt(src, f) end
local fehlerVorher = Takt.liste['Lohn'].fehler
POS[2] = vec3(9000, 0, 0)
Personal.lohnRunde()
F.rolle = rolleAlt
-- Person 2 steht nicht am Arbeitsplatz → ihr Dienst endet; das beweist, dass sie nach dem Fehler bei Person 1 noch drankam
pruefe(Takt.liste['Lohn'].fehler == fehlerVorher + 1 and F.dienst[2] == nil and F.dienst[1] == H.id, 'Lohn: Fehler bei einer Person, die andere läuft weiter')
F.dienst[1], F.dienst[2] = nil, nil
POS[2] = vec3(amt.x, amt.y, amt.z)

-- Verkauf an die Stadt mit laufendem Kredit: gesperrt
KREDITE_DB[7001] = { id = 7001, schuldner_typ = 'firma', schuldner = tostring(H.id), name = H.name, antragsteller = 'CID1', betrag = 5000, wochen = 4, zins = 200,
    rate = 1300, rest = 5200, gezahlt = 0, faellig = os.time() + 86400, mahnstufe = 0, status = 'aktiv' }
local okV, mV = Gruendung.verkaufenStadt(1, H)
pruefe(okV == false and tostring(mV):find('Kredit'), 'Verkauf an die Stadt erst nach Tilgung: ' .. tostring(mV))
pruefe(F.liste[H.id] ~= nil, 'Firma besteht weiter')

-- Offene Vorgänge des Hofs: Kundenauftrag, Liefervertrag mit laufender Lieferung, Bestellung
NPC_DB[8001] = { id = 8001, firma = H.id, art = 'lieferung', titel = 'Test', schritte = '[]', preis = 100, frist = 30, status = 'angeboten', bis = os.time() + 600, bezahlt = 0 }
NPC_DB[8002] = { id = 8002, firma = H.id, art = 'lieferung', titel = 'Alt', schritte = '[]', preis = 100, frist = 30, status = 'erledigt', bis = os.time() - 40 * 86400, bezahlt = 100 }
INV[F.lagerId(H, F.standorte[911])] = { getreide = 200 }
Lager.artikelSpeichern(H, 'getreide', { b2b = 1 })
rufe(2, 'vertraege.anbieten', M.id, { lieferant = H.id, standort = 912, item = 'getreide', menge = 30, preis = 1, rhythmus = 1, wochen = 2, strafe = 50 })
local vid
for id, v in pairs(VERTRAEGE_DB) do if v.kaeufer == M.id then vid = id end end
rufe(1, 'vertraege.annehmen', H.id, { id = vid })
local v = VERTRAEGE_DB[vid]
local b = v and BESTELLUNGEN[v.bestellung]
pruefe(v and v.status == 'aktiv' and b and b.status == 'angenommen', 'Vertrag aktiv, Lieferung offen')

-- Auflösung durch das Team (Rest an den Inhaber): erst der Kredit, dann der Rest
local saldo = KONTEN['firma_' .. H.id]
local bankVorher = SPIELER[1].PlayerData.money.bank
F.aufloesen(H, 'Test', true, nil)
local kr = KREDITE_DB[7001]
pruefe(kr.status == 'getilgt' and kr.rest == 0 and kr.gezahlt == 5200, 'Kredit aus dem Firmenkonto abgelöst')
pruefe(SPIELER[1].PlayerData.money.bank - bankVorher == saldo - 5200, 'Inhaber bekommt nur den Rest nach Kredit: ' .. tostring(SPIELER[1].PlayerData.money.bank - bankVorher))
pruefe(NPC_DB[8001].status == 'abgebrochen', 'Kundenauftrag-Angebot entfällt')
pruefe(v.status == 'beendet' and v.frist == 0 and b.status == 'storniert', 'Vertrag beendet, Lieferung storniert')
local km = KONTEN['firma_' .. M.id]
Vertraege.takt()
pruefe(KONTEN['firma_' .. M.id] == km and v.ausfaelle == 0, 'keine Vertragsstrafe gegen die aufgelöste Firma')

-- Kredit größer als das Konto: Rest wird abgeschrieben, Inhaber bekommt nichts
local M2 = gruenden(3, 'CID3', 'muehle', 'Mühle Pleite', 913)
if M2 then
    KREDITE_DB[7002] = { id = 7002, schuldner_typ = 'firma', schuldner = tostring(M2.id), name = M2.name, antragsteller = 'CID3', betrag = 50000, wochen = 4, zins = 2000,
        rate = 13000, rest = 52000, gezahlt = 0, faellig = os.time() + 86400, mahnstufe = 0, status = 'aktiv' }
    local s2 = KONTEN['firma_' .. M2.id]
    local bank3 = SPIELER[3].PlayerData.money.bank
    F.aufloesen(M2, 'Test', true, nil)
    pruefe(KREDITE_DB[7002].status == 'abgeschrieben' and KREDITE_DB[7002].rest == 52000 - s2, 'Kredit teilweise abgelöst, Rest abgeschrieben')
    pruefe(SPIELER[3].PlayerData.money.bank == bank3, 'Inhaber bekommt kein Kreditgeld')
    pruefe(Kredite.rahmen('firma', M2.id) == 0, 'kein neuer Kredit')
else
    pruefe(false, 'zweite Mühle nicht gegründet (Fläche besetzt?)')
end

-- Wartung: Altfall (aufgelöste Firma mit offenem Angebot), alte Zeilen löschen
NPC_DB[8003] = { id = 8003, firma = H.id, art = 'lieferung', titel = 'Altfall', schritte = '[]', preis = 100, frist = 30, status = 'angeboten', bis = os.time() + 600, bezahlt = 0 }
ANLASS_DB['1:CIDX'] = { firma = M.id, citizenid = 'CIDX', anlass = 'Einkauf', bis = os.time() - 10 }
ANLASS_DB['1:CIDY'] = { firma = M.id, citizenid = 'CIDY', anlass = 'Einkauf', bis = os.time() + 1000 }
TOPF['2020-01'] = 5000
TOPF[os.date('%G-%V')] = 100
local e = Wartung.runde()
pruefe(NPC_DB[8003].status == 'abgebrochen' and e.waisen == 1, 'Altfall geschlossen')
pruefe(NPC_DB[8002] == nil and e.npc >= 1, 'alter Kundenauftrag gelöscht')
pruefe(ANLASS_DB['1:CIDX'] == nil and ANLASS_DB['1:CIDY'] ~= nil, 'nur abgelaufene Bewertungsanlässe gelöscht')
pruefe(TOPF['2020-01'] == nil and TOPF[os.date('%G-%V')] == 100, 'alte Wochen-Töpfe gelöscht, aktueller bleibt')
pruefe(Wartung.runde().waisen == 0, 'zweite Runde: nichts mehr offen')

-- /firmenstatus
local st = Wartung.status()
pruefe(#st.zeilen >= 9 and st.zeilen[1]:find('Version'), 'Status: Datenbank und Takte')
pruefe(st.probleme >= 1, 'Status meldet die Takt-Fehler aus diesem Test')
local gedruckt
local printAlt = print
print = function(t) gedruckt = t end
BEFEHLE.firmenstatus(0)
print = printAlt
pruefe(gedruckt and gedruckt:find('Lohn'), 'Konsole: /firmenstatus')

-- Sicherheit (Audit Phase 9)
local innen
local aussen = F.exklusiv('test:1', function() innen = { F.exklusiv('test:1', function() return true end) } return 'fertig' end)
pruefe(aussen == 'fertig' and innen[1] == false and F.sperren['test:1'] == nil, 'Sperre: zweiter Aufruf mit gleichem Schlüssel abgewiesen, danach frei')
pruefe(F.aufloesen(H, 'nochmal', true) == false, 'Auflösung läuft nur einmal (kein doppeltes Restguthaben)')
M.aufloesend = true
pruefe(F.firmaFuer(2, M.id) == nil, 'während der Auflösung keine API-Aufrufe für die Firma')
M.aufloesend = nil
pruefe(F.drossel(5, 'x', 1000) and not F.drossel(5, 'x', 1000), 'Drossel: zweiter Aufruf in derselben Sekunde abgewiesen')
ZEIT_MS = (ZEIT_MS or 100000) + 1500
pruefe(F.drossel(5, 'x', 1000), 'Drossel: nach der Wartezeit wieder frei')
pruefe(math.abs(Npc.hoechstpreis('water') - 14 / 24 * 3) < 0.01 and Npc.hoechstpreis('gibtsnicht') == Config.NPC.preisDeckel.sonstStueck,
    'Kundenauftrag: Stückpreis höchstens Großhandel × 3')
M.artikel = { water = { vk = 1000 } }
local npcAlt = Config.NPC.arten.ware.menge
Config.NPC.arten.ware.menge = { 10, 10 }
local nid = Npc.erzeugen(M, 'ware')
Config.NPC.arten.ware.menge = npcAlt
-- Grundbetrag + 10 Stück zum Höchstpreis (Großhandel × 3) × Aufschlag × Ruf – mit 1.000 $ je Wasser wären es über 11.000 $
local erwartet = (Config.NPC.arten.ware.preis + 10 * Npc.hoechstpreis('water') * Config.NPC.arten.ware.aufschlag) * Ruf.faktor(M)
pruefe(nid and math.abs(NPC_DB[nid].preis - erwartet) <= 10, 'Wasser zu 1.000 $ macht den Auftrag nicht teuer: ' .. tostring(nid and NPC_DB[nid].preis) .. ' ≈ ' .. math.floor(erwartet))
Anteile.cache[M.id] = { CIDA = { name = 'A', anteile = 100 }, CIDB = { name = 'B', anteile = 50 } }
spieler(21, 'CIDA', 0) spieler(22, 'CIDB', 0)
pruefe(Anteile.verteilen(M, 1500, 'Test') <= 1500, 'Ausschüttung nie mehr als der Betrag (auch bei zu vielen Anteilen)')
Anteile.cache[M.id] = nil
pruefe(Betriebe.freigeben('gibtsnicht', 'x') == false, 'Betrieb freigeben: zweiter Aufruf ohne Wirkung')
ANLASS_DB[M.id .. ':CID9'] = { firma = M.id, citizenid = 'CID9', anlass = 'Einkauf', bis = os.time() + 100 }
spieler(9, 'CID9', 0)
local b1 = Bewertungen.abgeben(9, M.id, 5, '')
local b2 = Bewertungen.abgeben(9, M.id, 5, '')
pruefe(b1 and not b2 and ANLASS_DB[M.id .. ':CID9'] == nil, 'Bewertung: ein Anlass, eine Bewertung')

return ok, nicht, meldungen
