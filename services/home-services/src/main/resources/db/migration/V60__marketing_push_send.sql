-- Per-recipient ledger of marketing push attempts. The primary key makes a campaign send at-most-once per person:
-- a row is claimed before the provider is called and a crash after the claim is never retried (marketing is not worth a duplicate).
-- Quiet hours and the weekly cap defer a recipient without writing a row, so a later dispatch can still reach them.
CREATE TABLE mkt_push_send (
    campaign_id  uuid        NOT NULL REFERENCES mkt_campaign (id),
    subject      text        NOT NULL CHECK (length(subject) BETWEEN 1 AND 128),
    status       text        NOT NULL DEFAULT 'queued' CHECK (status IN ('queued', 'sent', 'failed', 'no_device')),
    devices_sent smallint    NOT NULL DEFAULT 0 CHECK (devices_sent >= 0),
    created_at   timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at   timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (campaign_id, subject)
);
CREATE INDEX idx_mkt_push_send_cap ON mkt_push_send (subject, created_at) WHERE status = 'sent';
