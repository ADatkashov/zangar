#!/bin/sh
set -eu
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname postgres \
  -v ga="$GEOGRAPHY_APP_PASSWORD" -v gm="$GEOGRAPHY_MIGRATION_PASSWORD" \
  -v fa="$FLAGS_APP_PASSWORD" -v fm="$FLAGS_MIGRATION_PASSWORD" <<'SQL'
CREATE ROLE geography_app LOGIN PASSWORD :'ga';
CREATE ROLE geography_migration LOGIN PASSWORD :'gm';
CREATE ROLE flags_app LOGIN PASSWORD :'fa';
CREATE ROLE flags_migration LOGIN PASSWORD :'fm';
CREATE DATABASE zangar_geography OWNER geography_migration;
CREATE DATABASE zangar_feature_flags OWNER flags_migration;
REVOKE CONNECT ON DATABASE zangar_geography FROM PUBLIC;
REVOKE CONNECT ON DATABASE zangar_feature_flags FROM PUBLIC;
REVOKE CONNECT ON DATABASE postgres FROM PUBLIC;
REVOKE CONNECT ON DATABASE template1 FROM PUBLIC;
GRANT CONNECT ON DATABASE zangar_geography TO geography_app;
GRANT CONNECT ON DATABASE zangar_feature_flags TO flags_app;
\connect zangar_geography
REVOKE ALL ON SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO geography_app;
ALTER DEFAULT PRIVILEGES FOR ROLE geography_migration IN SCHEMA public GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO geography_app;
ALTER DEFAULT PRIVILEGES FOR ROLE geography_migration IN SCHEMA public GRANT USAGE, SELECT ON SEQUENCES TO geography_app;
\connect zangar_feature_flags
REVOKE ALL ON SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO flags_app;
ALTER DEFAULT PRIVILEGES FOR ROLE flags_migration IN SCHEMA public GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO flags_app;
ALTER DEFAULT PRIVILEGES FOR ROLE flags_migration IN SCHEMA public GRANT USAGE, SELECT ON SEQUENCES TO flags_app;
SQL
