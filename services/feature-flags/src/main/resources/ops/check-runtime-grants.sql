-- Check effective privileges from the migration account without exercising DDL or changing a live role.
SELECT set_config('zangar.runtime_role', :'runtime_role', false) \gset
DO $$
DECLARE
  app name := current_setting('zangar.runtime_role');
  role_attrs pg_roles%ROWTYPE;
BEGIN
  SELECT * INTO STRICT role_attrs FROM pg_roles WHERE rolname = app;
  IF NOT role_attrs.rolcanlogin OR role_attrs.rolsuper OR role_attrs.rolcreatedb OR role_attrs.rolcreaterole
     OR role_attrs.rolreplication OR role_attrs.rolbypassrls OR role_attrs.rolinherit
     OR EXISTS (SELECT 1 FROM pg_auth_members WHERE member = role_attrs.oid) THEN
    RAISE EXCEPTION 'unexpected runtime role attributes or memberships';
  END IF;
  IF NOT has_database_privilege(app, current_database(), 'CONNECT') OR
     has_database_privilege(app, current_database(), 'CREATE,TEMP') OR
     NOT has_schema_privilege(app, 'public', 'USAGE') OR has_schema_privilege(app, 'public', 'CREATE') THEN
    RAISE EXCEPTION 'unexpected runtime database or schema privileges';
  END IF;

  IF NOT has_table_privilege(app, 'feature_flag', 'SELECT,INSERT,UPDATE') OR
     has_table_privilege(app, 'feature_flag', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on feature_flag';
  END IF;

  IF NOT has_table_privilege(app, 'feature_flag_audit', 'SELECT,INSERT') OR
     has_any_column_privilege(app, 'feature_flag_audit', 'UPDATE') OR
     has_table_privilege(app, 'feature_flag_audit', 'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime privileges on feature_flag_audit';
  END IF;

  IF EXISTS (SELECT 1 FROM unnest(ARRAY['country', 'region', 'city', 'business_domain', 'domain_database',
      'physical_shard', 'logical_shard', 'domain_city_route', 'routing_history', 'shard_migration',
      'registry_version', 'registry_audit']) AS t
      WHERE NOT has_table_privilege(app, t, 'SELECT') OR has_any_column_privilege(app, t, 'INSERT,UPDATE,REFERENCES')
        OR has_table_privilege(app, t, 'DELETE,TRUNCATE,TRIGGER')) THEN
    RAISE EXCEPTION 'unexpected runtime privileges on the shard registry';
  END IF;

  -- Stage 5 staging copy of domain tables (V6, personal data): the running service has no business reading it.
  -- Guarded by to_regclass because the check also runs against images whose migrations predate it.
  IF to_regclass('public.global_entity_copy') IS NOT NULL THEN
    IF has_any_column_privilege(app, 'global_entity_copy', 'SELECT,INSERT,UPDATE,REFERENCES') OR
       has_table_privilege(app, 'global_entity_copy', 'DELETE,TRUNCATE,TRIGGER') THEN
      RAISE EXCEPTION 'unexpected runtime privileges on the global entity copy';
    END IF;
  END IF;

  IF has_any_column_privilege(app, 'flyway_history_platform', 'SELECT,INSERT,UPDATE,REFERENCES') OR
     has_table_privilege(app, 'flyway_history_platform', 'DELETE,TRUNCATE,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime registry Flyway history privileges';
  END IF;

  IF has_any_column_privilege(app, 'flyway_schema_history', 'SELECT,INSERT,UPDATE,REFERENCES') OR
     has_table_privilege(app, 'flyway_schema_history', 'DELETE,TRUNCATE,TRIGGER') THEN
    RAISE EXCEPTION 'unexpected runtime Flyway history privileges';
  END IF;
END
$$;
