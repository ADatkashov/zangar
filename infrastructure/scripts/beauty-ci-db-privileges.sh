#!/usr/bin/env bash
# The order of the Beauty DB workflow on real PostgreSQL 16, with the service image as the Flyway job.
# Usage: infrastructure/scripts/beauty-ci-db-privileges.sh <image>
set -euo pipefail
img=${1:?image}; here=$(cd "$(dirname "$0")" && pwd)
net=zbeauty-priv; pg=zbeauty-priv-pg
pw_file=$(mktemp)
trap 'rm -f "$pw_file"; docker rm -f $pg >/dev/null 2>&1 || true; docker network rm $net >/dev/null 2>&1 || true' EXIT
docker network create $net >/dev/null
sup=$(openssl rand -hex 16); mig=$(openssl rand -hex 16); echo "::add-mask::$sup"; echo "::add-mask::$mig"
docker run -d --name $pg --network $net -p 127.0.0.1:55434:5432 -e POSTGRES_PASSWORD="$sup" postgres:16 >/dev/null
for i in $(seq 1 40); do docker exec $pg pg_isready -h 127.0.0.1 -U postgres >/dev/null 2>&1 && break; sleep 1; done
docker exec $pg psql -U postgres -v ON_ERROR_STOP=1 -q \
  -c "CREATE ROLE beauty_migrator LOGIN CREATEROLE PASSWORD '$mig'" \
  -c "CREATE DATABASE zangar_beauty OWNER beauty_migrator"
export ADMIN_URL="postgresql://beauty_migrator@127.0.0.1:55434/zangar_beauty?sslmode=disable" PGPASSWORD="$mig"
provision="$here/beauty-db-provision.sh"
migrate() {
  docker run --rm --network "$net" -e SPRING_PROFILES_ACTIVE=migrate -e DB_URL="jdbc:postgresql://$pg:5432/zangar_beauty" \
    -e MIGRATION_USER=beauty_migrator -e MIGRATION_PASSWORD="$mig" "$img" > flyway.log 2>&1 || { tail -n 40 flyway.log; return 1; }
  grep -oE "Successfully applied [0-9]+ migration[s]?|is up to date" flyway.log | sort -u
}

"$provision" role
"$provision" require-inactive
migrate
second=$(migrate)
grep -q 'is up to date' <<< "$second"
"$provision" grants
PASSWORD_SINK_CMD='cat > "$APP_PASSWORD_FILE"' APP_PASSWORD_FILE="$pw_file" "$provision" rotate
"$provision" require-active
"$provision" grants
"$provision" check-grants
app_url="postgresql://beauty_app@127.0.0.1:55434/zangar_beauty?sslmode=disable"
PGPASSWORD=$(cat "$pw_file") psql "$app_url" -X -v ON_ERROR_STOP=1 -Atc 'SELECT count(*) FROM appointment_event' >/dev/null
for sql in 'CREATE TABLE pwn(x int)' 'SELECT * FROM flyway_schema_history' 'DELETE FROM appointment_event' 'SET ROLE beauty_migrator'; do
  if PGPASSWORD=$(cat "$pw_file") psql "$app_url" -X -v ON_ERROR_STOP=1 -Atc "$sql" >/dev/null 2>&1; then
    echo "runtime role must be refused: $sql" >&2; exit 1
  fi
done
"$provision" lockdown
"$provision" require-inactive
echo "beauty runtime role is least-privilege"
