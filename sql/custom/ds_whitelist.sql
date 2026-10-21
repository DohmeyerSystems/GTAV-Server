-- ds_whitelist: Account-Whitelist
CREATE TABLE IF NOT EXISTS `ds_whitelist` (
  `identifier` varchar(80) NOT NULL,
  `added_by` varchar(80) DEFAULT NULL,
  `note` varchar(255) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
