-- Run ONCE per backend database as that backend's <svc>_migrator role (psql -v svc=home_services -v app_password=...).
-- Terraform cannot create a least-privilege role on Neon: API-created roles join neon_superuser.
-- Flyway migrations (run as the migrator) grant per-table DML to the app role explicitly.
CREATE ROLE :"svc"_app LOGIN PASSWORD :'app_password' NOINHERIT NOCREATEDB NOCREATEROLE;
REVOKE ALL ON DATABASE :"dbname" FROM PUBLIC;
REVOKE ALL ON SCHEMA public FROM PUBLIC;
GRANT CONNECT ON DATABASE :"dbname" TO :"svc"_app;
GRANT USAGE ON SCHEMA public TO :"svc"_app;
