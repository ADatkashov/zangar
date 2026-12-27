-- Business services: soft archive (never a physical delete), service type / visit fee / add-ons,
-- moderation state and real view tracking (one counter row per offer and day; no per-user data).
ALTER TABLE service_offer
    ADD COLUMN archived_at       timestamptz,
    ADD COLUMN archived_by       text CHECK (length(archived_by) <= 128),
    ADD COLUMN service_type      text    NOT NULL DEFAULT 'home' CHECK (service_type IN ('home', 'office', 'both')),
    ADD COLUMN visit_fee         integer NOT NULL DEFAULT 0 CHECK (visit_fee BETWEEN 0 AND 100000000),
    ADD COLUMN moderation_state  text    NOT NULL DEFAULT 'approved' CHECK (moderation_state IN ('pending', 'approved', 'rejected')),
    ADD COLUMN moderation_reason text CHECK (length(moderation_reason) <= 300),
    ADD CONSTRAINT service_offer_archived_inactive CHECK (archived_at IS NULL OR NOT active);
CREATE INDEX idx_service_offer_partner_archived ON service_offer (partner_id) WHERE archived_at IS NOT NULL;

-- Paid options of an offer. active=false retires a row without deleting history.
CREATE TABLE offer_addon (
    id         uuid PRIMARY KEY,
    offer_id   uuid        NOT NULL REFERENCES service_offer (id),
    title      text        NOT NULL CHECK (char_length(btrim(title)) BETWEEN 1 AND 120),
    price      integer     NOT NULL CHECK (price BETWEEN 0 AND 100000000),
    sort_order integer     NOT NULL CHECK (sort_order >= 0),
    active     boolean     NOT NULL DEFAULT true,
    created_at timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX idx_offer_addon_offer ON offer_addon (offer_id, sort_order) WHERE active;

-- Real detail views of a service by day (counted on the public GET /services/{id}).
CREATE TABLE offer_view_daily (
    offer_id uuid    NOT NULL REFERENCES service_offer (id),
    day      date    NOT NULL,
    views    integer NOT NULL DEFAULT 0 CHECK (views >= 0),
    PRIMARY KEY (offer_id, day)
);
