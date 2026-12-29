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
    SELECT 'notification_outbox', 'device_id', 'notification_device', count(*) FROM public.notification_outbox c
    WHERE c.device_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.notification_device p WHERE p.id = c.device_id)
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

ALTER TABLE notification_outbox DROP CONSTRAINT notification_outbox_device_id_fkey;
