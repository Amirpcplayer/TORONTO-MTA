-- Split the legacy two-part Katana into two independently purchasable/equippable items.
-- Safe to run more than once: the composite primary key prevents duplicate instances.
INSERT IGNORE INTO `player_makets` (`player_id`, `item_key`, `enabled`)
SELECT `player_id`, 'katana2', `enabled`
FROM `player_makets`
WHERE `item_key` = 'katana';
