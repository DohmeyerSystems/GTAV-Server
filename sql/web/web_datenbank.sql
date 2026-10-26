-- Aurelia-Life: eigene Datenbank der Website (getrennt von der Spieldatenbank)
-- Hier schreibt die Website (z. B. Whitelist-Bewerbungen). Einspielen über: sudo ./scripts/setup-web-db.sh

CREATE DATABASE IF NOT EXISTS `aurelia_web` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `aurelia_web`.`web_bewerbungen` (
    `id` int(11) NOT NULL AUTO_INCREMENT,
    `discord_name` varchar(64) NOT NULL,
    `alter_jahre` tinyint(3) unsigned NOT NULL,
    `erfahrung` text NOT NULL,
    `charakteridee` text NOT NULL,
    `regelwerk_gelesen` tinyint(1) NOT NULL DEFAULT 0,
    `status` enum('offen','angenommen','abgelehnt') NOT NULL DEFAULT 'offen',
    `notiz_team` text DEFAULT NULL,
    `erstellt_am` timestamp NOT NULL DEFAULT current_timestamp(),
    `bearbeitet_am` timestamp NULL DEFAULT NULL,
    PRIMARY KEY (`id`),
    KEY `status` (`status`, `erstellt_am`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
