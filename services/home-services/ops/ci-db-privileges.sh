#!/usr/bin/env bash
# Verify a live-role upgrade from V2 and runtime grants on real PostgreSQL 16.
# Usage: ops/ci-db-privileges.sh <image>
set -euo pipefail
img=${1:?image}; here=$(cd "$(dirname "$0")" && pwd)
net=zhs-priv; pg=zhs-priv-pg
docker network create $net >/dev/null
trap 'docker rm -f $pg >/dev/null 2>&1 || true; docker network rm $net >/dev/null 2>&1 || true' EXIT
sup=$(openssl rand -hex 16); mig=$(openssl rand -hex 16); echo "::add-mask::$sup"; echo "::add-mask::$mig"
docker run -d --name $pg --network $net -p 127.0.0.1:55433:5432 -e POSTGRES_PASSWORD="$sup" postgres:16 >/dev/null
for i in $(seq 1 40); do docker exec $pg pg_isready -U postgres >/dev/null 2>&1 && break; sleep 1; done; sleep 2
docker exec $pg psql -U postgres -v ON_ERROR_STOP=1 -q \
  -c "CREATE ROLE home_services_migrator LOGIN CREATEROLE PASSWORD '$mig'" \
  -c "CREATE DATABASE zangar_home_services OWNER home_services_migrator"
export ADMIN_URL="postgresql://home_services_migrator:$mig@127.0.0.1:55433/zangar_home_services?sslmode=disable"
provision="$here/db-provision.sh"
"$provision" role
migrate() {
  docker run --rm --network "$net" -e SPRING_PROFILES_ACTIVE=migrate -e DB_URL="jdbc:postgresql://$pg:5432/zangar_home_services" \
    -e MIGRATION_USER=home_services_migrator -e MIGRATION_PASSWORD="$mig" "$@" "$img"
}
migration_output() {
  local output
  output=$(migrate "$@" 2>&1) || { printf '%s\n' "$output" >&2; return 1; }
  grep -E "Successfully applied|is up to date|Migrating schema" <<< "$output"
}

migration_output -e SPRING_FLYWAY_TARGET=2
pw_file=$(mktemp)
trap 'rm -f "$pw_file"; docker rm -f $pg >/dev/null 2>&1 || true; docker network rm $net >/dev/null 2>&1 || true' EXIT
PASSWORD_SINK_CMD='cat > "$APP_PASSWORD_FILE"' APP_PASSWORD_FILE="$pw_file" "$provision" rotate
if "$provision" require-inactive; then
  echo "bootstrap verification accepted an active role" >&2
  exit 1
fi

"$provision" require-active
migration_output
second_migration=$(migration_output)
grep -q 'is up to date' <<< "$second_migration"
printf '%s\n' "$second_migration"
"$provision" grants
"$provision" check-grants
PGPASSWORD=$(cat "$pw_file") psql -h 127.0.0.1 -p 55433 -U home_services_app -d zangar_home_services \
  -X -v ON_ERROR_STOP=1 -Atc 'SELECT count(*) FROM booking_event' >/dev/null

"$provision" lockdown
HS_DB_ADMIN_URL="$ADMIN_URL" python3 -m unittest discover -s "$here/tests" -v
