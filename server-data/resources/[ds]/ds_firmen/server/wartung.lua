-- Wartung (Phase 9): offene Vorgänge aufgelöster Firmen schließen, alte Zeilen löschen, /firmenstatus fürs Team.
Wartung = { zuletzt = nil }
local F = Firmen
local W = Config.Wartung
local TAG = 86400

-- Aufgelöste Firmen, an denen noch offene Vorgänge hängen (Altfälle oder abgebrochene Auflösung)
local WAISEN = [[SELECT f.id FROM ds_firmen f WHERE f.status = 'aufgeloest' AND (
    EXISTS (SELECT 1 FROM ds_firmen_npc n WHERE n.firma = f.id AND n.status IN ('angeboten', 'angenommen'))
    OR EXISTS (SELECT 1 FROM ds_firmen_vertraege v WHERE (v.kaeufer = f.id OR v.lieferant = f.id) AND v.status IN ('angeboten', 'aktiv', 'gekuendigt'))
    OR EXISTS (SELECT 1 FROM ds_firmen_bestellungen b WHERE (b.kaeufer = f.id OR b.lieferant = f.id) AND b.status IN ('offen', 'angenommen'))
    OR EXISTS (SELECT 1 FROM ds_firmen_stellen st WHERE st.firma = f.id AND st.status = 'offen'))]]

---Offene Vorgänge einer aufgelösten Firma schließen → { npc, vertraege, bestellungen }
function Wartung.firmaAufgeloest(id)
    local r = { npc = 0, vertraege = 0, bestellungen = 0, bewerbungen = 0 }
    -- Verträge vor den Bestellungen: Frist auf 0, damit die stornierte Lieferung keine Vertragsstrafe auslöst
    for _, teil in ipairs({ { 'npc', Npc }, { 'vertraege', Vertraege }, { 'bestellungen', Einkauf }, { 'bewerbungen', Stellen } }) do
        local ok, n = pcall(teil[2].firmaAufgeloest, id)
        if ok then r[teil[1]] = n or 0 else FW.log(('Wartung Firma #%d (%s): %s'):format(id, teil[1], tostring(n))) end
    end
    return r
end

---Eine Wartungsrunde → Zusammenfassung
function Wartung.runde()
    local jetzt = os.time()
    local e = { waisen = 0, npc = 0, anlaesse = 0, topf = 0, bewerbungen = 0 }
    Takt.jeweils('Wartung', MySQL.query.await(WAISEN), function(row)
        local r = Wartung.firmaAufgeloest(row.id)
        e.waisen = e.waisen + r.npc + r.vertraege + r.bestellungen + r.bewerbungen
    end)
    e.npc = MySQL.update.await("DELETE FROM ds_firmen_npc WHERE status NOT IN ('angeboten', 'angenommen') AND bis < ?", { jetzt - W.npcTage * TAG }) or 0
    e.anlaesse = MySQL.update.await('DELETE FROM ds_firmen_bewertung_anlass WHERE bis < ?', { jetzt }) or 0
    -- erledigte Bewerbungen nach 60 Tagen (Text enthält persönliche Angaben)
    e.bewerbungen = MySQL.update.await("DELETE FROM ds_firmen_bewerbungen WHERE status NOT IN ('offen', 'gespraech') AND zeit < ?", { jetzt - 60 * TAG }) or 0
    -- Wochenschlüssel „JJJJ-WW“ sind als Text sortierbar
    e.topf = MySQL.update.await('DELETE FROM ds_firmen_npc_topf WHERE woche < ?', { os.date('%G-%V', jetzt - W.topfWochen * 7 * TAG) }) or 0
    Wartung.zuletzt = { zeit = jetzt, ergebnis = e }
    if e.waisen + e.npc + e.anlaesse + e.topf + e.bewerbungen > 0 then
        FW.log(('Wartung: %d offene Vorgänge aufgelöster Firmen geschlossen, gelöscht: %d alte Kundenaufträge, %d Bewertungsanlässe, %d Wochen-Töpfe, %d alte Bewerbungen')
            :format(e.waisen, e.npc, e.anlaesse, e.topf, e.bewerbungen))
    end
    return e
end

Takt.neu('Wartung', W.intervallStunden * 3600000, Wartung.runde, { sofort = true })

---------------------------------------------------------------------------
-- /firmenstatus (Team): Zustand der Hintergrundtakte, Datenbank, Waisen
---------------------------------------------------------------------------

