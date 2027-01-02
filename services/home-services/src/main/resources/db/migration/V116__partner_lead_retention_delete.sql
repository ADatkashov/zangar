-- Retention of unprocessed partner leads may be configured to delete instead of anonymise. History stays append-only:
-- UPDATE is never allowed, and DELETE only inside a transaction that names the one lead being purged.
CREATE OR REPLACE FUNCTION mkt_partner_history_immutable() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'DELETE' AND current_setting('zangar.partner_lead_purge', true) = OLD.lead_id::text THEN
        RETURN OLD;
    END IF;
    RAISE EXCEPTION '% is append-only', TG_TABLE_NAME USING ERRCODE = '23000';
END $$;
