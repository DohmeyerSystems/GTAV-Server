ALTER TABLE
    `players`
ADD
    IF NOT EXISTS `inside` VARCHAR(50) NULL DEFAULT '';

CREATE TABLE IF NOT EXISTS `houselocations` (
	`id` INT(11) NOT NULL AUTO_INCREMENT,
	`name` VARCHAR(255) NOT NULL DEFAULT '' COLLATE 'latin1_swedish_ci',
	`label` VARCHAR(255) NULL DEFAULT NULL COLLATE 'latin1_swedish_ci',
	`coords` TEXT NULL DEFAULT NULL COLLATE 'latin1_swedish_ci',
	`owned` TINYINT(2) NULL DEFAULT NULL,
	`price` INT(11) NULL DEFAULT NULL,
	`defaultPrice` INT(11) NULL DEFAULT NULL,
	`tier` TINYINT(2) NULL DEFAULT NULL,
	`garage` TEXT NULL DEFAULT NULL COLLATE 'latin1_swedish_ci',
	`garageShell` TEXT NULL DEFAULT NULL COLLATE 'latin1_swedish_ci',
	`creator` VARCHAR(50) NULL DEFAULT NULL COLLATE 'latin1_swedish_ci',
	`mlo` TEXT NULL DEFAULT NULL COLLATE 'latin1_swedish_ci',
	`ipl` TEXT NULL DEFAULT NULL COLLATE 'latin1_swedish_ci',
	`console` INT(11) NULL DEFAULT NULL,
	`board` TEXT NULL DEFAULT NULL COLLATE 'latin1_swedish_ci',
	`for_sale` INT(11) NULL DEFAULT '1',
	`extra_imgs` TEXT NULL DEFAULT NULL COLLATE 'latin1_swedish_ci',
	`description` TEXT NOT NULL DEFAULT '' COLLATE 'latin1_swedish_ci',
	`creatorJob` VARCHAR(50) NULL DEFAULT NULL COLLATE 'latin1_swedish_ci',
	`blip` TEXT NULL DEFAULT NULL COLLATE 'latin1_swedish_ci',
	`upgrades` TEXT NULL DEFAULT NULL COLLATE 'latin1_swedish_ci',
	`apartmentCount` INT(11) NULL DEFAULT NULL,
	PRIMARY KEY (`name`) USING BTREE,
	INDEX `name` (`name`) USING BTREE,
	INDEX `id` (`id`) USING BTREE
)
COLLATE='utf8mb4_general_ci'
ENGINE=InnoDB
AUTO_INCREMENT=1
;

CREATE TABLE IF NOT EXISTS `player_houses` (
	`id` INT(255) NOT NULL AUTO_INCREMENT,
	`house` VARCHAR(50) NULL DEFAULT NULL COLLATE 'utf8mb4_general_ci',
	`citizenid` VARCHAR(50) NULL DEFAULT NULL COLLATE 'utf8mb4_general_ci',
	`owner` VARCHAR(60) NULL DEFAULT NULL COLLATE 'utf8mb4_general_ci',
	`keyholders` TEXT NULL DEFAULT NULL COLLATE 'utf8mb4_general_ci',
	`stash` TEXT NULL DEFAULT NULL COLLATE 'utf8mb4_general_ci',
	`outfit` TEXT NULL DEFAULT NULL COLLATE 'utf8mb4_general_ci',
	`logout` TEXT NULL DEFAULT NULL COLLATE 'utf8mb4_general_ci',
	`decorateStash` TEXT NULL DEFAULT NULL COLLATE 'utf8mb4_general_ci',
	`charge` TEXT NULL DEFAULT NULL COLLATE 'utf8mb4_general_ci',
	`credit` VARCHAR(50) NULL DEFAULT NULL COLLATE 'utf8mb4_general_ci',
	`creditPrice` VARCHAR(50) NULL DEFAULT NULL COLLATE 'utf8mb4_general_ci',
	`console` TEXT NULL DEFAULT NULL COLLATE 'utf8mb4_general_ci',
	`decorateCoords` TEXT NULL DEFAULT NULL COLLATE 'utf8mb4_general_ci',
	`rented` INT(11) NULL DEFAULT NULL,
	`rentPrice` INT(11) NULL DEFAULT NULL,
	`rentable` INT(11) NULL DEFAULT NULL,
	`purchasable` INT(11) NULL DEFAULT NULL,
	`vaultCodes` TEXT NULL DEFAULT NULL COLLATE 'utf8mb4_general_ci',
	PRIMARY KEY (`id`) USING BTREE,
	INDEX `house` (`house`) USING BTREE,
	INDEX `owner` (`owner`) USING BTREE,
	INDEX `citizenid` (`citizenid`) USING BTREE
)
COLLATE='utf8mb4_general_ci'
ENGINE=InnoDB
AUTO_INCREMENT=3
;



