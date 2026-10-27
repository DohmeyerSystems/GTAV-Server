-- Tests: Statusmaschine Aufträge/Angebote, Positionen, Rechte-Ergänzung (Migration 4)
local ok, nicht, meldungen = 0, 0, {}
local function pruefe(bed, text) if bed then ok = ok + 1 else nicht = nicht + 1 meldungen[#meldungen + 1] = text end end
local SA = Status.Auftrag

pruefe(Status.pruefen(SA, 'offen', 'in_arbeit') ~= nil, 'offen → in Arbeit')
pruefe(Status.pruefen(SA, 'offen', 'bezahlt') == nil, 'offen → bezahlt verboten')
pruefe(Status.pruefen(SA, 'abgeschlossen', 'abgerechnet') == nil, 'abgerechnet nur per System')
pruefe(Status.pruefen(SA, 'abgeschlossen', 'abgerechnet', true) ~= nil, 'abgerechnet durch System')
pruefe(Status.pruefen(SA, 'abgerechnet', 'bezahlt', true) ~= nil, 'bezahlt durch System')
pruefe(Status.pruefen(SA, 'abgerechnet', 'storniert', true) == nil, 'abgerechnet nicht stornierbar (erst Rechnung stornieren)')
pruefe(Status.pruefen(SA, 'abnahme', 'abgeschlossen').recht == 'auftraege.abschliessen', 'Abschluss braucht Recht')
pruefe(Status.pruefen(SA, 'bezahlt', 'offen') == nil, 'bezahlt ist Endzustand')
pruefe(Status.pruefen(SA, 'gibtsnicht', 'offen') == nil, 'unbekannter Status')
local m = Status.moeglich(SA, 'abgeschlossen')
pruefe(#m == 1 and m[1].status == 'storniert', 'Knöpfe ohne System-Wechsel')
pruefe(Status.pruefen(Status.Angebot, 'entwurf', 'angenommen') == nil, 'Entwurf nicht direkt annehmen')
pruefe(Status.pruefen(Status.Angebot, 'gesendet', 'angenommen').recht == 'angebote.freigeben', 'Annahme braucht Freigabe-Recht')

local pos, summe = Status.positionen({ { text = 'Ölwechsel', menge = 1, preis = 120 }, { text = '  Filter   ', menge = 2, preis = 15 } }, 20)
pruefe(pos and summe == 150 and pos[2].text == 'Filter', 'Summe vom Server: ' .. tostring(summe))
pruefe(Status.positionen({ { text = 'X', menge = 1, preis = 5 } }, 20) == nil, 'zu kurze Beschreibung')
pruefe(Status.positionen({ { text = 'Teil', menge = 1.5, preis = 5 } }, 20) == nil, 'krumme Menge')
pruefe(Status.positionen({ { text = 'Teil', menge = 1, preis = -5 } }, 20) == nil, 'negativer Preis')
pruefe(Status.positionen({ { text = 'Teil', menge = 1, preis = 0 } }, 20) == nil, 'Summe 0')
pruefe(Status.positionen({}, 20) == nil, 'leer')
pruefe(Status.positionen({ { text = 'A1', menge = 1, preis = 1 }, { text = 'A2', menge = 1, preis = 1 } }, 1) == nil, 'zu viele Positionen')
pruefe(Status.positionen('quatsch', 20) == nil, 'kein Array')

local bekannt = RechteLib.bekannt(Config.RechteKatalog)
local neu = RechteLib.ergaenzen({ 'finanzen.konto', 'kasse.kassieren' }, Config.RechteErgaenzung[4], bekannt)
local set = {} for _, k in ipairs(neu) do set[k] = true end
pruefe(set['finanzen.auszahlen'] and set['rechnungen.bezahlen'] and set['rechnungen.erstellen'] and set['kasse.kassieren'], 'Ergänzung nach Regeln')
pruefe(not set['angebote.erstellen'], 'keine Rechte ohne Regel')
pruefe(#RechteLib.ergaenzen({ 'lager.ansehen' }, Config.RechteErgaenzung[4], bekannt) == 1, 'nichts dazu ohne Quelle')
local neu9 = RechteLib.ergaenzen({ 'lager.verwalten' }, Config.RechteErgaenzung[9], bekannt)
pruefe(#neu9 == 4, 'Phase 5: Lager-Rechte bleiben erhalten (entnehmen, Inventur, Bestellungen)')
for _, v in ipairs(Config.RollenVorlagen.standard) do
    pruefe(#RechteLib.bereinigen(v.rechte, bekannt) == #v.rechte, 'Vorlage nur bekannte Rechte: ' .. v.name)
end
for _, regeln in pairs(Config.RechteErgaenzung) do
    for quelle, liste in pairs(regeln) do
        pruefe(bekannt[quelle], 'Ergänzung kennt Quelle ' .. quelle)
        for _, k in ipairs(liste) do pruefe(bekannt[k], 'Ergänzung kennt Recht ' .. k) end
    end
end
for _, v in ipairs(Config.RollenVorlagen.dienstleister) do
    pruefe(#RechteLib.bereinigen(v.rechte, bekannt) == #v.rechte, 'Vorlage nur bekannte Rechte: ' .. v.name)
end

return ok, nicht, meldungen
