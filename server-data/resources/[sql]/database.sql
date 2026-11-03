CREATE TABLE IF NOT EXISTS `qs_mlocreator_projects` (
  `id` VARCHAR(64) NOT NULL,
  `kind` VARCHAR(32) NOT NULL,
  `name` VARCHAR(128) NOT NULL,
  `author` VARCHAR(72) DEFAULT NULL,
  `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `summary` LONGTEXT DEFAULT NULL,
  `data` LONGTEXT NOT NULL,
  PRIMARY KEY (`id`, `kind`),
  KEY `idx_kind_updated` (`kind`, `updated_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Every setting edited in the studio's Settings panel. Only the fields that differ from the
-- shipped defaults get a row, so a reset is a DELETE and an update never wipes your tuning.
CREATE TABLE IF NOT EXISTS `qs_mlocreator_settings` (
  `skey` VARCHAR(64) NOT NULL,
  `value` LONGTEXT DEFAULT NULL,
  `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`skey`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