CREATE TABLE IF NOT EXISTS `house_rents` (
	`id` INT(11) NOT NULL AUTO_INCREMENT,
	`house` VARCHAR(50) NOT NULL DEFAULT '' COLLATE 'utf8mb4_general_ci',
	`identifier` VARCHAR(80) NOT NULL DEFAULT '' COLLATE 'utf8mb4_general_ci',
	`payed` INT(11) NOT NULL DEFAULT '0',
	`date` TIMESTAMP NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
	PRIMARY KEY (`id`) USING BTREE
) COLLATE = 'utf8mb4_general_ci' ENGINE = InnoDB AUTO_INCREMENT = 1;

CREATE TABLE IF NOT EXISTS `house_objects` (
	`id` INT(11) NOT NULL AUTO_INCREMENT,
	`creator` VARCHAR(50) NOT NULL DEFAULT '0' COLLATE 'latin1_swedish_ci',
	`model` VARCHAR(50) NOT NULL DEFAULT '0' COLLATE 'latin1_swedish_ci',
	`coords` TEXT NOT NULL COLLATE 'latin1_swedish_ci',
	`house` VARCHAR(80) NULL DEFAULT NULL COLLATE 'latin1_swedish_ci',
	`construction` VARCHAR(50) NULL DEFAULT NULL COLLATE 'latin1_swedish_ci',
	`created` TIMESTAMP NULL DEFAULT current_timestamp(),
	PRIMARY KEY (`id`) USING BTREE
)
COLLATE='latin1_swedish_ci'
ENGINE=InnoDB
AUTO_INCREMENT=1
;


ALTER TABLE `house_objects`
	ADD IF NOT EXISTS `construction` VARCHAR(50) NULL DEFAULT NULL,
	ADD IF NOT EXISTS `created` TIMESTAMP NULL DEFAULT current_timestamp()
;

CREATE TABLE IF NOT EXISTS `house_plants` (
	`id` int(11) NOT NULL AUTO_INCREMENT,
	`building` varchar(50) DEFAULT NULL,
	`stage` varchar(50) DEFAULT 'stage-a',
	`sort` varchar(50) DEFAULT NULL,
	`gender` varchar(50) DEFAULT NULL,
	`food` int(11) DEFAULT 100,
	`health` int(11) DEFAULT 100,
	`progress` int(11) DEFAULT 0,
	`coords` text DEFAULT NULL,
	`plantid` varchar(50) DEFAULT NULL,
	PRIMARY KEY (`id`),
	KEY `building` (`building`),
	KEY `plantid` (`plantid`)
) ENGINE = InnoDB AUTO_INCREMENT = 1 DEFAULT CHARSET = utf8mb4;

