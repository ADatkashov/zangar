#!/usr/bin/env bash
set -euo pipefail
umask 077
[[ ${ISOLATED_LAB:-} == yes ]] || { echo 'Use only in an isolated test environment'; exit 2; }
cd "$(dirname "$0")/../.."
echo 'Starting disposable loopback lab, using synthetic fixtures only'
jar=services/home-services/build/libs/service.jar
test -f "$jar"
port=$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1])')
result=0
pw=$(openssl rand -hex 24)
pg=$(docker run --rm -d -p 127.0.0.1::5432 -e POSTGRES_PASSWORD="$pw" -e POSTGRES_DB=hs postgres:17-alpine)
lab=$(mktemp -d)
env -i PATH="$PATH" HOME="$lab" ISOLATED_LAB=yes LAB_PORT="$port" LAB="$lab" node scripts/reliability/fixtures.mjs &
issuer_pid=$!
pid=
cleanup() {
  if [[ -n $pid ]]; then kill -TERM "$pid" 2>/dev/null || true; wait "$pid" || true; fi
  kill -TERM "$issuer_pid" 2>/dev/null || true
  if [[ -n ${load_pid:-} ]]; then kill -TERM "$load_pid" 2>/dev/null || true; fi
  wait "$issuer_pid" 2>/dev/null || true
  for f in "$lab"/{fixtures.json,accounts-*.json,ready,issuer}; do
    if [[ -f "$f" ]]; then unlink "$f"; fi
  done
  echo "Private logs in $lab"
  docker stop -t 5 "$pg" >/dev/null
}
trap cleanup EXIT
for i in {1..180}; do
  if docker exec "$pg" pg_isready -h 127.0.0.1 -U postgres -d hs >/dev/null; then break; fi
  sleep 1
done
url=jdbc:postgresql://$(docker port "$pg" 5432/tcp)/hs
env -i PATH="$PATH" HOME="$lab" DB_URL="$url" MIGRATION_USER=postgres MIGRATION_PASSWORD="$pw" SPRING_PROFILES_ACTIVE=migrate java -Xmx384m -jar "$jar" >"$lab/migrate.log" 2>&1
issuer=$(cat "$lab/issuer")
start_api() {
  env -i PATH="$PATH" HOME="$lab" DB_URL="$url" DB_USER=postgres DB_PASSWORD="$pw" PORT="$port" SERVER_ADDRESS=127.0.0.1 OIDC_AUDIENCE=zangar-api OIDC_ISSUER="$issuer" OIDC_JWK_SET_URI="$issuer/jwks" ZANGAR_CONTROL_BOOTSTRAP_SUPER_ADMINS=lab-control ZANGAR_GEO_BASE_URL=http://127.0.0.1:9 ZANGAR_GEO_ROUTER_URL=http://127.0.0.1:9 java -Xmx512m -jar "$jar" >>"$lab/api.log" 2>&1 &
  pid=$!
  for i in {1..180}; do
    kill -0 "$pid"
    if curl -sf --noproxy '*' --max-time 2 "http://127.0.0.1:$port/actuator/health/readiness" >/dev/null; then return; fi
    sleep 1
  done
  exit 1
}
start_api
run_load() {
  kill -0 "$pid" || return 1
  local fixtures="$lab/fixtures.json"
  if [[ $2 != 100 ]]; then fixtures="$lab/accounts-$2.json"; fi
  printf '%s-%s' "${stage:-$1}" "$2" >"$lab/stage"
  env -i PATH="$PATH" HOME="$lab" LAB_PORT="$port" FIXTURES="$fixtures" ISOLATED_LAB=yes node scripts/reliability/load.mjs "$@"
}
kill -USR2 "$issuer_pid"
for i in {1..240}; do
  kill -0 "$issuer_pid"
  if [[ -f "$lab/ready" ]]; then break; fi
  sleep 1
done
test -f "$lab/ready"
if [[ ${LAB_PROFILE:-full} == baseline ]]; then
  # The nightly regression budget: only the stages that must pass without a single failure.
  run_load orders 100 >"$lab/orders-100" || result=1
  run_load signed-catalog 100 >"$lab/catalog-100" || result=1
  run_load signed-catalog 500 >"$lab/catalog-500" || result=1
  cat "$lab"/{orders-100,catalog-100,catalog-500}
  python3 scripts/reliability/budget.py "$lab"/{orders-100,catalog-100,catalog-500} || result=1
  cat "$lab/metrics"
  echo
  exit "$result"
fi
run_load orders 100 || result=1
# Only HTTP 429 is an expected guest-mode failure.
if ! run_load catalog 100 >"$lab/guest"; then
  python3 - "$lab/guest" <<'PYEND' || result=1
import json,sys
report=json.loads(open(sys.argv[1]).readlines()[-1])
assert report["failures"] > 0 and report["errors"] == {"catalog.429": report["failures"]}
PYEND
fi
cat "$lab/guest"
sleep 2
for n in 100 500 1000 5000; do
  run_load signed-catalog "$n" || { result=1; break; }
  sleep 3
done
run_load reconnect 100 || result=1
run_load signed-reconnect 100 || result=1

echo "Planned local outage follows the first recovery wave."
run_load recovery 100 &
load_pid=$!
sleep 3
kill -TERM "$pid"
wait "$pid" || true
pid=
sleep 2
start_api
wait "$load_pid" || echo "Recovery includes planned downtime"
load_pid=
echo "Post-restart verification"
stage=restored run_load signed-catalog 100 || result=1
cat "$lab/metrics"
echo
exit "$result"
