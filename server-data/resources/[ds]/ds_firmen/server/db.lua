-- Datenbank: Basistabellen und versionierte Migrationen (nur hinzufügend; Version in ds_firmen_schema).
-- Vor einem Update: scripts/backup-db.sh. Jeder Schritt ist wiederholbar geschrieben (IF NOT EXISTS / Spalte nur, wenn sie fehlt).
DB = { bereit = false, fehler = nil }

local function spalteDa(tab, spalte)
    return (MySQL.scalar.await('SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?', { tab, spalte }) or 0) > 0
end
local function indexDa(tab, name)
    return (MySQL.scalar.await('SELECT COUNT(*) FROM information_schema.STATISTICS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND INDEX_NAME = ?', { tab, name }) or 0) > 0
end
local function spalte(tab, name, def)
    if not spalteDa(tab, name) then MySQL.query.await(('ALTER TABLE `%s` ADD COLUMN `%s` %s'):format(tab, name, def)) end
end
local function dec(s) if not s or s == '' then return nil end local ok, v = pcall(json.decode, s) return ok and v or nil end

local function basis()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_firmen_standorte` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `name` varchar(100) NOT NULL,
            `typ` varchar(30) NOT NULL,
            `preis` int(11) NOT NULL DEFAULT 0,
            `pacht` int(11) NOT NULL DEFAULT 0,
            `punkte` longtext DEFAULT NULL,
            `shop` varchar(40) DEFAULT NULL,
            PRIMARY KEY (`id`),
            UNIQUE KEY `shop` (`shop`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_firmen` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `standort` int(11) NOT NULL,
            `name` varchar(60) NOT NULL,
            `typ` varchar(30) NOT NULL,
            `inhaber` varchar(50) NOT NULL,
            `inhaber_name` varchar(100) NOT NULL,
            `offen` tinyint(1) NOT NULL DEFAULT 0,
            `daten` longtext DEFAULT NULL,
            `faellig` int(11) NOT NULL DEFAULT 0,
            `rueckstand` int(11) NOT NULL DEFAULT 0,
            `erstellt` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`),
            UNIQUE KEY `standort` (`standort`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_firmen_mitglieder` (
            `firma` int(11) NOT NULL,
            `citizenid` varchar(50) NOT NULL,
            `name` varchar(100) NOT NULL,
            `rang` int(11) NOT NULL DEFAULT 1,
            PRIMARY KEY (`firma`, `citizenid`),
            KEY `citizenid` (`citizenid`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
end

local MIGRATIONEN = {
    -- 1: Audit-Log
    function()
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_audit` (
                `id` int(11) NOT NULL AUTO_INCREMENT,
                `firma` int(11) DEFAULT NULL,
                `akteur` varchar(50) NOT NULL,
                `akteur_name` varchar(100) NOT NULL,
                `aktion` varchar(60) NOT NULL,
                `details` longtext DEFAULT NULL,
                `zeit` timestamp NOT NULL DEFAULT current_timestamp(),
                PRIMARY KEY (`id`),
                KEY `firma_zeit` (`firma`, `zeit`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
    end,
    -- 2: Firma: Branche, Status, Sitz, Profil, eindeutiger Name; Standort optional (Firmen ohne Gewerbefläche)
    function()
        spalte('ds_firmen', 'name_norm', 'varchar(60) DEFAULT NULL')
        spalte('ds_firmen', 'branche', 'varchar(30) DEFAULT NULL')
        spalte('ds_firmen', 'rechtsform', "varchar(12) NOT NULL DEFAULT 'einzel'")
        spalte('ds_firmen', 'status', "varchar(12) NOT NULL DEFAULT 'aktiv'")
        spalte('ds_firmen', 'sitz_art', "varchar(12) NOT NULL DEFAULT 'standort'")
        spalte('ds_firmen', 'sitz_ref', 'varchar(30) DEFAULT NULL')
        spalte('ds_firmen', 'profil', 'longtext DEFAULT NULL')
        MySQL.query.await('ALTER TABLE `ds_firmen` MODIFY `standort` int(11) DEFAULT NULL')
        -- bestehende Firmen: Branche = Typ, Vergleichsname setzen (Dubletten bekommen „#id“, damit der Index klappt)
        local belegt = {}
        for _, r in ipairs(MySQL.query.await('SELECT id, name, typ, branche FROM ds_firmen ORDER BY id') or {}) do
            local norm = Validierung.normName(r.name)
            if norm == '' or belegt[norm] then norm = ('%s#%d'):format(norm, r.id) end
            belegt[norm] = true
            MySQL.update.await('UPDATE ds_firmen SET name_norm = ?, branche = COALESCE(branche, ?) WHERE id = ?', { norm:sub(1, 60), r.typ, r.id })
        end
        if not indexDa('ds_firmen', 'name_norm') then MySQL.query.await('ALTER TABLE `ds_firmen` ADD UNIQUE KEY `name_norm` (`name_norm`)') end
        if not indexDa('ds_firmen', 'status') then MySQL.query.await('ALTER TABLE `ds_firmen` ADD KEY `status` (`status`)') end
    end,
    -- 3: Rollen als Tabelle (Rechte neu und granular), Mitglieder mit Rolle und Status; Übernahme aus daten.raenge
    function()
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_rollen` (
                `id` int(11) NOT NULL AUTO_INCREMENT,
                `firma` int(11) NOT NULL,
                `rang` int(11) NOT NULL DEFAULT 1,
                `name` varchar(40) NOT NULL,
                `lohn` int(11) NOT NULL DEFAULT 0,
                `rechte` longtext DEFAULT NULL,
                `alles` tinyint(1) NOT NULL DEFAULT 0,
                PRIMARY KEY (`id`),
                KEY `firma` (`firma`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
        spalte('ds_firmen_mitglieder', 'rolle_id', 'int(11) DEFAULT NULL')
        spalte('ds_firmen_mitglieder', 'status', "varchar(12) NOT NULL DEFAULT 'aktiv'")
        spalte('ds_firmen_mitglieder', 'seit', 'timestamp NOT NULL DEFAULT current_timestamp()')
        local bekannt = RechteLib.bekannt(Config.RechteKatalog)
        for _, f in ipairs(MySQL.query.await('SELECT id, daten FROM ds_firmen') or {}) do
            local schon = MySQL.scalar.await('SELECT COUNT(*) FROM ds_firmen_rollen WHERE firma = ?', { f.id }) or 0
            if schon == 0 then
                local d = dec(f.daten) or {}
                local raenge = type(d.raenge) == 'table' and #d.raenge > 0 and d.raenge or Config.StandardRaenge
                local idVon = {}
                for i, r in ipairs(raenge) do
                    local rechte = RechteLib.bereinigen(RechteLib.ausAlt(r.rechte, Config.RechteAlt), bekannt)
                    idVon[i] = MySQL.insert.await('INSERT INTO ds_firmen_rollen (firma, rang, name, lohn, rechte, alles) VALUES (?, ?, ?, ?, ?, 0)',
                        { f.id, i, tostring(r.name or ('Rang ' .. i)):sub(1, 40), math.floor(tonumber(r.lohn) or 0), json.encode(rechte) })
                end
                for _, m in ipairs(MySQL.query.await('SELECT citizenid, rang FROM ds_firmen_mitglieder WHERE firma = ?', { f.id }) or {}) do
                    local rid = idVon[m.rang] or idVon[1]
                    MySQL.update.await('UPDATE ds_firmen_mitglieder SET rolle_id = ? WHERE firma = ? AND citizenid = ?', { rid, f.id, m.citizenid })
                end
            end
        end
    end,
    -- 4: Finanzjournal, Tageslimit je Rolle, neue Rechte für bestehende Rollen (Config.RechteErgaenzung)
    function()
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_buchungen` (
                `id` int(11) NOT NULL AUTO_INCREMENT,
                `firma` int(11) NOT NULL,
                `richtung` varchar(3) NOT NULL,
                `betrag` int(11) NOT NULL,
                `steuer` int(11) NOT NULL DEFAULT 0,
                `kategorie` varchar(20) NOT NULL,
                `gegen_typ` varchar(10) DEFAULT NULL,
                `gegen_id` varchar(50) DEFAULT NULL,
                `gegen_name` varchar(100) DEFAULT NULL,
                `zweck` varchar(160) DEFAULT NULL,
                `schluessel` varchar(80) DEFAULT NULL,
                `status` varchar(14) NOT NULL DEFAULT 'offen',
                `akteur` varchar(50) DEFAULT NULL,
                `akteur_name` varchar(100) DEFAULT NULL,
                `zeit` timestamp NOT NULL DEFAULT current_timestamp(),
                PRIMARY KEY (`id`),
                UNIQUE KEY `schluessel` (`schluessel`),
                KEY `firma_zeit` (`firma`, `zeit`),
                KEY `firma_kategorie` (`firma`, `kategorie`),
                KEY `firma_akteur` (`firma`, `akteur`, `zeit`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
        spalte('ds_firmen_rollen', 'limit_tag', ('int(11) NOT NULL DEFAULT %d'):format(Config.LimitStandard))
        local bekannt = RechteLib.bekannt(Config.RechteKatalog)
        for _, r in ipairs(MySQL.query.await('SELECT id, rechte FROM ds_firmen_rollen') or {}) do
            local alt = dec(r.rechte) or {}
            local neu = RechteLib.ergaenzen(alt, Config.RechteErgaenzung[4], bekannt)
            if table.concat(neu, ',') ~= table.concat(RechteLib.bereinigen(alt, bekannt), ',') then MySQL.update.await('UPDATE ds_firmen_rollen SET rechte = ? WHERE id = ?', { json.encode(neu), r.id }) end
        end
    end,
    -- 5: Kunden und Lieferanten
    function()
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_kontakte` (
                `id` int(11) NOT NULL AUTO_INCREMENT,
                `firma` int(11) NOT NULL,
                `typ` varchar(10) NOT NULL,
                `ref` varchar(50) NOT NULL,
                `name` varchar(100) NOT NULL,
                `telefon` varchar(20) DEFAULT NULL,
                `notiz` varchar(300) DEFAULT NULL,
                `kunde` tinyint(1) NOT NULL DEFAULT 1,
                `lieferant` tinyint(1) NOT NULL DEFAULT 0,
                `status` varchar(12) NOT NULL DEFAULT 'aktiv',
                `erstellt` timestamp NOT NULL DEFAULT current_timestamp(),
                PRIMARY KEY (`id`),
                UNIQUE KEY `firma_ref` (`firma`, `typ`, `ref`),
                KEY `firma` (`firma`, `status`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
    end,
    -- 6: Angebote (Positionen als JSON, Summe rechnet der Server)
    function()
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_angebote` (
                `id` int(11) NOT NULL AUTO_INCREMENT,
                `firma` int(11) NOT NULL,
                `kontakt` int(11) NOT NULL,
                `titel` varchar(80) NOT NULL,
                `positionen` longtext NOT NULL,
                `summe` int(11) NOT NULL,
                `status` varchar(12) NOT NULL DEFAULT 'entwurf',
                `gueltig_bis` int(11) NOT NULL DEFAULT 0,
                `auftrag` int(11) DEFAULT NULL,
                `erstellt_von` varchar(100) NOT NULL,
                `erstellt` timestamp NOT NULL DEFAULT current_timestamp(),
                PRIMARY KEY (`id`),
                KEY `firma_status` (`firma`, `status`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
    end,
    -- 7: Aufträge mit Verlauf
    function()
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_auftraege` (
                `id` int(11) NOT NULL AUTO_INCREMENT,
                `firma` int(11) NOT NULL,
                `kontakt` int(11) DEFAULT NULL,
                `angebot` int(11) DEFAULT NULL,
                `titel` varchar(80) NOT NULL,
                `beschreibung` varchar(500) DEFAULT NULL,
                `positionen` longtext DEFAULT NULL,
                `summe` int(11) NOT NULL DEFAULT 0,
                `status` varchar(16) NOT NULL DEFAULT 'offen',
                `zugewiesen` varchar(50) DEFAULT NULL,
                `zugewiesen_name` varchar(100) DEFAULT NULL,
                `faellig` int(11) DEFAULT NULL,
                `rechnung` int(11) DEFAULT NULL,
                `erstellt_von` varchar(100) NOT NULL,
                `erstellt` timestamp NOT NULL DEFAULT current_timestamp(),
                `geaendert` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
                PRIMARY KEY (`id`),
                KEY `firma_status` (`firma`, `status`),
                KEY `firma_zugewiesen` (`firma`, `zugewiesen`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_auftraege_verlauf` (
                `id` int(11) NOT NULL AUTO_INCREMENT,
                `auftrag` int(11) NOT NULL,
                `von` varchar(16) DEFAULT NULL,
                `nach` varchar(16) NOT NULL,
                `akteur_name` varchar(100) NOT NULL,
                `notiz` varchar(300) DEFAULT NULL,
                `zeit` timestamp NOT NULL DEFAULT current_timestamp(),
                PRIMARY KEY (`id`),
                KEY `auftrag` (`auftrag`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
    end,
    -- 8: Filialen – jede Gewerbefläche kennt ihre Firma (Hauptsitz bleibt zusätzlich in ds_firmen.standort)
    function()
        spalte('ds_firmen_standorte', 'besitzer', 'int(11) DEFAULT NULL')
        if not indexDa('ds_firmen_standorte', 'besitzer') then MySQL.query.await('ALTER TABLE `ds_firmen_standorte` ADD KEY `besitzer` (`besitzer`)') end
        MySQL.update.await([[UPDATE ds_firmen_standorte s JOIN ds_firmen f ON f.standort = s.id AND f.status = 'aktiv' SET s.besitzer = f.id WHERE s.besitzer IS NULL]])
    end,
    -- 9: Artikelstamm (Preise aus daten.preise übernommen) und Lagerjournal; neue Rechte für bestehende Rollen
    function()
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_artikel` (
                `id` int(11) NOT NULL AUTO_INCREMENT,
                `firma` int(11) NOT NULL,
                `item` varchar(60) NOT NULL,
                `vk` int(11) DEFAULT NULL,
                `b2b` int(11) DEFAULT NULL,
                `ek` int(11) DEFAULT NULL,
                `mindest` int(11) NOT NULL DEFAULT 0,
                PRIMARY KEY (`id`),
                UNIQUE KEY `firma_item` (`firma`, `item`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_lagerjournal` (
                `id` int(11) NOT NULL AUTO_INCREMENT,
                `firma` int(11) NOT NULL,
                `standort` int(11) DEFAULT NULL,
                `item` varchar(60) NOT NULL,
                `menge` int(11) NOT NULL,
                `art` varchar(20) NOT NULL,
                `ref` varchar(60) DEFAULT NULL,
                `akteur` varchar(50) DEFAULT NULL,
                `akteur_name` varchar(100) DEFAULT NULL,
                `zeit` timestamp NOT NULL DEFAULT current_timestamp(),
                PRIMARY KEY (`id`),
                KEY `firma_zeit` (`firma`, `zeit`),
                KEY `firma_standort_item` (`firma`, `standort`, `item`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
        for _, f in ipairs(MySQL.query.await("SELECT id, daten FROM ds_firmen WHERE status = 'aktiv'") or {}) do
            local d = dec(f.daten) or {}
            for item, preis in pairs(type(d.preise) == 'table' and d.preise or {}) do
                if type(item) == 'string' and tonumber(preis) and tonumber(preis) > 0 then
                    MySQL.insert.await('INSERT IGNORE INTO ds_firmen_artikel (firma, item, vk) VALUES (?, ?, ?)', { f.id, item:sub(1, 60), math.floor(tonumber(preis)) })
                end
            end
        end
        local bekannt = RechteLib.bekannt(Config.RechteKatalog)
        for _, r in ipairs(MySQL.query.await('SELECT id, rechte FROM ds_firmen_rollen') or {}) do
            local alt = dec(r.rechte) or {}
            local neu = RechteLib.ergaenzen(alt, Config.RechteErgaenzung[9], bekannt)
            if table.concat(neu, ',') ~= table.concat(RechteLib.bereinigen(alt, bekannt), ',') then MySQL.update.await('UPDATE ds_firmen_rollen SET rechte = ? WHERE id = ?', { json.encode(neu), r.id }) end
        end
    end,
    -- 10: Bestellungen zwischen Firmen
    function()
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_bestellungen` (
                `id` int(11) NOT NULL AUTO_INCREMENT,
                `kaeufer` int(11) NOT NULL,
                `kaeufer_standort` int(11) NOT NULL,
                `lieferant` int(11) NOT NULL,
                `positionen` longtext NOT NULL,
                `summe` int(11) NOT NULL,
                `status` varchar(12) NOT NULL DEFAULT 'offen',
                `rechnung` int(11) DEFAULT NULL,
                `notiz` varchar(200) DEFAULT NULL,
                `erstellt_von` varchar(100) NOT NULL,
                `erstellt` timestamp NOT NULL DEFAULT current_timestamp(),
                `geaendert` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
                PRIMARY KEY (`id`),
                KEY `kaeufer_status` (`kaeufer`, `status`),
                KEY `lieferant_status` (`lieferant`, `status`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
    end,
    -- 11: Fuhrpark (Fahrzeuge aus player_vehicles, die der Firma gehören)
    function()
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_fahrzeuge` (
                `fahrzeug` int(11) NOT NULL,
                `firma` int(11) NOT NULL,
                `kennzeichen` varchar(12) NOT NULL,
                `modell` varchar(60) NOT NULL,
                `bezeichnung` varchar(100) DEFAULT NULL,
                `zugewiesen` varchar(50) DEFAULT NULL,
                `zugewiesen_name` varchar(100) DEFAULT NULL,
                `herkunft` varchar(12) NOT NULL DEFAULT 'kauf',
                `erstellt` timestamp NOT NULL DEFAULT current_timestamp(),
                PRIMARY KEY (`fahrzeug`),
                KEY `firma` (`firma`),
                KEY `kennzeichen` (`kennzeichen`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
    end,
    -- 12: Gastronomie (Speisekarte im Artikelstamm, Bons) und Logistik (Frachtaufträge); neue Rechte
    function()
        spalte('ds_firmen_artikel', 'karte', 'tinyint(1) NOT NULL DEFAULT 0')
        spalte('ds_firmen_artikel', 'kategorie', 'varchar(20) DEFAULT NULL')
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_bons` (
                `id` int(11) NOT NULL AUTO_INCREMENT,
                `firma` int(11) NOT NULL,
                `standort` int(11) NOT NULL,
                `tisch` int(11) NOT NULL,
                `gast` varchar(50) DEFAULT NULL,
                `gast_name` varchar(100) DEFAULT NULL,
                `positionen` longtext NOT NULL,
                `summe` int(11) NOT NULL,
                `status` varchar(14) NOT NULL DEFAULT 'offen',
                `bereit` longtext DEFAULT NULL,
                `kellner` varchar(50) DEFAULT NULL,
                `kellner_name` varchar(100) DEFAULT NULL,
                `koch_name` varchar(100) DEFAULT NULL,
                `rechnung` int(11) DEFAULT NULL,
                `erstellt` timestamp NOT NULL DEFAULT current_timestamp(),
                `geaendert` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
                PRIMARY KEY (`id`),
                KEY `firma_status` (`firma`, `status`),
                KEY `tisch` (`firma`, `standort`, `tisch`, `status`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_fracht` (
                `id` int(11) NOT NULL AUTO_INCREMENT,
                `bestellung` int(11) NOT NULL,
                `lieferant` int(11) NOT NULL,
                `quelle` int(11) NOT NULL,
                `kaeufer` int(11) NOT NULL,
                `ziel` int(11) NOT NULL,
                `spedition` int(11) NOT NULL,
                `preis` int(11) NOT NULL,
                `status` varchar(14) NOT NULL DEFAULT 'angefragt',
                `fahrer` varchar(50) DEFAULT NULL,
                `fahrer_name` varchar(100) DEFAULT NULL,
                `rechnung` int(11) DEFAULT NULL,
                `erstellt` timestamp NOT NULL DEFAULT current_timestamp(),
                `geaendert` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
                PRIMARY KEY (`id`),
                KEY `spedition_status` (`spedition`, `status`),
                KEY `bestellung` (`bestellung`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
        local bekannt = RechteLib.bekannt(Config.RechteKatalog)
        for _, r in ipairs(MySQL.query.await('SELECT id, rechte FROM ds_firmen_rollen') or {}) do
            local alt = dec(r.rechte) or {}
            local neu = RechteLib.ergaenzen(alt, Config.RechteErgaenzung[12], bekannt)
            if table.concat(neu, ',') ~= table.concat(RechteLib.bereinigen(alt, bekannt), ',') then MySQL.update.await('UPDATE ds_firmen_rollen SET rechte = ? WHERE id = ?', { json.encode(neu), r.id }) end
        end
    end,
    -- 13: Übernehmbare Job-Betriebe (Betreiber), Dienst mit Qbox-Job auf Zeit, Rang im Betrieb je Rolle; neue Rechte
    function()
        spalte('ds_firmen_rollen', 'job_grad', 'int(11) DEFAULT NULL')
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_betriebe` (
                `betrieb` varchar(40) NOT NULL,
                `firma` int(11) NOT NULL,
                `preis` int(11) NOT NULL DEFAULT 0,
                `seit` timestamp NOT NULL DEFAULT current_timestamp(),
                PRIMARY KEY (`betrieb`),
                KEY `firma` (`firma`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
        -- Wer im Betrieb Dienst hat, bekommt den Qbox-Job auf Zeit; vorher_job stellt ihn nach Dienstende, Absturz oder Neustart wieder her
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_betriebsdienst` (
                `citizenid` varchar(50) NOT NULL,
                `betrieb` varchar(40) NOT NULL,
                `firma` int(11) NOT NULL,
                `job` varchar(50) NOT NULL,
                `vorher_job` varchar(50) NOT NULL DEFAULT 'unemployed',
                `beginn` timestamp NOT NULL DEFAULT current_timestamp(),
                PRIMARY KEY (`citizenid`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
        local bekannt = RechteLib.bekannt(Config.RechteKatalog)
        for _, r in ipairs(MySQL.query.await('SELECT id, rechte FROM ds_firmen_rollen') or {}) do
            local alt = dec(r.rechte) or {}
            local neu = RechteLib.ergaenzen(alt, Config.RechteErgaenzung[13], bekannt)
            if table.concat(neu, ',') ~= table.concat(RechteLib.bereinigen(alt, bekannt), ',') then MySQL.update.await('UPDATE ds_firmen_rollen SET rechte = ? WHERE id = ?', { json.encode(neu), r.id }) end
        end
    end,
    -- 14: Ruf, NPC-Aufträge mit Wochentopf, Kredite (Firmen und Personen), Anteile mit Handelsbuch; neue Rechte
    function()
        spalte('ds_firmen', 'ruf', ('int(11) NOT NULL DEFAULT %d'):format(Config.Ruf.start))
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_npc` (
                `id` int(11) NOT NULL AUTO_INCREMENT,
                `firma` int(11) NOT NULL,
                `art` varchar(20) NOT NULL,
                `titel` varchar(100) NOT NULL,
                `schritte` longtext NOT NULL,
                `preis` int(11) NOT NULL,
                `frist` int(11) NOT NULL,
                `status` varchar(14) NOT NULL DEFAULT 'angeboten',
                `fahrer` varchar(50) DEFAULT NULL,
                `fahrer_name` varchar(100) DEFAULT NULL,
                `angenommen` int(11) DEFAULT NULL,
                `bis` int(11) NOT NULL,
                `bezahlt` int(11) NOT NULL DEFAULT 0,
                `erledigt` int(11) DEFAULT NULL,
                `erstellt` timestamp NOT NULL DEFAULT current_timestamp(),
                PRIMARY KEY (`id`),
                KEY `firma_status` (`firma`, `status`),
                KEY `fahrer_status` (`fahrer`, `status`),
                KEY `status_bis` (`status`, `bis`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_npc_topf` (
                `woche` varchar(8) NOT NULL,
                `summe` int(11) NOT NULL DEFAULT 0,
                PRIMARY KEY (`woche`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_kredite` (
                `id` int(11) NOT NULL AUTO_INCREMENT,
                `schuldner_typ` varchar(6) NOT NULL,
                `schuldner` varchar(50) NOT NULL,
                `name` varchar(100) NOT NULL,
                `antragsteller` varchar(50) NOT NULL,
                `betrag` int(11) NOT NULL,
                `wochen` int(11) NOT NULL,
                `zins` int(11) NOT NULL,
                `rate` int(11) NOT NULL,
                `rest` int(11) NOT NULL,
                `gezahlt` int(11) NOT NULL DEFAULT 0,
                `faellig` int(11) NOT NULL DEFAULT 0,
                `mahnstufe` int(11) NOT NULL DEFAULT 0,
                `status` varchar(14) NOT NULL DEFAULT 'pruefung',
                `zweck` varchar(120) DEFAULT NULL,
                `entschieden_von` varchar(100) DEFAULT NULL,
                `erstellt` timestamp NOT NULL DEFAULT current_timestamp(),
                PRIMARY KEY (`id`),
                KEY `schuldner` (`schuldner_typ`, `schuldner`, `status`),
                KEY `status_faellig` (`status`, `faellig`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_anteile` (
                `firma` int(11) NOT NULL,
                `citizenid` varchar(50) NOT NULL,
                `name` varchar(100) NOT NULL,
                `anteile` int(11) NOT NULL,
                PRIMARY KEY (`firma`, `citizenid`),
                KEY `citizenid` (`citizenid`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_anteil_handel` (
                `id` int(11) NOT NULL AUTO_INCREMENT,
                `firma` int(11) NOT NULL,
                `von` varchar(50) NOT NULL,
                `an` varchar(50) NOT NULL,
                `anteile` int(11) NOT NULL,
                `preis` int(11) NOT NULL,
                `zeit` timestamp NOT NULL DEFAULT current_timestamp(),
                PRIMARY KEY (`id`),
                KEY `firma` (`firma`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
        local bekannt = RechteLib.bekannt(Config.RechteKatalog)
        for _, r in ipairs(MySQL.query.await('SELECT id, rechte FROM ds_firmen_rollen') or {}) do
            local alt = dec(r.rechte) or {}
            local neu = RechteLib.ergaenzen(alt, Config.RechteErgaenzung[14], bekannt)
            if table.concat(neu, ',') ~= table.concat(RechteLib.bereinigen(alt, bekannt), ',') then MySQL.update.await('UPDATE ds_firmen_rollen SET rechte = ? WHERE id = ?', { json.encode(neu), r.id }) end
        end
    end,
    -- 15: Lieferverträge (Bestellungen kennen ihren Vertrag), Bewertungen durch Spieler; neue Rechte
    function()
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_vertraege` (
                `id` int(11) NOT NULL AUTO_INCREMENT,
                `kaeufer` int(11) NOT NULL,
                `kaeufer_standort` int(11) NOT NULL,
                `lieferant` int(11) NOT NULL,
                `item` varchar(60) NOT NULL,
                `menge` int(11) NOT NULL,
                `preis` int(11) NOT NULL,
                `rhythmus` int(11) NOT NULL,
                `wochen` int(11) NOT NULL,
                `strafe` int(11) NOT NULL DEFAULT 0,
                `status` varchar(12) NOT NULL DEFAULT 'angeboten',
                `naechste` int(11) NOT NULL DEFAULT 0,
                `bis` int(11) NOT NULL DEFAULT 0,
                `bestellung` int(11) DEFAULT NULL,
                `frist` int(11) NOT NULL DEFAULT 0,
                `lieferungen` int(11) NOT NULL DEFAULT 0,
                `ausfaelle` int(11) NOT NULL DEFAULT 0,
                `erstellt_von` varchar(100) NOT NULL,
                `erstellt` timestamp NOT NULL DEFAULT current_timestamp(),
                PRIMARY KEY (`id`),
                KEY `kaeufer` (`kaeufer`, `status`),
                KEY `lieferant` (`lieferant`, `status`),
                KEY `status_naechste` (`status`, `naechste`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
        spalte('ds_firmen_bestellungen', 'vertrag', 'int(11) DEFAULT NULL')
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_bewertungen` (
                `id` int(11) NOT NULL AUTO_INCREMENT,
                `firma` int(11) NOT NULL,
                `citizenid` varchar(50) NOT NULL,
                `name` varchar(100) NOT NULL,
                `sterne` tinyint(1) NOT NULL,
                `text` varchar(300) DEFAULT NULL,
                `anlass` varchar(60) DEFAULT NULL,
                `zeit` int(11) NOT NULL,
                PRIMARY KEY (`id`),
                KEY `firma_zeit` (`firma`, `zeit`),
                KEY `citizen_firma` (`citizenid`, `firma`, `zeit`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_bewertung_anlass` (
                `firma` int(11) NOT NULL,
                `citizenid` varchar(50) NOT NULL,
                `anlass` varchar(60) NOT NULL,
                `bis` int(11) NOT NULL,
                PRIMARY KEY (`firma`, `citizenid`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
        local bekannt = RechteLib.bekannt(Config.RechteKatalog)
        for _, r in ipairs(MySQL.query.await('SELECT id, rechte FROM ds_firmen_rollen') or {}) do
            local alt = dec(r.rechte) or {}
            local neu = RechteLib.ergaenzen(alt, Config.RechteErgaenzung[15], bekannt)
            if table.concat(neu, ',') ~= table.concat(RechteLib.bereinigen(alt, bekannt), ',') then MySQL.update.await('UPDATE ds_firmen_rollen SET rechte = ? WHERE id = ?', { json.encode(neu), r.id }) end
        end
    end,
    -- 16: Inbetriebnahme – Standorte als Entwurf (aus Vorlagen oder neu angelegt), Freigabe erst nach Prüfung der Punkte
    function()
        spalte('ds_firmen_standorte', 'status', "varchar(10) NOT NULL DEFAULT 'bereit'")
        spalte('ds_firmen_standorte', 'vorlage', 'varchar(40) DEFAULT NULL')
        spalte('ds_firmen_standorte', 'notiz', 'varchar(200) DEFAULT NULL')
        if not indexDa('ds_firmen_standorte', 'vorlage') then MySQL.query.await('ALTER TABLE `ds_firmen_standorte` ADD UNIQUE KEY `vorlage` (`vorlage`)') end
    end,
    -- 17: Stellenanzeigen und Bewerbungen (Handy-App „Firmen“, Website)
    function()
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_stellen` (
                `id` int(11) NOT NULL AUTO_INCREMENT,
                `firma` int(11) NOT NULL,
                `titel` varchar(60) NOT NULL,
                `text` varchar(1000) NOT NULL,
                `rolle` int(11) DEFAULT NULL,
                `status` varchar(12) NOT NULL DEFAULT 'offen',
                `erstellt` int(11) NOT NULL,
                `erstellt_von` varchar(100) NOT NULL,
                PRIMARY KEY (`id`),
                KEY `firma_status` (`firma`, `status`),
                KEY `status` (`status`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_bewerbungen` (
                `id` int(11) NOT NULL AUTO_INCREMENT,
                `stelle` int(11) NOT NULL,
                `firma` int(11) NOT NULL,
                `citizenid` varchar(50) NOT NULL,
                `titel` varchar(60) NOT NULL,
                `name` varchar(100) NOT NULL,
                `nummer` varchar(20) DEFAULT NULL,
                `text` text NOT NULL,
                `status` varchar(14) NOT NULL DEFAULT 'offen',
                `antwort` varchar(300) DEFAULT NULL,
                `zeit` int(11) NOT NULL,
                `bearbeitet` int(11) DEFAULT NULL,
                `bearbeitet_von` varchar(100) DEFAULT NULL,
                PRIMARY KEY (`id`),
                KEY `firma_status` (`firma`, `status`),
                KEY `citizen_status` (`citizenid`, `status`),
                KEY `stelle` (`stelle`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
    end,
    -- 18: Ingame-Testprotokoll (/testprotokoll, Phase 12)
    function()
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_testprotokoll` (
                `punkt` varchar(8) NOT NULL,
                `status` varchar(10) NOT NULL,
                `notiz` varchar(300) DEFAULT NULL,
                `tester` varchar(100) NOT NULL,
                `zeit` int(11) NOT NULL,
                PRIMARY KEY (`punkt`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
    end,
    -- 19: Status „fehlgeschlagen“ (14 Zeichen) passte nicht in varchar(12) – abgebrochene Gründungen blieben auf „gruendung“
    --     hängen und sperrten ihren Namen. Spalte verbreitern, hängende Gründungen freigeben (beim Start läuft keine).
    function()
        MySQL.query.await("ALTER TABLE `ds_firmen` MODIFY `status` varchar(16) NOT NULL DEFAULT 'aktiv'")
        MySQL.update.await("UPDATE ds_firmen SET status = 'fehlgeschlagen', name_norm = NULL, standort = NULL WHERE status = 'gruendung'")
    end,
    -- 20: Tore an Gewerbeflächen (Rolltore, Einfahrten) – eigene Spalte, weil punkte nur Koordinaten enthält
    function()
        spalte('ds_firmen_standorte', 'tore', 'longtext DEFAULT NULL')
    end,
    -- 21: Gründungskredit (Kreditart) und Gründungszuschuss (einmalig je Charakter)
    function()
        spalte('ds_kredite', 'art', 'varchar(12) DEFAULT NULL')
        MySQL.query.await([[
            CREATE TABLE IF NOT EXISTS `ds_firmen_zuschuss` (
                `citizenid` varchar(50) NOT NULL,
                `firma` int(11) NOT NULL,
                `betrag` int(11) NOT NULL,
                `zeit` int(11) NOT NULL,
                PRIMARY KEY (`citizenid`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
    end,
}

function DB.start()
    local ok, err = pcall(function()
        basis()
        MySQL.query.await('CREATE TABLE IF NOT EXISTS `ds_firmen_schema` (`id` tinyint(1) NOT NULL, `version` int(11) NOT NULL, PRIMARY KEY (`id`)) ENGINE=InnoDB')
        local version = MySQL.scalar.await('SELECT version FROM ds_firmen_schema WHERE id = 1')
        if not version then
            MySQL.insert.await('INSERT INTO ds_firmen_schema (id, version) VALUES (1, 0)')
            version = 0
        end
        if version < #MIGRATIONEN then
            print(('^3[ds_firmen] Datenbank wird aktualisiert (Version %d → %d). Backup: scripts/backup-db.sh^0'):format(version, #MIGRATIONEN))
        end
        for i = version + 1, #MIGRATIONEN do
            MIGRATIONEN[i]()
            MySQL.update.await('UPDATE ds_firmen_schema SET version = ? WHERE id = 1', { i })
            print(('^2[ds_firmen] Migration %d ausgeführt.^0'):format(i))
        end
    end)
    if not ok then
        DB.fehler = tostring(err)
        print(('^1[ds_firmen] Datenbank-Migration fehlgeschlagen: %s – Firmen werden NICHT geladen. Bitte melden, nichts von Hand ändern.^0'):format(DB.fehler))
        return false
    end
    DB.bereit = true
    return true
end

DB.zielVersion = #MIGRATIONEN
