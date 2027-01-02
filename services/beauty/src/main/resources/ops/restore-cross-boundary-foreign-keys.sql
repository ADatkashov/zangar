-- Restores the one foreign key removed by the cross-boundary migration. Run by the migration owner with psql -v ON_ERROR_STOP=1,
-- only while parent and child are still in one database. Resolve orphans first; the script never changes data.
-- To restore a single constraint, run only its two ALTER TABLE statements.
BEGIN;
SET LOCAL lock_timeout = '10s';
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM cross_boundary_orphans() o WHERE o.orphans > 0) THEN
        RAISE EXCEPTION 'resolve the rows reported by cross_boundary_orphans() first';
    END IF;
END;
$$;
ALTER TABLE notification_outbox ADD CONSTRAINT notification_outbox_device_id_fkey
    FOREIGN KEY (device_id) REFERENCES notification_device (id) ON DELETE CASCADE NOT VALID;
DROP TRIGGER notification_device_purge ON notification_device;
DROP FUNCTION notification_device_purge_deliveries();
COMMIT;

-- Separate step: VALIDATE only takes SHARE UPDATE EXCLUSIVE, so writes continue.
ALTER TABLE notification_outbox VALIDATE CONSTRAINT notification_outbox_device_id_fkey;
