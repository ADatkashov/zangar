CREATE TABLE notification_device (
    id uuid PRIMARY KEY,
    subject text NOT NULL,
    app text NOT NULL CHECK (app IN ('client','business','pro','control')),
    installation_id uuid NOT NULL,
    platform text NOT NULL DEFAULT 'android' CHECK(platform = 'android'),
    token text UNIQUE NOT NULL CHECK(length(token) BETWEEN 20 AND 2048),
    locale text NOT NULL CHECK(locale IN ('ru','kk','en')),
    updated_at timestamptz NOT NULL DEFAULT current_timestamp,
    UNIQUE (app, installation_id)
);
CREATE INDEX notification_owner ON notification_device(subject, app);
CREATE TABLE notification_preference (
    subject text NOT NULL, app text NOT NULL, push_enabled boolean NOT NULL DEFAULT true,
    updated_at timestamptz NOT NULL DEFAULT current_timestamp, PRIMARY KEY(subject, app)
);
CREATE TABLE notification_seen (
    subject text NOT NULL, app text NOT NULL, event_id bigint REFERENCES booking_event(id),
    seen_at timestamptz NOT NULL DEFAULT current_timestamp, PRIMARY KEY(subject, app, event_id)
);
CREATE TABLE notification_cursor (
    subject text NOT NULL, app text NOT NULL, last_read_event_id bigint NOT NULL,
    PRIMARY KEY(subject, app)
);
-- Preserve the historical watermark for existing installations.
INSERT INTO notification_cursor(subject, app, last_read_event_id)
SELECT subject, app, last_read_event_id FROM user_notification_state
CROSS JOIN (VALUES ('client'),('business'),('pro')) AS roles(app);
