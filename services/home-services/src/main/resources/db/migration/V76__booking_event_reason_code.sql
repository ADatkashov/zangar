-- Structured reason of a business-initiated reschedule (reference 26). `detail` keeps the new slot for history/notifications.
ALTER TABLE booking_event ADD COLUMN reason_code text CHECK (reason_code IN ('client_request','master_busy','materials_needed','other'));
