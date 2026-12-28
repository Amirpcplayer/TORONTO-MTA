-- Run this once on the database used by [TOM]Accounts (currently: mysv).
-- Unix timestamp (seconds); 0 means no active speaker subscription.
ALTER TABLE `accounts`
    ADD COLUMN `pSpeakerExpire` BIGINT UNSIGNED NOT NULL DEFAULT 0
    AFTER `pSpeaker`;
