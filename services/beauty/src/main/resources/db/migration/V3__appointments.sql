-- Beauty appointments: duration/buffer-aware intervals owned by this service only.
-- The token never carries a tenant; partner/specialist consistency is enforced in this database.

CREATE EXTENSION IF NOT EXISTS btree_gist;

ALTER TABLE specialist ADD CONSTRAINT uq_specialist_partner UNIQUE (id, partner_id);
ALTER TABLE service_offer ADD CONSTRAINT uq_service_offer_partner UNIQUE (id, partner_id);

CREATE SEQUENCE appointment_number_seq START WITH 100001;

CREATE TABLE appointment_request (
    id                    uuid PRIMARY KEY,
    appointment_number    bigint      NOT NULL UNIQUE DEFAULT nextval('appointment_number_seq'),
    service_id            uuid        NOT NULL,
    partner_id            uuid        NOT NULL REFERENCES partner (id),
    specialist_id         uuid,
    consumer_subject      text        NOT NULL CHECK (length(consumer_subject) BETWEEN 1 AND 128),
    service_title_ru      text        NOT NULL CHECK (length(btrim(service_title_ru)) BETWEEN 1 AND 120),
    service_title_kk      text        CHECK (service_title_kk IS NULL OR length(btrim(service_title_kk)) BETWEEN 1 AND 120),
    service_title_en      text        CHECK (service_title_en IS NULL OR length(btrim(service_title_en)) BETWEEN 1 AND 120),
    partner_name          text        NOT NULL CHECK (length(btrim(partner_name)) BETWEEN 1 AND 120),
    city                  text        NOT NULL CHECK (city ~ '^[a-z][a-z-]{1,39}$'),
    price_type            text        NOT NULL CHECK (price_type IN ('fixed', 'from')),
    price_from_tenge      integer     NOT NULL CHECK (price_from_tenge >= 0),
    currency              char(3)     NOT NULL CHECK (currency = 'KZT'),
    duration_minutes      integer     NOT NULL CHECK (duration_minutes BETWEEN 5 AND 480),
    buffer_minutes        integer     NOT NULL DEFAULT 0 CHECK (buffer_minutes BETWEEN 0 AND 60),
    slot_start            timestamptz NOT NULL,
    slot_end              timestamptz NOT NULL CHECK (slot_end > slot_start),
    status                text        NOT NULL CHECK (status IN
        ('pending', 'confirmed', 'declined', 'assigned', 'accepted', 'in_progress', 'completed', 'cancelled', 'no_show')),
    version               integer     NOT NULL DEFAULT 0 CHECK (version >= 0),
    idempotency_key       text        NOT NULL CHECK (length(idempotency_key) BETWEEN 8 AND 64),
    cancelled_by_role     text        CHECK (cancelled_by_role IS NULL OR cancelled_by_role IN ('consumer', 'business', 'pro', 'control', 'system')),
    consumer_cancel_reason text       CHECK (consumer_cancel_reason IS NULL OR length(consumer_cancel_reason) <= 300),
    created_at            timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at            timestamptz NOT NULL DEFAULT current_timestamp,
    FOREIGN KEY (service_id, partner_id) REFERENCES service_offer (id, partner_id),
    FOREIGN KEY (specialist_id, partner_id) REFERENCES specialist (id, partner_id)
);

-- A specialist cannot hold overlapping live appointments, including the post-service buffer.
ALTER TABLE appointment_request
    ADD CONSTRAINT ex_specialist_live_interval
    EXCLUDE USING gist (specialist_id WITH =, tstzrange(slot_start, slot_end) WITH &&)
    WHERE (specialist_id IS NOT NULL AND status IN ('pending', 'confirmed', 'assigned', 'accepted', 'in_progress'));

-- One consumer cannot be booked into overlapping live appointments anywhere in Beauty.
ALTER TABLE appointment_request
    ADD CONSTRAINT ex_consumer_live_interval
    EXCLUDE USING gist (consumer_subject WITH =, tstzrange(slot_start, slot_end) WITH &&)
    WHERE (status IN ('pending', 'confirmed', 'assigned', 'accepted', 'in_progress'));

CREATE UNIQUE INDEX uq_appointment_idempotency ON appointment_request (consumer_subject, idempotency_key);
CREATE INDEX idx_appointment_consumer ON appointment_request (consumer_subject, slot_start DESC, id);
CREATE INDEX idx_appointment_partner ON appointment_request (partner_id, status, slot_start, id);
CREATE INDEX idx_appointment_specialist ON appointment_request (specialist_id, status, slot_start, id)
    WHERE specialist_id IS NOT NULL;

CREATE TABLE appointment_event (
    id             bigserial PRIMARY KEY,
    appointment_id uuid        NOT NULL REFERENCES appointment_request (id),
    actor_role     text        NOT NULL CHECK (actor_role IN ('consumer', 'business', 'pro', 'control', 'system')),
    actor_subject  text        NOT NULL,
    action         text        NOT NULL CHECK (length(action) BETWEEN 1 AND 40),
    from_status    text,
    to_status      text        NOT NULL,
    detail         text        CHECK (detail IS NULL OR length(detail) <= 300),
    created_at     timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX idx_appointment_event_appointment ON appointment_event (appointment_id, id);

CREATE TABLE specialist_time_off (
    id           uuid PRIMARY KEY,
    specialist_id uuid        NOT NULL,
    partner_id    uuid        NOT NULL REFERENCES partner (id),
    starts_at     timestamptz NOT NULL,
    ends_at       timestamptz NOT NULL,
    reason        text        CHECK (reason IS NULL OR length(reason) <= 120),
    created_at    timestamptz NOT NULL DEFAULT current_timestamp,
    FOREIGN KEY (specialist_id, partner_id) REFERENCES specialist (id, partner_id),
    CHECK (ends_at > starts_at)
);
CREATE INDEX idx_specialist_time_off_specialist ON specialist_time_off (specialist_id, starts_at, id);
