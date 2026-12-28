-- Client Design V2: visits with several services, favorite salons and direct payment records.

-- A visit sums the buffers of its services.
ALTER TABLE appointment_request DROP CONSTRAINT appointment_request_buffer_minutes_check;
ALTER TABLE appointment_request ADD CONSTRAINT appointment_request_buffer_minutes_check
    CHECK (buffer_minutes BETWEEN 0 AND 600);
ALTER TABLE appointment_request ADD COLUMN request_fingerprint text
    CHECK (request_fingerprint IS NULL OR length(request_fingerprint) <= 1000);

-- Price and time of every booked service as they were at booking.
CREATE TABLE appointment_item (
    appointment_id   uuid    NOT NULL REFERENCES appointment_request (id) ON DELETE CASCADE,
    position         integer NOT NULL CHECK (position BETWEEN 0 AND 9),
    service_id       uuid    NOT NULL,
    partner_id       uuid    NOT NULL,
    title_ru         text    NOT NULL CHECK (length(btrim(title_ru)) BETWEEN 1 AND 120),
    title_kk         text    CHECK (title_kk IS NULL OR length(btrim(title_kk)) BETWEEN 1 AND 120),
    title_en         text    CHECK (title_en IS NULL OR length(btrim(title_en)) BETWEEN 1 AND 120),
    price_type       text    NOT NULL CHECK (price_type IN ('fixed', 'from')),
    price_from_tenge integer NOT NULL CHECK (price_from_tenge >= 0),
    duration_minutes integer NOT NULL CHECK (duration_minutes BETWEEN 5 AND 480),
    buffer_minutes   integer NOT NULL CHECK (buffer_minutes BETWEEN 0 AND 60),
    PRIMARY KEY (appointment_id, position),
    UNIQUE (appointment_id, service_id),
    FOREIGN KEY (service_id, partner_id) REFERENCES service_offer (id, partner_id) ON DELETE CASCADE
);

INSERT INTO appointment_item (appointment_id, position, service_id, partner_id, title_ru, title_kk, title_en,
    price_type, price_from_tenge, duration_minutes, buffer_minutes)
SELECT id, 0, service_id, partner_id, service_title_ru, service_title_kk, service_title_en,
    price_type, price_from_tenge, duration_minutes, buffer_minutes
FROM appointment_request;

CREATE TABLE consumer_favorite_salon (
    consumer_subject text        NOT NULL CHECK (length(consumer_subject) BETWEEN 1 AND 128),
    partner_id       uuid        NOT NULL REFERENCES partner (id) ON DELETE CASCADE,
    created_at       timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (consumer_subject, partner_id)
);

-- Direct payment (same rules as ADR-019): the consumer pays the salon, ZANGAR moves no money and takes no
-- commission. Only the salon confirms receipt; a consumer claim is never a payment.
CREATE TABLE appointment_payment (
    appointment_id       uuid        PRIMARY KEY REFERENCES appointment_request (id) ON DELETE CASCADE,
    method               text        NOT NULL CHECK (method IN ('cash', 'transfer', 'partner_qr')),
    status               text        NOT NULL CHECK (status IN ('created', 'processing', 'succeeded', 'disputed')),
    amount_tenge         integer     NOT NULL CHECK (amount_tenge >= 0),
    commission_tenge     integer     NOT NULL DEFAULT 0 CHECK (commission_tenge = 0),
    currency             char(3)     NOT NULL DEFAULT 'KZT' CHECK (currency = 'KZT'),
    claimed_at           timestamptz,
    confirmed_at         timestamptz,
    confirmed_by_subject text        CHECK (confirmed_by_subject IS NULL OR length(confirmed_by_subject) <= 128),
    rejected_at          timestamptz,
    rejection_reason     text        CHECK (rejection_reason IS NULL OR length(rejection_reason) <= 300),
    version              integer     NOT NULL DEFAULT 0,
    created_at           timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at           timestamptz NOT NULL DEFAULT current_timestamp,
    CHECK (status <> 'succeeded' OR (confirmed_at IS NOT NULL AND confirmed_by_subject IS NOT NULL))
);

CREATE TABLE appointment_payment_event (
    id             bigserial   PRIMARY KEY,
    appointment_id uuid        NOT NULL REFERENCES appointment_payment (appointment_id) ON DELETE CASCADE,
    actor_role     text        NOT NULL CHECK (actor_role IN ('consumer', 'business')),
    actor_subject  text        NOT NULL CHECK (length(actor_subject) BETWEEN 1 AND 128),
    action         text        NOT NULL CHECK (action IN ('method_selected', 'claimed', 'confirmed', 'rejected')),
    method         text        NOT NULL,
    amount_tenge   integer     NOT NULL,
    reason         text        CHECK (reason IS NULL OR length(reason) <= 300),
    created_at     timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX idx_appointment_payment_event ON appointment_payment_event (appointment_id, id);

-- A confirmed payment is final and the price of a payment never changes; history is never rewritten.
CREATE FUNCTION guard_appointment_payment() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF OLD.status = 'succeeded' OR NEW.amount_tenge <> OLD.amount_tenge OR NEW.appointment_id <> OLD.appointment_id THEN
        RAISE EXCEPTION 'appointment payment terms are final';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER appointment_payment_guard BEFORE UPDATE ON appointment_payment
    FOR EACH ROW EXECUTE FUNCTION guard_appointment_payment();

CREATE FUNCTION forbid_payment_event_change() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'appointment payment history is append-only';
END;
$$;
CREATE TRIGGER appointment_payment_event_guard BEFORE UPDATE ON appointment_payment_event
    FOR EACH ROW EXECUTE FUNCTION forbid_payment_event_change();
