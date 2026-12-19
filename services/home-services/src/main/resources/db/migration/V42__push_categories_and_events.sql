-- Per-category push preferences (expand-only; all default on, so nothing changes for existing accounts).
ALTER TABLE notification_preference
    ADD COLUMN orders_enabled    boolean NOT NULL DEFAULT true,
    ADD COLUMN reminders_enabled boolean NOT NULL DEFAULT true,
    ADD COLUMN support_enabled   boolean NOT NULL DEFAULT true;

-- Reassignment: the specialist who LOSES an order is told once. The event is the real change of booking_request.specialist_id
-- to another specialist; the version makes the key unique per change (A->B->A->B yields distinct keys), and the outbox UNIQUE
-- (device,event_key) makes a repeat impossible. target_id carries the former specialist id for the delivery-time check.
CREATE FUNCTION enqueue_unassign_push() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    INSERT INTO notification_outbox(event_key,action,booking_id,target_id,device_id,subject,app)
    SELECT 'unassign:' || NEW.id || ':' || OLD.specialist_id || ':' || NEW.version,
           'unassign', NEW.id, OLD.specialist_id, d.id, d.subject, d.app
    FROM specialist s
    JOIN notification_device d ON d.subject = s.subject AND d.app = 'pro'
    LEFT JOIN notification_preference p ON p.subject = d.subject AND p.app = d.app
    WHERE s.id = OLD.specialist_id AND s.active AND NOT s.restricted AND coalesce(p.push_enabled, true)
    ON CONFLICT DO NOTHING;
    RETURN NEW;
END;
$$;
CREATE TRIGGER push_unassign AFTER UPDATE OF specialist_id ON booking_request FOR EACH ROW
    WHEN (OLD.specialist_id IS NOT NULL AND NEW.specialist_id IS NOT NULL AND NEW.specialist_id <> OLD.specialist_id)
    EXECUTE FUNCTION enqueue_unassign_push();
