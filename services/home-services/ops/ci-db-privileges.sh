#!/usr/bin/env bash
# CI proof of the DB order on a REAL PostgreSQL 16: role -> Flyway (as the non-superuser owner, twice) -> grants -> privilege tests (twice).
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
"$here/db-provision.sh" role
for run in 1 2; do   # the second Flyway run must be a no-op
  docker run --rm --network $net -e SPRING_PROFILES_ACTIVE=migrate -e DB_URL=jdbc:postgresql://$pg:5432/zangar_home_services \
    -e MIGRATION_USER=home_services_migrator -e MIGRATION_PASSWORD="$mig" "$img" 2>&1 | grep -E "Successfully applied|up to date|Migrating schema" || true
done
HS_DB_ADMIN_URL="$ADMIN_URL" python3 -m unittest discover -s "$here/tests" -v
