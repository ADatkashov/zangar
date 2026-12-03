-- Idempotent least-privilege provisioning of Keycloak's RUNTIME database role (finding F12).
-- Run as the privileged provisioning role (Terraform's keycloak_db_user) connected to the keycloak database:
--   psql "$ADMIN_URL" -v ON_ERROR_STOP=1 -v app=keycloak_app -v dbname=keycloak -v schema=keycloak -f bootstrap.sql
-- The runtime role is created with SQL, NOT through the Neon API/Terraform (those roles join neon_superuser).
-- It is created NOLOGIN and without a password: the password is set only by db-provision.sh (never stored here).
-- Keycloak runs Liquibase migrations inside its own schema (KC_DB_SCHEMA=keycloak) that the runtime role OWNS,
-- so no database ownership, CREATEDB, CREATEROLE or any membership is needed.
SELECT format('CREATE ROLE %I NOLOGIN NOINHERIT CONNECTION LIMIT 25', :'app')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = :'app') \gexec
-- Re-assert attributes on every run (detects and repairs drift). Only attributes a non-superuser provisioner may change are
-- altered, and only when they differ (PostgreSQL refuses even a no-op "NOSUPERUSER" from a non-superuser).
SELECT format('ALTER ROLE %I NOCREATEDB NOCREATEROLE NOINHERIT CONNECTION LIMIT 25', :'app')
FROM pg_roles WHERE rolname = :'app' AND (rolcreatedb OR rolcreaterole OR rolinherit OR rolconnlimit <> 25) \gexec
-- SUPERUSER / REPLICATION / BYPASSRLS can only be changed by a superuser: they must already be off, otherwise stop.
SELECT set_config('zangar.app', :'app', false) \gset
DO $$
DECLARE r pg_roles;
BEGIN
  SELECT * INTO r FROM pg_roles WHERE rolname = current_setting('zangar.app');
  IF r.rolsuper OR r.rolreplication OR r.rolbypassrls THEN
    RAISE EXCEPTION 'runtime role % has forbidden attributes (super=%, replication=%, bypassrls=%): drop it and re-provision', r.rolname, r.rolsuper, r.rolreplication, r.rolbypassrls;
  END IF;
END $$;
-- Never a member of anything (neon_superuser in particular).
SELECT format('REVOKE %I FROM %I', m.roleid::regrole, :'app')
FROM pg_auth_members m WHERE m.member = :'app'::regrole \gexec
SELECT format('REVOKE ALL ON DATABASE %I FROM PUBLIC', :'dbname') \gexec
SELECT format('REVOKE ALL ON DATABASE %I FROM %I', :'dbname', :'app') \gexec
SELECT format('GRANT CONNECT ON DATABASE %I TO %I', :'dbname', :'app') \gexec
REVOKE ALL ON SCHEMA public FROM PUBLIC;
SELECT format('REVOKE ALL ON SCHEMA public FROM %I', :'app') \gexec
-- PostgreSQL 16+: a CREATEROLE creator may not SET ROLE to the roles it creates; schema ownership needs it, temporarily.
SELECT format('GRANT %I TO CURRENT_USER WITH SET TRUE', :'app') \gexec
SELECT format('CREATE SCHEMA IF NOT EXISTS %I AUTHORIZATION %I', :'schema', :'app') \gexec
SELECT format('ALTER SCHEMA %I OWNER TO %I', :'schema', :'app') \gexec
SELECT format('REVOKE %I FROM CURRENT_USER', :'app') \gexec
SELECT format('ALTER ROLE %I IN DATABASE %I SET search_path = %I', :'app', :'dbname', :'schema') \gexec
SELECT format('ALTER ROLE %I SET statement_timeout = %L', :'app', '300s') \gexec
SELECT format('ALTER ROLE %I SET idle_in_transaction_session_timeout = %L', :'app', '300s') \gexec
-- Best effort on the other databases of the (dedicated) project: Neon may refuse to let the provisioning role
-- change them. The result is reported, never hidden; the privilege tests assert what is actually reachable.
DO $$
DECLARE d text;
BEGIN
  FOR d IN SELECT datname FROM pg_database WHERE NOT datistemplate AND datname <> current_database() LOOP
    BEGIN
      EXECUTE format('REVOKE CONNECT ON DATABASE %I FROM PUBLIC', d);
    EXCEPTION WHEN insufficient_privilege THEN
      RAISE NOTICE 'cannot revoke PUBLIC CONNECT on database % (owned by the platform)', d;
    END;
  END LOOP;
END $$;
