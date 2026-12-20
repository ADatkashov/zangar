-- Banner CMS extension (expand-only): optional display window and link to a marketing campaign.
-- A banner linked to a campaign is shown only while that campaign is ACTIVE; without a link it behaves as before.
ALTER TABLE home_banner
    ADD COLUMN starts_at   timestamptz,
    ADD COLUMN ends_at     timestamptz,
    ADD COLUMN campaign_id uuid REFERENCES mkt_campaign (id),
    ADD CONSTRAINT home_banner_window CHECK (starts_at IS NULL OR ends_at IS NULL OR ends_at > starts_at);
CREATE INDEX idx_home_banner_campaign ON home_banner (campaign_id) WHERE campaign_id IS NOT NULL;
