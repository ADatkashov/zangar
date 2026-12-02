-- Idempotent least-privilege provisioning of Keycloak's RUNTIME database role (finding F12).
-- Run as the privileged provisioning role (Terraform's keycloak_db_user) connected to the keycloak database:
--   psql "$ADMIN_URL" -v ON_ERROR_STOP=1 -v app=keycloak_app -v dbname=keycloak -v schema=keycloak -f bootstrap.sql
-- The runtime role is created with SQL, NOT through the Neon API/Terraform (those roles join neon_superuser).
-- It is created NOLOGIN and without a password: the password is set only by db-provision.sh (never stored here).
-- Keycloak runs Liquibase migrations inside its own schema (KC_DB_SCHEMA=keycloak) that the runtime role OWNS,
-- so no database ownership, CREATEDB, CREATEROLE or any membership is needed.
SELECT format('CREATE ROLE %I NOLOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS CONNECTION LIMIT 25', :'app')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = :'app') \gexec
-- Re-assert attributes on every run (detects and repairs drift).
SELECT format('ALTER ROLE %I NOSUPERUSER NOINHERIT NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS CONNECTION LIMIT 25', :'app') \gexec
-- Never a member of anything (neon_superuser in particular).
SELECT format('REVOKE %I FROM %I', m.roleid::regrole, :'app')
FROM pg_auth_members m WHERE m.member = :'app'::regrole \gexec
SELECT format('REVOKE ALL ON DATABASE %I FROM PUBLIC', :'dbname') \gexec
SELECT format('REVOKE ALL ON DATABASE %I FROM %I', :'dbname', :'app') \gexec
SELECT format('GRANT CONNECT ON DATABASE %I TO %I', :'dbname', :'app') \gexec
REVOKE ALL ON SCHEMA public FROM PUBLIC;
SELECT format('REVOKE ALL ON SCHEMA public FROM %I', :'app') \gexec
SELECT format('CREATE SCHEMA IF NOT EXISTS %I AUTHORIZATION %I', :'schema', :'app') \gexec
SELECT format('ALTER SCHEMA %I OWNER TO %I', :'schema', :'app') \gexec
SELECT format('ALTER ROLE %I IN DATABASE %I SET search_path = %I', :'app', :'dbname', :'schema') \gexec
SELECT format('ALTER ROLE %I SET statement_timeout = %L', :'app', '60s') \gexec
SELECT format('ALTER ROLE %I SET idle_in_transaction_session_timeout = %L', :'app', '60s') \gexec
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