local function alter(t)
    if not t or t == 0 then return 'nie' end
    local s = os.time() - t
    return s < 120 and ('vor %d s'):format(s) or s < 7200 and ('vor %d min'):format(s // 60) or ('vor %d h'):format(s // 3600)
end

---Zustand → { zeilen = { … }, probleme = n }
function Wartung.status()
    local zeilen, probleme = {}, 0
    local version = tonumber(MySQL.scalar.await('SELECT version FROM ds_firmen_schema WHERE id = 1')) or 0
    if version ~= DB.zielVersion or not DB.bereit then probleme = probleme + 1 end
    local dienst = 0
    for _ in pairs(F.dienst) do dienst = dienst + 1 end
    local firmen = 0
    for _ in pairs(F.liste) do firmen = firmen + 1 end
    zeilen[#zeilen + 1] = ('Datenbank: Version %d/%d%s · %d Firmen geladen · %d Personen im Dienst'):format(version, DB.zielVersion,
        DB.bereit and '' or (' · FEHLER: %s'):format(DB.fehler or 'nicht bereit'), firmen, dienst)
    for _, t in ipairs(Takt.status()) do
        -- überfällig: mehr als drei Intervalle (und 10 Minuten) ohne Lauf, obwohl die Firmen geladen sind
        local ueberfaellig = F.geladen and t.laeufe > 0 and os.time() - t.zuletzt > math.max(600, 3 * t.intervall / 1000)
        if t.fehler > 0 or ueberfaellig then probleme = probleme + 1 end
        zeilen[#zeilen + 1] = ('%s %s: %d Läufe, zuletzt %s, %d ms (max. %d ms)%s%s'):format(t.fehler > 0 and '[!]' or '   ', t.name, t.laeufe, alter(t.zuletzt),
            t.dauerMs, t.maxMs, t.fehler > 0 and (' · %d Fehler, zuletzt %s: %s'):format(t.fehler, alter(t.fehlerZeit), t.letzterFehler) or '',
            ueberfaellig and ' · ÜBERFÄLLIG' or '')
    end
    local u = Inbetrieb.uebersicht()
    if #u.maengel > 0 then probleme = probleme + 1 end
    zeilen[#zeilen + 1] = ('Standorte: %d freigegeben, %d Entwürfe, %d Vorlagen noch nicht importiert%s'):format(u.bereit, u.entwurf, u.vorlagen,
        #u.maengel > 0 and (' · Mängel: ' .. table.concat(u.maengel, '; ')) or '')
    local waisen = #(MySQL.query.await(WAISEN) or {})
    if waisen > 0 then probleme = probleme + 1 end
    zeilen[#zeilen + 1] = ('Aufgelöste Firmen mit offenen Vorgängen: %d%s'):format(waisen, waisen > 0 and ' (räumt die nächste Wartung auf)' or '')
    local w = Wartung.zuletzt
    zeilen[#zeilen + 1] = w and ('Letzte Wartung %s: %d Vorgänge geschlossen, %d Kundenaufträge, %d Anlässe, %d Töpfe gelöscht'):format(alter(w.zeit),
        w.ergebnis.waisen, w.ergebnis.npc, w.ergebnis.anlaesse, w.ergebnis.topf) or 'Wartung: noch nicht gelaufen'
    return { zeilen = zeilen, probleme = probleme }
end

lib.addCommand('firmenstatus', { help = 'Zustand von ds_firmen: Hintergrundtakte, Datenbank, Aufräumen (Team)' }, function(src)
    if src ~= 0 and not FW.istAdmin(src) then return FW.notify(src, 'Nicht erlaubt.', 'error') end
    local s = Wartung.status()
    print(('[ds_firmen] Status (%d Auffälligkeiten):\n  %s'):format(s.probleme, table.concat(s.zeilen, '\n  ')))
    if src ~= 0 then
        FW.notify(src, s.probleme == 0 and 'ds_firmen: alles in Ordnung (Details in der Serverkonsole).'
            or ('ds_firmen: %d Auffälligkeiten – Details in der Serverkonsole und im Log.'):format(s.probleme), s.probleme == 0 and 'success' or 'warning')
        if s.probleme > 0 then FW.log(('/firmenstatus von %s:\n%s'):format(FW.name(src), table.concat(s.zeilen, '\n')), { source = src }) end
    end
end)
