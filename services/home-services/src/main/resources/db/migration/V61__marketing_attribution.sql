-- First-party attribution touches (best effort, never presented as exact). No device identifiers, no third-party SDK.
-- Append-only: a touch is a fact about how a customer arrived; models (first/last touch) are computed on read.
CREATE TABLE mkt_attribution_touch (
    id          bigserial PRIMARY KEY,
    subject     text        NOT NULL CHECK (length(subject) BETWEEN 1 AND 128),
    source      text        NOT NULL CHECK (source ~ '^[a-z0-9][a-z0-9_-]{0,39}$'),
    medium      text        NOT NULL DEFAULT 'none' CHECK (medium ~ '^[a-z0-9][a-z0-9_-]{0,39}$'),
    campaign_id uuid        REFERENCES mkt_campaign (id),
    touched_at  timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX idx_mkt_touch_subject ON mkt_attribution_touch (subject, touched_at);
CREATE INDEX idx_mkt_touch_campaign ON mkt_attribution_touch (campaign_id) WHERE campaign_id IS NOT NULL;

CREATE FUNCTION mkt_attribution_touch_immutable() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'mkt_attribution_touch is append-only' USING ERRCODE = '23000';
END $$;
CREATE TRIGGER mkt_attribution_touch_append_only BEFORE UPDATE OR DELETE ON mkt_attribution_touch
    FOR EACH ROW EXECUTE FUNCTION mkt_attribution_touch_immutable();
