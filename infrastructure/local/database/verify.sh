#!/bin/sh
set -eu
cd "$(dirname "$0")"
query() {
  role=$1 password=$2 database=$3 sql=$4
  docker compose exec -T -e PGPASSWORD="$password" postgres psql -X -h 127.0.0.1 -U "$role" -d "$database" -v ON_ERROR_STOP=1 -Atc "$sql"
}
deny() {
  expected=$1
  shift
  if output=$(query "$@" 2>&1); then
    echo "Unexpected permission granted: $1 $3" >&2
    exit 1
  fi
  printf '%s\n' "$output" | grep -qi "$expected"
}
for service in geography flags; do
  if [ "$service" = geography ]; then
    own=zangar_geography other=zangar_feature_flags
    app=$GEOGRAPHY_APP_PASSWORD migration=$GEOGRAPHY_MIGRATION_PASSWORD
  else
    own=zangar_feature_flags other=zangar_geography
    app=$FLAGS_APP_PASSWORD migration=$FLAGS_MIGRATION_PASSWORD
  fi
  query "${service}_migration" "$migration" "$own" 'CREATE TABLE IF NOT EXISTS isolation_probe (id integer PRIMARY KEY)'
  query "${service}_migration" "$migration" "$own" "GRANT SELECT, INSERT, UPDATE, DELETE ON isolation_probe TO ${service}_app"
  query "${service}_migration" "$migration" "$own" 'CREATE TABLE IF NOT EXISTS flyway_schema_history (installed_rank integer PRIMARY KEY)'
  deny 'permission denied for table' "${service}_app" "$app" "$own" 'INSERT INTO flyway_schema_history VALUES (1)'
  deny 'permission denied for table' "${service}_app" "$app" "$own" 'SELECT * FROM flyway_schema_history'
  query "${service}_app" "$app" "$own" 'INSERT INTO isolation_probe VALUES (1) ON CONFLICT DO NOTHING'
  test "$(query "${service}_app" "$app" "$own" 'SELECT count(*) FROM isolation_probe')" = 1
  deny 'permission denied for database' "${service}_app" "$app" "$other" 'SELECT 1'
  deny 'permission denied for database' "${service}_migration" "$migration" "$other" 'SELECT 1'
  deny 'permission denied for schema' "${service}_app" "$app" "$own" 'CREATE TABLE forbidden_probe (id integer)'
  deny 'must be owner' "${service}_app" "$app" "$own" 'DROP TABLE isolation_probe'
done
echo "Database isolation checks passed"
