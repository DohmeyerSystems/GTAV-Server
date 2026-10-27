-- Aurelia-Life: Lese-Views für die Website (aurelia-life.de)
--
-- Die Website liest die Spieldatenbank NUR über diese Views. Sie enthalten ausschließlich unkritische Spalten
-- (keine Lizenzen, IPs, Citizen-IDs, Kontostände, Telefonnummern, Inhaber). Der Website-Nutzer bekommt nur
-- SELECT auf diese Views – nie auf die Tabellen selbst.
--
-- Einspielen: sudo ./scripts/setup-web-db.sh   (legt auch Nutzer, Web-Datenbank und Rechte an)
-- Erneut ausführen ist gefahrlos (CREATE OR REPLACE). Voraussetzung: Der Spielserver lief mindestens einmal mit
-- ds_firmen, ds_gangs und ds_handy, damit die Tabellen existieren.
-- Zuordnungen (Stadtteile, Farben, Branchen) stammen aus ds_karte/data/plz.json, ds_gangs/config.lua und
-- ds_firmen/config/branchen.lua – nach Änderungen dort dieses Skript neu erzeugen lassen.

-- Kennzahlen der Stadt (eine Zeile)
CREATE OR REPLACE SQL SECURITY DEFINER VIEW v_web_statistik AS
SELECT
    (SELECT COUNT(*) FROM players) AS einwohner,
    (SELECT COUNT(*) FROM player_vehicles) AS fahrzeuge,
    (SELECT COUNT(*) FROM ds_firmen WHERE status = 'aktiv') AS firmen,
    (SELECT COUNT(*) FROM ds_gangs) AS gangs,
    (SELECT COUNT(*) FROM ds_handy_news) AS artikel;

-- Weazel News: Artikel der Reporter (Autor = Name des Reporter-Charakters, bewusst öffentlich wie in einer Zeitung)
CREATE OR REPLACE SQL SECURITY DEFINER VIEW v_web_news AS
SELECT
    n.id,
    n.titel,
    n.`text`,
    n.autor_name,
    n.eil = 1 AS eilmeldung,
    n.medium IS NOT NULL AS hat_bild,
    FROM_UNIXTIME(n.zeit) AS veroeffentlicht
FROM ds_handy_news n;

-- Fotos zu News-Artikeln (Data-URL, nur Bilder, die zu einem Artikel gehören)
CREATE OR REPLACE SQL SECURITY DEFINER VIEW v_web_news_bilder AS
SELECT n.id AS artikel, m.bild
FROM ds_handy_news n
JOIN ds_handy_medien m ON m.id = n.medium;

-- Firmen der Stadt: Name, Branche, Standort, geöffnet ja/nein (nur aktive; braucht ds_firmen ab Version 2)
CREATE OR REPLACE SQL SECURITY DEFINER VIEW v_web_firmen AS
SELECT
    f.id,
    f.name,
    COALESCE(f.branche, f.typ) AS typ,
    CASE COALESCE(f.branche, f.typ)
            WHEN 'laden' THEN 'Laden / Supermarkt'
            WHEN 'imbiss' THEN 'Imbiss / Restaurant'
            WHEN 'cafe' THEN 'Café'
            WHEN 'bar' THEN 'Bar / Club'
            WHEN 'baeckerei' THEN 'Bäckerei'
            WHEN 'brauerei' THEN 'Brauerei'
            WHEN 'weingut' THEN 'Weingut'
            WHEN 'elektronik' THEN 'Elektronik / Handyladen'
            WHEN 'dienstleister' THEN 'Dienstleister'
            WHEN 'kurier' THEN 'Kurierdienst'
            WHEN 'sicherheit' THEN 'Sicherheitsunternehmen'
            WHEN 'event' THEN 'Eventmanagement'
            WHEN 'werbung' THEN 'Werbe- und Medienagentur'
            WHEN 'foto' THEN 'Fotograf / Fotostudio'
            WHEN 'reinigung' THEN 'Gebäudereinigung / Hausmeisterservice'
            WHEN 'it' THEN 'IT-Dienstleister'
            ELSE COALESCE(f.branche, f.typ)
        END AS branche,
    s.name AS standort,
    f.offen = 1 AS geoeffnet
