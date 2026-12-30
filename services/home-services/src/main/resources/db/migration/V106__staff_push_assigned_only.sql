-- ADR 015: a STAFF member is pushed only about bookings assigned to the linked specialist (V86 body otherwise unchanged).
CREATE OR REPLACE FUNCTION enqueue_home_push() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    booking uuid;
    target uuid;
    kind text;
    actor text;
    owner_sub text;
    -- A partition's own name would be reported for a partitioned table, so its trigger passes the table name.
    source text := coalesce(TG_ARGV[0], TG_TABLE_NAME);
BEGIN
    IF source = 'booking_event' THEN
        booking := NEW.booking_id;
        kind := NEW.action;
        actor := NEW.actor_role;
    ELSIF source = 'business_application_event' THEN
        IF NEW.status <> 'SUBMITTED' THEN RETURN NEW; END IF;
        kind := 'application_submitted';
        target := NEW.application_id;
        actor := 'business';
    ELSIF source = 'dispute_message' THEN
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
    SELECT source || ':' || NEW.id, kind, booking, target, d.id, d.subject, d.app
    FROM notification_device d
    LEFT JOIN booking_request b ON b.id = booking
    LEFT JOIN notification_preference p ON p.subject = d.subject AND p.app = d.app
    WHERE coalesce(p.push_enabled,true) AND (
        (d.app = 'client' AND actor <> 'consumer' AND d.subject = b.consumer_subject)
        OR (d.app = 'business' AND actor <> 'business' AND kind NOT IN ('photo_requested','photo_uploaded')
            AND EXISTS (SELECT FROM partner_member m WHERE m.partner_id = b.partner_id AND m.subject = d.subject
                AND (m.role <> 'STAFF' OR m.specialist_id = b.specialist_id)))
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
