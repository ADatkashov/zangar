-- Idempotent least-privilege bootstrap for ONE backend database. Re-runnable.
-- Run as the backend's <svc>_migrator role connected to its own database:
--   psql "$MIGRATION_URL" -v ON_ERROR_STOP=1 -v svc=home_services -v dbname=zangar_home_services \
--        -v app_password="$APP_PASSWORD" -f neon-bootstrap.sql
-- Why SQL and not Terraform: roles created via the Neon API/Terraform join neon_superuser (Neon docs: "Manage roles").
-- Flyway migrations grant per-table DML to <svc>_app explicitly; flyway_schema_history is never granted.
SELECT format('CREATE ROLE %I LOGIN PASSWORD %L NOINHERIT NOCREATEDB NOCREATEROLE NOREPLICATION', :'svc' || '_app', :'app_password')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = :'svc' || '_app')
\gexec
-- Rotate password on re-run (supports credential rotation).
SELECT format('ALTER ROLE %I WITH PASSWORD %L NOINHERIT NOCREATEDB NOCREATEROLE NOREPLICATION', :'svc' || '_app', :'app_password')
WHERE EXISTS (SELECT 1 FROM pg_roles WHERE rolname = :'svc' || '_app')
\gexec
REVOKE ALL ON DATABASE :"dbname" FROM PUBLIC;
REVOKE ALL ON SCHEMA public FROM PUBLIC;
SELECT format('GRANT CONNECT ON DATABASE %I TO %I', :'dbname', :'svc' || '_app') \gexec
SELECT format('GRANT USAGE ON SCHEMA public TO %I', :'svc' || '_app') \gexec
