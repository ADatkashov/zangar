-- Stage 4 of ADR-024: foreign keys that would cross a future database or shard boundary become plain identifiers
-- that the application validates (docs/database/CROSS_SHARD_TRANSACTIONS.md lists them and how to restore each).
-- Only constraints are removed: no row, column or index changes, and the previous application version keeps working.
--
-- Locks: ACCESS EXCLUSIVE on each child and parent table for the catalog change only. lock_timeout aborts instead of
-- queueing traffic behind a long transaction: then just run it again.
SET LOCAL lock_timeout = '10s';

-- The integrity check that replaces the constraints. Owner only: SELECT * FROM cross_boundary_orphans() WHERE orphans > 0;
CREATE FUNCTION cross_boundary_orphans()
RETURNS TABLE (child text, ref_column text, parent text, orphans bigint)
LANGUAGE sql STABLE SET search_path = public, pg_temp AS $$
    SELECT 'business_application', 'partner_id', 'partner', count(*) FROM public.business_application c
    WHERE c.partner_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.partner p WHERE p.id = c.partner_id)
    UNION ALL
    SELECT 'notification_outbox', 'device_id', 'notification_device', count(*) FROM public.notification_outbox c
    WHERE c.device_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.notification_device p WHERE p.id = c.device_id)
    UNION ALL
    SELECT 'home_banner', 'campaign_id', 'mkt_campaign', count(*) FROM public.home_banner c
    WHERE c.campaign_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.mkt_campaign p WHERE p.id = c.campaign_id)
    UNION ALL
    SELECT 'mkt_promo_redemption', 'order_id', 'booking_request', count(*) FROM public.mkt_promo_redemption c
    WHERE c.order_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.booking_request p WHERE p.id = c.order_id)
    UNION ALL
    SELECT 'partner_member', 'specialist_id', 'specialist', count(*) FROM public.partner_member c
    WHERE c.specialist_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.specialist p WHERE p.id = c.specialist_id)
    UNION ALL
    SELECT 'support_request', 'booking_id', 'booking_request', count(*) FROM public.support_request c
    WHERE c.booking_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.booking_request p WHERE p.id = c.booking_id)
    UNION ALL
    SELECT 'thread_photo', 'dispute_id', 'dispute', count(*) FROM public.thread_photo c
    WHERE c.dispute_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.dispute p WHERE p.id = c.dispute_id)
    UNION ALL
    SELECT 'thread_photo', 'dispute_message_id', 'dispute_message', count(*) FROM public.thread_photo c
    WHERE c.dispute_message_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.dispute_message p WHERE p.id = c.dispute_message_id)
$$;
REVOKE ALL ON FUNCTION cross_boundary_orphans() FROM PUBLIC;

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM cross_boundary_orphans() o WHERE o.orphans > 0) THEN
        RAISE EXCEPTION 'orphan references exist: constraints are kept until they are resolved';
    END IF;
END;
$$;

-- What ON DELETE CASCADE did for queued deliveries: the previous release deletes devices and relies on it.
-- Both tables are in one database until the device registry moves (stage 5); the move replaces this trigger with a
-- device-removed event. SECURITY DEFINER, as referential actions do not depend on the caller's privileges.
CREATE FUNCTION notification_device_purge_deliveries() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
    DELETE FROM notification_outbox WHERE device_id = OLD.id;
    RETURN NULL;
END;
$$;
REVOKE ALL ON FUNCTION notification_device_purge_deliveries() FROM PUBLIC;
CREATE TRIGGER notification_device_purge AFTER DELETE ON notification_device
    FOR EACH ROW EXECUTE FUNCTION notification_device_purge_deliveries();

ALTER TABLE business_application DROP CONSTRAINT business_application_partner_id_fkey;
ALTER TABLE notification_outbox DROP CONSTRAINT notification_outbox_device_id_fkey;
ALTER TABLE home_banner DROP CONSTRAINT home_banner_campaign_id_fkey;
ALTER TABLE mkt_promo_redemption DROP CONSTRAINT mkt_promo_redemption_order_id_fkey;
ALTER TABLE partner_member DROP CONSTRAINT partner_member_specialist_id_fkey;
ALTER TABLE support_request DROP CONSTRAINT support_request_booking_id_fkey;
ALTER TABLE thread_photo DROP CONSTRAINT thread_photo_dispute_id_fkey;
ALTER TABLE thread_photo DROP CONSTRAINT thread_photo_dispute_message_id_fkey;
