-- STEP 3 of the DB order: explicit grants for the runtime role (never default privileges).
-- Run by the migration owner AFTER Flyway succeeded. Replace :runtime_role with flags_app.
GRANT USAGE ON SCHEMA public TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON feature_flag TO :runtime_role;
GRANT SELECT, INSERT ON feature_flag_audit TO :runtime_role;
-- Shard registry (ADR-024): the running service only reads it. Changes need the migration owner.
GRANT SELECT ON country, region, city, business_domain, domain_database, physical_shard, logical_shard,
  domain_city_route, routing_history, shard_migration, registry_version, registry_audit
  TO :runtime_role;
REVOKE ALL ON flyway_schema_history, flyway_history_platform FROM :runtime_role;
