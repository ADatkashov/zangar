-- STEP 1 of the DB order (before Flyway): idempotent creation of the RUNTIME role, with NO table privileges (the tables do not exist yet).
-- Run as the migration owner (home_services_migrator):
--   psql "$ADMIN_URL" -v ON_ERROR_STOP=1 -v app=home_services_app -v dbname=zangar_home_services -f bootstrap-role.sql
-- The role is created with SQL, not through the Neon API/Terraform (API roles join neon_superuser). NOLOGIN and no password: the password is
-- set only by db-provision.sh (rotate/verify) and never stored here. Table grants come AFTER the migrations (src/main/resources/ops/runtime-grants.sql).
SELECT format('CREATE ROLE %I NOLOGIN NOINHERIT CONNECTION LIMIT 10', :'app')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = :'app') \gexec
SELECT format('ALTER ROLE %I NOCREATEDB NOCREATEROLE NOINHERIT CONNECTION LIMIT 10', :'app')
FROM pg_roles WHERE rolname = :'app' AND (rolcreatedb OR rolcreaterole OR rolinherit OR rolconnlimit <> 10) \gexec
SELECT set_config('zangar.app', :'app', false) \gset
DO $$
DECLARE r pg_roles;
BEGIN
  SELECT * INTO r FROM pg_roles WHERE rolname = current_setting('zangar.app');
  IF r.rolsuper OR r.rolreplication OR r.rolbypassrls THEN
    RAISE EXCEPTION 'runtime role % has forbidden attributes: drop it and re-provision', r.rolname;
  END IF;
END $$;
-- Never a member of anything (neon_superuser in particular).
SELECT format('REVOKE %I FROM %I', m.roleid::regrole, :'app') FROM pg_auth_members m WHERE m.member = :'app'::regrole \gexec
SELECT format('REVOKE ALL ON DATABASE %I FROM PUBLIC', :'dbname') \gexec
SELECT format('REVOKE ALL ON DATABASE %I FROM %I', :'dbname', :'app') \gexec
SELECT format('GRANT CONNECT ON DATABASE %I TO %I', :'dbname', :'app') \gexec
-- The runtime role gets no CREATE anywhere. PUBLIC loses CREATE on public explicitly (PG15+ already does; older/other images may not).
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
SELECT format('REVOKE ALL ON SCHEMA public FROM %I', :'app') \gexec
SELECT format('ALTER ROLE %I SET statement_timeout = %L', :'app', '30s') \gexec
SELECT format('ALTER ROLE %I SET idle_in_transaction_session_timeout = %L', :'app', '60s') \gexec
