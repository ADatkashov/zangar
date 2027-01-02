#!/usr/bin/env bash
# No host mounts, external DB URLs, published ports or network.
set -euo pipefail
id=$(docker run -d --network none --rm -e POSTGRES_HOST_AUTH_METHOD=trust postgres:17-alpine)
trap 'docker stop -t 2 "$id" >/dev/null' EXIT
for i in {1..60}; do
  docker exec "$id" pg_isready -h 127.0.0.1 -U postgres >/dev/null && break
  sleep 1
done
docker exec -i -u postgres "$id" bash -se <<'SQLDRILL'
set -euo pipefail
umask 077
for db in home beauty keycloak; do
  createdb "$db"
  psql -X -v ON_ERROR_STOP=1 "$db" -c "CREATE TABLE marker (id int PRIMARY KEY, source text); INSERT INTO marker SELECT i, '$db' FROM generate_series(1,100) i" >/dev/null
  pg_dump -Fc "$db" > /tmp/test.dump
  sha256sum /tmp/test.dump >/tmp/check
  sha256sum -c /tmp/check
  createdb "restore_$db"
  pg_restore -e -d "restore_$db" /tmp/test.dump
  psql -XAt "$db" -c 'select * from marker order by id' >/tmp/expected
  psql -XAt "restore_$db" -c 'select * from marker order by id' >/tmp/actual
  test "$(wc -l </tmp/actual)" = 100
  cmp /tmp/expected /tmp/actual
  echo "$db restore OK"
done
SQLDRILL
