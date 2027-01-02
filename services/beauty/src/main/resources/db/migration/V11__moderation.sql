-- Control moderation. A suspended salon or service leaves the public catalog and cannot be booked; existing bookings
-- and the salon's own access stay. A suspended specialist is `restricted` (the ADR-011 meaning).
ALTER TABLE partner ADD COLUMN suspended_at timestamptz,
    ADD COLUMN suspension_reason text CHECK (suspension_reason IS NULL OR length(suspension_reason) <= 500);
ALTER TABLE service_offer ADD COLUMN suspended_at timestamptz,
    ADD COLUMN suspension_reason text CHECK (suspension_reason IS NULL OR length(suspension_reason) <= 500);
ALTER TABLE specialist ADD COLUMN restricted_at timestamptz,
    ADD COLUMN restriction_reason text CHECK (restriction_reason IS NULL OR length(restriction_reason) <= 500);
CREATE INDEX idx_partner_city_name ON partner (city, name, id);
CREATE INDEX idx_appointment_city_start ON appointment_request (city, slot_start DESC, id);
CREATE INDEX idx_payment_confirmed ON appointment_payment (confirmed_at) WHERE status = 'succeeded';
