-- Delivery ledger and queue. No tokens or rendered notification text are copied here.
CREATE TABLE notification_outbox (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    event_key text NOT NULL,
    action text NOT NULL,
    booking_id uuid,
    target_id uuid,
    device_id uuid NOT NULL REFERENCES notification_device(id) ON DELETE CASCADE,
    subject text NOT NULL,
    app text NOT NULL,
    status text NOT NULL DEFAULT 'queued' CHECK (status IN ('queued','sending','accepted','dead','suppressed')),
    attempts integer NOT NULL DEFAULT 0 CHECK (attempts BETWEEN 0 AND 7),
    due_at timestamptz NOT NULL DEFAULT now(),
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE(device_id,event_key)
);
CREATE INDEX notification_due ON notification_outbox(due_at) WHERE status IN ('queued','sending');
CREATE INDEX notification_control_devices ON notification_device(app,subject);

-- Run with the invoking application's grants, in the transaction inserting the domain event.
CREATE FUNCTION enqueue_home_push() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    booking uuid;
    target uuid;
    kind text;
    actor text;
    owner_sub text;
BEGIN
    IF TG_TABLE_NAME = 'booking_event' THEN
        booking := NEW.booking_id;
        kind := NEW.action;
        actor := NEW.actor_role;
    ELSIF TG_TABLE_NAME = 'business_application_event' THEN
        IF NEW.status <> 'SUBMITTED' THEN RETURN NEW; END IF;
        kind := 'application_submitted';
        target := NEW.application_id;
        actor := 'business';
    ELSIF TG_TABLE_NAME = 'dispute_message' THEN
        SELECT booking_id INTO booking FROM dispute WHERE id = NEW.dispute_id;
        target := NEW.dispute_id;
        kind := 'dispute_message';
        actor := NEW.author_role;
    ELSE
        SELECT owner_subject INTO owner_sub FROM support_request WHERE id = NEW.support_id;
        target := NEW.support_id;
        kind := 'support_message';
        actor := NEW.author_role;
    END IF;

    INSERT INTO notification_outbox(event_key,action,booking_id,target_id,device_id,subject,app)
    SELECT TG_TABLE_NAME || ':' || NEW.id, kind, booking, target, d.id, d.subject, d.app
    FROM notification_device d
    LEFT JOIN booking_request b ON b.id = booking
    LEFT JOIN notification_preference p ON p.subject = d.subject AND p.app = d.app
    WHERE coalesce(p.push_enabled,true) AND (
        (d.app = 'client' AND actor <> 'consumer' AND d.subject = b.consumer_subject)
        OR (d.app = 'business' AND actor <> 'business' AND kind NOT IN ('photo_requested','photo_uploaded')
            AND EXISTS (SELECT FROM partner_member m WHERE m.partner_id = b.partner_id AND m.subject = d.subject))
        OR (d.app = 'pro' AND actor <> 'pro' AND kind IN ('assign','reschedule','cancel','estimate_approved',
            'estimate_rejected','completion_confirmed','review','dispute_opened','dispute_resolved','dispute_rejected','dispute_message')
            AND EXISTS (SELECT FROM specialist s WHERE s.id = b.specialist_id AND s.active AND NOT s.restricted AND s.subject = d.subject))
        OR (d.app = 'control' AND actor <> 'control' AND kind IN ('dispute_opened','problem_reported',
            'application_submitted','dispute_message','support_message'))
        OR (actor = 'control' AND d.subject = owner_sub AND d.app IN ('client','pro'))
    ) ON CONFLICT DO NOTHING;
    RETURN NEW;
END;
$$;
CREATE TRIGGER push_booking AFTER INSERT ON booking_event FOR EACH ROW EXECUTE FUNCTION enqueue_home_push();
CREATE TRIGGER push_application AFTER INSERT ON business_application_event FOR EACH ROW EXECUTE FUNCTION enqueue_home_push();
CREATE TRIGGER push_dispute AFTER INSERT ON dispute_message FOR EACH ROW EXECUTE FUNCTION enqueue_home_push();
CREATE TRIGGER push_support AFTER INSERT ON support_message FOR EACH ROW EXECUTE FUNCTION enqueue_home_push();