CREATE TABLE IF NOT EXISTS `house_meta_keys` (
	`id` INT(11) NOT NULL AUTO_INCREMENT,
	`house` VARCHAR(255) NOT NULL,
	`key_id` VARCHAR(255) NOT NULL,
	`owner_identifier` VARCHAR(255) NOT NULL,
	`created_at` TIMESTAMP NULL DEFAULT current_timestamp(),
	PRIMARY KEY (`id`) USING BTREE,
	UNIQUE INDEX `key_id` (`key_id`) USING BTREE,
	INDEX `idx_house` (`house`) USING BTREE,
	INDEX `idx_key_id` (`key_id`) USING BTREE
)
COLLATE='utf8mb3_general_ci'
ENGINE=InnoDB
;

CREATE TABLE IF NOT EXISTS `house_junk` (
	`id` INT(11) NOT NULL AUTO_INCREMENT,
	`house` VARCHAR(255) NOT NULL,
	`model` VARCHAR(255) NOT NULL,
	`coords` LONGTEXT NULL DEFAULT NULL,
	`created_at` TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP(),
	PRIMARY KEY (`id`) USING BTREE,
	INDEX `idx_house` (`house`) USING BTREE
)
COLLATE='utf8mb4_unicode_ci'
ENGINE=InnoDB
AUTO_INCREMENT=1
;

CREATE TABLE IF NOT EXISTS `house_player_garbage` (
	`identifier` VARCHAR(60) NOT NULL,
	`amount` INT(11) NOT NULL DEFAULT 0,
	PRIMARY KEY (`identifier`) USING BTREE
)
COLLATE='utf8mb4_unicode_ci'
ENGINE=InnoDB
;

ALTER TABLE `player_houses`
    CHANGE COLUMN IF EXISTS `identifier`  `owner` VARCHAR(60) NULL DEFAULT NULL COLLATE 'utf8mb4_general_ci';

-- Widen owner for long identifiers (e.g. license: + 40 hex = 48); VARCHAR(46) truncated without STRICT mode
ALTER TABLE `player_houses`
    MODIFY COLUMN `owner` VARCHAR(60) NULL DEFAULT NULL COLLATE 'utf8mb4_general_ci';

UPDATE `player_houses`
SET `owner` = `citizenid`
WHERE LENGTH(`owner`) = 46
  AND `citizenid` COLLATE utf8mb4_general_ci LIKE CONCAT(`owner`, '%') COLLATE utf8mb4_general_ci;

-- Explicit collation: QBox creates `players` as utf8mb4_unicode_ci, player_houses is utf8mb4_general_ci
UPDATE `player_houses` ph
JOIN `players` p ON p.`citizenid` COLLATE utf8mb4_general_ci LIKE CONCAT(ph.`owner`, '%') COLLATE utf8mb4_general_ci
SET ph.`owner` = p.`citizenid`
WHERE LENGTH(ph.`owner`) = 46;

ALTER TABLE `houselocations`
	ADD IF NOT EXISTS `blip` TEXT NULL DEFAULT NULL,
	ADD IF NOT EXISTS `upgrades` TEXT NULL DEFAULT NULL,
	ADD IF NOT EXISTS `apartmentCount` TEXT NULL DEFAULT NULL,
	ADD IF NOT EXISTS `creatorGotMoney` TINYINT(1) NOT NULL DEFAULT '0',
	ADD IF NOT EXISTS `permissions` LONGTEXT NULL DEFAULT NULL,
	ADD IF NOT EXISTS `paymentMethod` VARCHAR(50) NULL DEFAULT NULL,
	ADD IF NOT EXISTS `photos` TEXT NULL DEFAULT NULL
;

ALTER TABLE `houselocations` ADD COLUMN IF NOT EXISTS `doorbellSound` VARCHAR(50) DEFAULT NULL AFTER `paymentMethod`;

ALTER TABLE `player_houses`
	ADD IF NOT EXISTS `rented` INT(11) NULL DEFAULT NULL,
	ADD IF NOT EXISTS `rentPrice` INT(11) NULL DEFAULT NULL,
	ADD IF NOT EXISTS `rentable` INT(11) NULL DEFAULT NULL,
	ADD IF NOT EXISTS `purchasable` INT(11) NULL DEFAULT NULL,
	ADD IF NOT EXISTS `console` TEXT NULL DEFAULT NULL,
	ADD IF NOT EXISTS `decorateCoords` TEXT NULL DEFAULT NULL,
	ADD IF NOT EXISTS `vaultCodes` TEXT NULL DEFAULT NULL
