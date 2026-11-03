CREATE TABLE `qs_shells` (
	`id` INT(11) NOT NULL AUTO_INCREMENT,
	`label` VARCHAR(50) NULL DEFAULT NULL,
	`creator` VARCHAR(80) NULL DEFAULT '0',
	`data` LONGTEXT NULL DEFAULT NULL,
	`image` LONGTEXT NULL DEFAULT NULL,
	`coords` LONGTEXT NULL DEFAULT NULL,
	`created_at` TIMESTAMP NOT NULL DEFAULT current_timestamp(),
	`updated_at` TIMESTAMP NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
	`has_void` TINYINT(1) NOT NULL DEFAULT '1',
	PRIMARY KEY (`id`) USING BTREE
)
COLLATE='utf8mb3_general_ci'
ENGINE=InnoDB
AUTO_INCREMENT=1
;
