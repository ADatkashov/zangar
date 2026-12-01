#!/bin/bash
# LOCAL/CI first-start only: mirror production isolation. Keycloak's role is a plain, unprivileged owner of its own
# database (no superuser/createrole/createdb), and PUBLIC may not connect to other databases.
set -euo pipefail
psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d postgres -v kcpw="$KC_DB_PASSWORD" <<'SQL'
CREATE ROLE keycloak_db_user LOGIN PASSWORD :'kcpw' NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
CREATE DATABASE keycloak OWNER keycloak_db_user;
REVOKE ALL ON DATABASE keycloak FROM PUBLIC;
REVOKE CONNECT ON DATABASE postgres, template1 FROM PUBLIC;
SQL