;

ALTER TABLE `houselocations`
	DROP IF EXISTS `houseID`
;
	

ALTER TABLE `player_houses`
	DROP IF EXISTS `houseID`,
	DROP IF EXISTS `timer`,
	DROP IF EXISTS `insideId`
;

ALTER TABLE `houselocations`
	CHANGE COLUMN `tier` `tier` SMALLINT NULL DEFAULT NULL;
	
CREATE TABLE IF NOT EXISTS `house_decorations` (
	`id` INT(11) UNSIGNED NOT NULL AUTO_INCREMENT,
	`house` VARCHAR(50) NULL DEFAULT NULL COLLATE 'utf8mb3_general_ci',
	`creator` VARCHAR(70) NOT NULL DEFAULT '0' COLLATE 'utf8mb3_general_ci',
	`modelName` VARCHAR(50) NOT NULL DEFAULT '0' COLLATE 'utf8mb3_general_ci',
	`coords` TEXT NULL DEFAULT NULL COLLATE 'utf8mb3_general_ci',
	`rotation` TEXT NOT NULL DEFAULT '' COLLATE 'utf8mb3_general_ci',
	`inStash` TINYINT(1) NOT NULL DEFAULT '0',
	`inHouse` TINYINT(1) UNSIGNED NOT NULL DEFAULT '0',
	`uniq` VARCHAR(50) NULL DEFAULT NULL COLLATE 'utf8mb3_general_ci',
	`created` TIMESTAMP NULL DEFAULT NULL,
	`lightData` TEXT NULL DEFAULT NULL COLLATE 'utf8mb3_general_ci',
	PRIMARY KEY (`id`) USING BTREE,
	INDEX `id` (`id`, `house`) USING BTREE
)
COLLATE='utf8mb3_general_ci'
ENGINE=InnoDB
AUTO_INCREMENT=1
;

