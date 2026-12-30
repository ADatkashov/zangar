-- Check effective privileges from the migration account without exercising DDL or changing a live role.
SELECT set_config('zangar.runtime_role', :'runtime_role', false) \gset
DO $$
DECLARE
  app name := current_setting('zangar.runtime_role');
  role_attrs pg_roles%ROWTYPE;
  t record;
BEGIN
  SELECT * INTO STRICT role_attrs FROM pg_roles WHERE rolname = app;
  IF NOT role_attrs.rolcanlogin OR role_attrs.rolsuper OR role_attrs.rolcreatedb OR role_attrs.rolcreaterole
     OR role_attrs.rolreplication OR role_attrs.rolbypassrls OR role_attrs.rolinherit
     OR EXISTS (SELECT 1 FROM pg_auth_members WHERE member = role_attrs.oid) THEN
    RAISE EXCEPTION 'unexpected runtime role attributes or memberships';
  END IF;
  IF NOT has_database_privilege(app, current_database(), 'CONNECT') OR
     has_database_privilege(app, current_database(), 'CREATE,TEMP') OR
     NOT has_schema_privilege(app, 'core', 'USAGE') OR has_schema_privilege(app, 'core', 'CREATE') OR
     has_schema_privilege(app, 'public', 'CREATE') THEN
    RAISE EXCEPTION 'unexpected runtime database or schema privileges';
  END IF;

  FOR t IN SELECT c.oid, n.nspname, c.relname FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
           WHERE n.nspname IN ('core', 'public') AND c.relkind IN ('r', 'p', 'v', 'm') LOOP
    IF t.nspname = 'public' OR t.relname LIKE 'flyway%' THEN
      -- Tables of other owners in platform_db, and the histories.
      IF has_any_column_privilege(app, t.oid, 'SELECT,INSERT,UPDATE,REFERENCES')
         OR has_table_privilege(app, t.oid, 'DELETE,TRUNCATE,TRIGGER') THEN
        RAISE EXCEPTION 'unexpected runtime privileges on %.%', t.nspname, t.relname;
      END IF;
    ELSIF t.relname IN ('identity_record', 'identity_choice', 'identity_consent_evidence') THEN
      IF NOT has_table_privilege(app, t.oid, 'SELECT') OR NOT has_table_privilege(app, t.oid, 'DELETE')
         OR has_table_privilege(app, t.oid, 'TRUNCATE,REFERENCES,TRIGGER') THEN
        RAISE EXCEPTION 'unexpected runtime privileges on core.%', t.relname;
      END IF;
    ELSIF NOT has_table_privilege(app, t.oid, 'SELECT') OR NOT has_table_privilege(app, t.oid, 'INSERT')
          OR NOT has_table_privilege(app, t.oid, 'UPDATE')
          OR has_table_privilege(app, t.oid, 'DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
      RAISE EXCEPTION 'unexpected runtime privileges on core.%', t.relname;
    END IF;
  END LOOP;
END
$$;
