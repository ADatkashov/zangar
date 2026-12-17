-- STEP 3 of the DB order: explicit grants for the runtime role (never default privileges).
-- Run by the migration owner AFTER Flyway succeeded. Replace :runtime_role with beauty_app.
GRANT USAGE ON SCHEMA public TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON partner, partner_member, specialist, service_offer TO :runtime_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON partner_schedule TO :runtime_role;
GRANT SELECT ON service_category TO :runtime_role;
REVOKE ALL ON flyway_schema_history FROM :runtime_role;