CREATE TABLE IF NOT EXISTS `house_bills` (
  `id` INT NOT NULL AUTO_INCREMENT,
  `house` VARCHAR(100) NOT NULL,
  `payed_by` VARCHAR(80) NULL DEFAULT NULL,
  `total` INT NOT NULL,
  `breakdown` LONGTEXT NOT NULL,
  `payed` TINYINT(1) NOT NULL DEFAULT 0,
  `date` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  INDEX `idx_house_payed_by` (`house`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


CREATE TABLE IF NOT EXISTS `house_stolen_furniture` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `identifier` varchar(50) NOT NULL,
  `house` varchar(50) NOT NULL,
  `model_name` varchar(100) NOT NULL,
  `stolen_at` datetime NOT NULL,
  PRIMARY KEY (`id`),
  KEY `identifier` (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `qs_housing_furnitures` (
	`id` INT(11) NOT NULL AUTO_INCREMENT,
	`creator` VARCHAR(80) NULL DEFAULT NULL,
	`category_key` VARCHAR(100) NOT NULL,
	`object` VARCHAR(200) NOT NULL,
	`label` VARCHAR(255) NOT NULL,
	`description` TEXT NULL DEFAULT NULL,
	`price` INT(11) NOT NULL DEFAULT '0',
	`img` TEXT NULL DEFAULT NULL,
	`colorlabel` VARCHAR(255) NULL DEFAULT NULL,
	`type` VARCHAR(50) NULL DEFAULT NULL,
	`stash` LONGTEXT NULL DEFAULT NULL,
	`offset` LONGTEXT NULL DEFAULT NULL,
	`colors` LONGTEXT NULL DEFAULT NULL,
	PRIMARY KEY (`id`) USING BTREE,
	INDEX `creator` (`creator`) USING BTREE,
	INDEX `category_key` (`category_key`) USING BTREE
)COLLATE='utf8mb4_unicode_ci' ENGINE=InnoDB;

ALTER TABLE `player_houses` ADD COLUMN IF NOT EXISTS `lights_on` TINYINT(1) DEFAULT 0;
ALTER TABLE `player_houses` ADD COLUMN IF NOT EXISTS `lights_on_since` BIGINT DEFAULT NULL;
ALTER TABLE `player_houses` ADD COLUMN IF NOT EXISTS `sale_furnished` TINYINT(1) DEFAULT NULL;
ALTER TABLE `player_houses` ADD COLUMN IF NOT EXISTS `rent_furnished` TINYINT(1) DEFAULT NULL;
ALTER TABLE `player_houses` ADD COLUMN IF NOT EXISTS `tablet` LONGTEXT NULL;
ALTER TABLE `player_houses` CONVERT TO CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
ALTER TABLE `houselocations` ADD COLUMN IF NOT EXISTS `hideFromBrowser` TINYINT(1) DEFAULT 0;
ALTER TABLE `houselocations` ADD COLUMN IF NOT EXISTS `allowPlantInside` TINYINT(1) NOT NULL DEFAULT 1;
ALTER TABLE `houselocations` ADD COLUMN IF NOT EXISTS `allowPlantOutside` TINYINT(1) NOT NULL DEFAULT 1;
ALTER TABLE `houselocations` CONVERT TO CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
ALTER TABLE `house_decorations` ADD COLUMN IF NOT EXISTS `price` INT(11) DEFAULT NULL;


CREATE TABLE IF NOT EXISTS `qs_housing_furniture_shops` (
	`id` INT AUTO_INCREMENT PRIMARY KEY,
	`name` VARCHAR(100) NOT NULL,
	`enter` LONGTEXT NOT NULL,
	`blip` LONGTEXT DEFAULT NULL,
	`categories` LONGTEXT DEFAULT NULL,
	`creator` VARCHAR(100) NOT NULL,
	`created_at` DATETIME DEFAULT CURRENT_TIMESTAMP,
	`updated_at` DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `house_furniture_orders` (
	`id` INT(11) UNSIGNED NOT NULL AUTO_INCREMENT,
	`house` VARCHAR(50) NOT NULL COLLATE 'utf8mb4_general_ci',
	`buyer_identifier` VARCHAR(80) NOT NULL COLLATE 'utf8mb4_general_ci',
	`model_name` VARCHAR(120) NOT NULL COLLATE 'utf8mb4_general_ci',
	`price` INT(11) NOT NULL DEFAULT 0,
	`payload_json` LONGTEXT NULL DEFAULT NULL COLLATE 'utf8mb4_general_ci',
	`status` ENUM('pending', 'ready', 'delivered', 'cancelled') NOT NULL DEFAULT 'pending' COLLATE 'utf8mb4_general_ci',
	`deliver_at` DATETIME NOT NULL,
	`delivered_at` DATETIME NULL DEFAULT NULL,
	`created_at` DATETIME NOT NULL DEFAULT current_timestamp(),
	`updated_at` DATETIME NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
	PRIMARY KEY (`id`) USING BTREE,
	INDEX `idx_house_status_deliver` (`house`, `status`, `deliver_at`) USING BTREE,
	INDEX `idx_buyer_status` (`buyer_identifier`, `status`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `qs_housing_agencies` (
    `id` INT(11) NOT NULL AUTO_INCREMENT,
    `name` VARCHAR(100) NOT NULL,
    `label` VARCHAR(255) NOT NULL,
    `color` VARCHAR(20) NULL DEFAULT '#3B82F6',
    `locations_coords` LONGTEXT NULL DEFAULT NULL,
    `zone_points` LONGTEXT NULL DEFAULT NULL,
    `blip_data` LONGTEXT NULL DEFAULT NULL,
    `commission_rate` INT(11) NOT NULL DEFAULT 5,
    `creator` VARCHAR(80) NULL DEFAULT NULL,
    `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`) USING BTREE,
    UNIQUE INDEX `name` (`name`) USING BTREE
) COLLATE='utf8mb4_general_ci' ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `qs_housing_agency_ranks` (
    `id` INT(11) NOT NULL AUTO_INCREMENT,
    `agency_id` INT(11) NOT NULL,
    `name` VARCHAR(50) NOT NULL,
    `label` VARCHAR(100) NOT NULL,
    `grade` INT(11) NOT NULL DEFAULT 0,
    `permissions` LONGTEXT NULL DEFAULT NULL,
    `salary` INT(11) NULL DEFAULT 0,
    `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`) USING BTREE,
    INDEX `agency_id` (`agency_id`) USING BTREE,
    UNIQUE INDEX `agency_rank_unique` (`agency_id`, `name`) USING BTREE,
    CONSTRAINT `fk_ranks_agency` FOREIGN KEY (`agency_id`) REFERENCES `qs_housing_agencies` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) COLLATE='utf8mb4_general_ci' ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `qs_housing_agency_members` (
    `id` INT(11) NOT NULL AUTO_INCREMENT,
    `agency_id` INT(11) NOT NULL,
    `identifier` VARCHAR(80) NOT NULL,
    `rank_id` INT(11) NULL DEFAULT NULL,
    `is_boss` TINYINT(1) NOT NULL DEFAULT 0,
    `avatar` TEXT NULL DEFAULT NULL,
    `sales_count` INT(11) NOT NULL DEFAULT 0,
    `total_commission` BIGINT NOT NULL DEFAULT 0,
    `hired_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `last_active` DATETIME NULL DEFAULT NULL,
    PRIMARY KEY (`id`) USING BTREE,
    UNIQUE INDEX `agency_member_unique` (`agency_id`, `identifier`) USING BTREE,
    INDEX `agency_id` (`agency_id`) USING BTREE,
    INDEX `identifier` (`identifier`) USING BTREE,
    INDEX `rank_id` (`rank_id`) USING BTREE,
    CONSTRAINT `fk_members_agency` FOREIGN KEY (`agency_id`) REFERENCES `qs_housing_agencies` (`id`) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT `fk_members_rank` FOREIGN KEY (`rank_id`) REFERENCES `qs_housing_agency_ranks` (`id`) ON DELETE SET NULL ON UPDATE CASCADE
) COLLATE='utf8mb4_general_ci' ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `qs_housing_agency_listings` (
    `id` INT(11) NOT NULL AUTO_INCREMENT,
    `agency_id` INT(11) NOT NULL,
    `house_name` VARCHAR(255) NOT NULL,
    `listed_by` VARCHAR(80) NULL DEFAULT NULL,
    `list_price` INT(11) NOT NULL,
    `original_price` INT(11) NULL DEFAULT NULL,
    `commission_rate` INT(11) NULL DEFAULT NULL,
    `status` ENUM('active', 'pending', 'sold', 'cancelled') NOT NULL DEFAULT 'active',
    `description` TEXT NULL DEFAULT NULL,
    `photos` LONGTEXT NULL DEFAULT NULL,
    `hide_from_browser` TINYINT(1) NOT NULL DEFAULT 0,
    `listed_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `sold_at` DATETIME NULL DEFAULT NULL,
    `sold_to` VARCHAR(80) NULL DEFAULT NULL,
    `sold_price` INT(11) NULL DEFAULT NULL,
    PRIMARY KEY (`id`) USING BTREE,
    INDEX `agency_id` (`agency_id`) USING BTREE,
    INDEX `house_name` (`house_name`) USING BTREE,
    INDEX `status` (`status`) USING BTREE,
    INDEX `listed_by` (`listed_by`) USING BTREE,
    CONSTRAINT `fk_listings_agency` FOREIGN KEY (`agency_id`) REFERENCES `qs_housing_agencies` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) COLLATE='utf8mb4_general_ci' ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `qs_housing_agency_finance` (
    `id` INT(11) NOT NULL AUTO_INCREMENT,
    `agency_id` INT(11) NOT NULL,
    `balance` BIGINT NOT NULL DEFAULT 0,
    `total_revenue` BIGINT NOT NULL DEFAULT 0,
    `total_expenses` BIGINT NOT NULL DEFAULT 0,
    `total_commissions` BIGINT NOT NULL DEFAULT 0,
    `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`) USING BTREE,
    UNIQUE INDEX `agency_id` (`agency_id`) USING BTREE,
    CONSTRAINT `fk_finance_agency` FOREIGN KEY (`agency_id`) REFERENCES `qs_housing_agencies` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) COLLATE='utf8mb4_general_ci' ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `qs_housing_agency_transactions` (
    `id` INT(11) NOT NULL AUTO_INCREMENT,
    `agency_id` INT(11) NOT NULL,
    `type` ENUM('deposit', 'withdraw', 'commission', 'salary', 'purchase', 'sale', 'refund', 'other') NOT NULL,
    `amount` BIGINT NOT NULL,
    `balance_after` BIGINT NULL DEFAULT NULL,
    `description` TEXT NULL DEFAULT NULL,
    `reference_type` VARCHAR(50) NULL DEFAULT NULL,
    `reference_id` INT(11) NULL DEFAULT NULL,
    `actor_identifier` VARCHAR(80) NULL DEFAULT NULL,
    `actor_name` VARCHAR(100) NULL DEFAULT NULL,
    `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`) USING BTREE,
    INDEX `agency_id` (`agency_id`) USING BTREE,
    INDEX `type` (`type`) USING BTREE,
    INDEX `created_at` (`created_at`) USING BTREE,
    INDEX `actor_identifier` (`actor_identifier`) USING BTREE,
    CONSTRAINT `fk_transactions_agency` FOREIGN KEY (`agency_id`) REFERENCES `qs_housing_agencies` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) COLLATE='utf8mb4_general_ci' ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `qs_housing_agency_stats` (
    `id` INT(11) NOT NULL AUTO_INCREMENT,
    `agency_id` INT(11) NOT NULL,
    `period_type` ENUM('daily', 'weekly', 'monthly') NOT NULL,
    `period_start` DATE NOT NULL,
    `sales_count` INT(11) NOT NULL DEFAULT 0,
    `total_revenue` BIGINT NOT NULL DEFAULT 0,
    `total_commission` BIGINT NOT NULL DEFAULT 0,
    `listings_added` INT(11) NOT NULL DEFAULT 0,
    `listings_cancelled` INT(11) NOT NULL DEFAULT 0,
    `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`) USING BTREE,
    UNIQUE INDEX `agency_period_unique` (`agency_id`, `period_type`, `period_start`) USING BTREE,
    INDEX `agency_id` (`agency_id`) USING BTREE,
    CONSTRAINT `fk_stats_agency` FOREIGN KEY (`agency_id`) REFERENCES `qs_housing_agencies` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) COLLATE='utf8mb4_general_ci' ENGINE=InnoDB;

ALTER TABLE `player_houses`
    ADD COLUMN IF NOT EXISTS `agency_id` INT(11) NULL DEFAULT NULL,
    ADD COLUMN IF NOT EXISTS `agency_listing_id` INT(11) NULL DEFAULT NULL;

ALTER TABLE `houselocations`
    ADD COLUMN IF NOT EXISTS `managed_by_agency` INT(11) NULL DEFAULT NULL;

ALTER TABLE `player_houses`
    ADD INDEX IF NOT EXISTS `idx_agency_id` (`agency_id`);

ALTER TABLE `houselocations`
    ADD INDEX IF NOT EXISTS `idx_managed_by_agency` (`managed_by_agency`);