FROM ds_firmen f
LEFT JOIN ds_firmen_standorte s ON s.id = f.standort
WHERE f.status = 'aktiv';

-- Gangs: Name, Kürzel, Farbe, Gründung (keine Kasse, kein Konzept, keine Mitglieder)
CREATE OR REPLACE SQL SECURITY DEFINER VIEW v_web_gangs AS
SELECT
    g.name AS id,
    g.label,
    g.kuerzel,
    CASE g.farbe
            WHEN 'gruen' THEN '#2fbf4a'
            WHEN 'lila' THEN '#9b4dd6'
            WHEN 'gelb' THEN '#f2c418'
            WHEN 'blau' THEN '#2f7fe0'
            WHEN 'rot' THEN '#d6312f'
            WHEN 'orange' THEN '#f07c19'
            WHEN 'tuerkis' THEN '#1fc2b8'
            WHEN 'pink' THEN '#e84fa6'
            WHEN 'weiss' THEN '#f2f2f2'
            WHEN 'schwarz' THEN '#2a2a2a'
            ELSE '#888888'
        END AS farbe,
    FROM_UNIXTIME(g.erstellt) AS gegruendet
FROM ds_gangs g;

-- Gebiete: je Stadtteil die stärkste Gang, wenn sie das Gebiet besitzt (Einfluss >= 40, wie im Spiel)
CREATE OR REPLACE SQL SECURITY DEFINER VIEW v_web_gebiete AS
SELECT
    e.zone,
    CASE e.zone
            WHEN 'DAVIS' THEN 'Davis'
            WHEN 'STRAW' THEN 'Strawberry'
            WHEN 'CHAMH' THEN 'Chamberlain Hills'
            WHEN 'RANCHO' THEN 'Rancho'
            WHEN 'BANNING' THEN 'Banning'
            WHEN 'CYPRE' THEN 'Cypress Flats'
            WHEN 'EBURO' THEN 'El Burro Heights'
            WHEN 'MURRI' THEN 'Murrieta Heights'
            WHEN 'LMESA' THEN 'La Mesa'
            WHEN 'MIRR' THEN 'Mirror Park'
            WHEN 'EAST_V' THEN 'East Vinewood'
            WHEN 'ELYSIAN' THEN 'Elysian Island'
            WHEN 'TEXTI' THEN 'Textile City'
            WHEN 'KOREAT' THEN 'Little Seoul'
            WHEN 'VESP' THEN 'Vespucci'
            WHEN 'VCANA' THEN 'Vespucci Canals'
            WHEN 'BEACH' THEN 'Vespucci Beach'
            WHEN 'DELPE' THEN 'Del Perro'
            WHEN 'SANDY' THEN 'Sandy Shores'
            WHEN 'GRAPES' THEN 'Grapeseed'
            WHEN 'PALETO' THEN 'Paleto Bay'
            WHEN 'SLAB' THEN 'Stab City'
            WHEN 'HARMO' THEN 'Harmony'
            ELSE e.zone
        END AS stadtteil,
    e.gang,
    g.label AS gang_label,
    CASE g.farbe
            WHEN 'gruen' THEN '#2fbf4a'
            WHEN 'lila' THEN '#9b4dd6'
            WHEN 'gelb' THEN '#f2c418'
            WHEN 'blau' THEN '#2f7fe0'
            WHEN 'rot' THEN '#d6312f'
            WHEN 'orange' THEN '#f07c19'
            WHEN 'tuerkis' THEN '#1fc2b8'
            WHEN 'pink' THEN '#e84fa6'
            WHEN 'weiss' THEN '#f2f2f2'
            WHEN 'schwarz' THEN '#2a2a2a'
            ELSE '#888888'
        END AS farbe,
    ROUND(e.wert) AS einfluss
FROM ds_gang_einfluss e
JOIN ds_gangs g ON g.name = e.gang
WHERE e.wert >= 40
  AND e.wert = (SELECT MAX(e2.wert) FROM ds_gang_einfluss e2 WHERE e2.zone = e.zone);
