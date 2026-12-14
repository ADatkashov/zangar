-- Historical offers have no revision history. Use their duration at migration time.
ALTER TABLE booking_request ADD COLUMN slot_minutes integer CHECK (slot_minutes BETWEEN 15 AND 480);
UPDATE booking_request b SET slot_minutes = o.slot_minutes FROM service_offer o WHERE o.id = b.offer_id;

-- Older instances still inserting during a rolling release cannot supply the snapshot.
CREATE FUNCTION fill_booking_slot_minutes() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    SELECT slot_minutes INTO NEW.slot_minutes FROM service_offer WHERE id = NEW.offer_id;
    RETURN NEW;
END;
$$;
CREATE TRIGGER booking_duration_on_insert BEFORE INSERT ON booking_request
    FOR EACH ROW WHEN (NEW.slot_minutes IS NULL) EXECUTE FUNCTION fill_booking_slot_minutes();

ALTER TABLE booking_request ALTER COLUMN slot_minutes SET NOT NULL;
