-- Explicit grants for the runtime role (never default privileges). Run by the provisioning role after migrations.
-- Replace :runtime_role with the service's runtime role. Flyway history is intentionally not granted.
GRANT SELECT, INSERT, UPDATE ON partner, partner_member, service_offer, booking_request TO :runtime_role;
