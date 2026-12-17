-- New Control writes only, no historical backfill or request payloads.
CREATE TABLE control_configuration_event (
    id bigserial PRIMARY KEY,
    actor_subject text NOT NULL CHECK (btrim(actor_subject) <> ''),
    action text NOT NULL,
    resource_id text NOT NULL,
    created_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX control_configuration_event_resource ON control_configuration_event (resource_id, id DESC);
