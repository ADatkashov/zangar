-- Beauty push: devices, preferences and a delivery outbox owned by this service only (no Home Services tables).
-- No tokens or rendered text are copied into the outbox. Recipients are re-validated at send time.
CREATE TABLE notification_device (
    id uuid PRIMARY KEY,
    subject text NOT NULL CHECK (length(subject) BETWEEN 1 AND 128),
    app text NOT NULL CHECK (app IN ('client','business','pro')),
    installation_id uuid NOT NULL,
    platform text NOT NULL DEFAULT 'android' CHECK (platform = 'android'),
    token text UNIQUE NOT NULL CHECK (length(token) BETWEEN 20 AND 2048),
    locale text NOT NULL CHECK (locale IN ('ru','kk','en')),
    updated_at timestamptz NOT NULL DEFAULT current_timestamp,
    UNIQUE (app, installation_id)
);
CREATE INDEX notification_device_owner ON notification_device (subject, app);

CREATE TABLE notification_preference (
    subject text NOT NULL, app text NOT NULL CHECK (app IN ('client','business','pro')),
    push_enabled boolean NOT NULL DEFAULT true,
    updated_at timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (subject, app)
);

CREATE TABLE notification_outbox (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    event_key text NOT NULL,
    action text NOT NULL,
    appointment_id uuid NOT NULL REFERENCES appointment_request (id) ON DELETE CASCADE,
    device_id uuid NOT NULL REFERENCES notification_device (id) ON DELETE CASCADE,
    subject text NOT NULL,
    app text NOT NULL,
    status text NOT NULL DEFAULT 'queued' CHECK (status IN ('queued','sending','accepted','dead','suppressed')),
    attempts integer NOT NULL DEFAULT 0 CHECK (attempts BETWEEN 0 AND 7),
    due_at timestamptz NOT NULL DEFAULT now(),
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (device_id, event_key)
);
CREATE INDEX notification_outbox_due ON notification_outbox (due_at) WHERE status IN ('queued','sending');

-- Same audiences as the derived feed (NotificationController): actor identity never leaks across roles.
CREATE FUNCTION enqueue_beauty_push() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    INSERT INTO notification_outbox (event_key, action, appointment_id, device_id, subject, app)
    SELECT 'appointment_event:' || NEW.id, NEW.action, NEW.appointment_id, d.id, d.subject, d.app
    FROM notification_device d
    JOIN appointment_request a ON a.id = NEW.appointment_id
    LEFT JOIN notification_preference p ON p.subject = d.subject AND p.app = d.app
    WHERE coalesce(p.push_enabled, true) AND (
        (d.app = 'client' AND NEW.actor_role <> 'consumer' AND d.subject = a.consumer_subject)
        OR (d.app = 'business' AND NEW.actor_role <> 'business'
            AND EXISTS (SELECT FROM partner_member m WHERE m.partner_id = a.partner_id AND m.subject = d.subject))
        OR (d.app = 'pro' AND NEW.actor_role <> 'pro'
            AND (NEW.action IN ('decline','assign','cancel','start','complete','no_show','reschedule')
                 OR (NEW.action = 'confirm' AND NEW.to_status = 'assigned'))
            AND EXISTS (SELECT FROM specialist s WHERE s.id = a.specialist_id AND s.active AND NOT s.restricted AND s.subject = d.subject))
    ) ON CONFLICT DO NOTHING;
    RETURN NEW;
END;
$$;
CREATE TRIGGER push_appointment AFTER INSERT ON appointment_event FOR EACH ROW EXECUTE FUNCTION enqueue_beauty_push();
