#!/usr/bin/env bash
set -euo pipefail
export GRAFANA_PASSWORD="$(openssl rand -hex 24)"
export COMPOSE_PROJECT_NAME="obs-check-$$"
export GRAFANA_PORT=0
export COMPOSE_FILE=compose.yaml:smoke.override.yml
cloud=
trap 'docker compose down -v; rm -f ${cloud:+"$cloud"}' EXIT
docker compose config -q
python3 panels.py | docker compose run --rm -T --entrypoint promtool prometheus check rules
docker compose run --rm --entrypoint promtool prometheus check config --syntax-only /etc/prometheus/prometheus.yml
# The cloud hosts' variant of the config.
cloud=$(mktemp -p . prometheus.cloud.XXXXXX)
bash cloud-config.sh https://identity.invalid/token >"$cloud"
chmod 0644 "$cloud"
docker compose run --rm --entrypoint promtool -v "$PWD/$cloud:/tmp/cloud.yml:ro" prometheus check config --syntax-only /tmp/cloud.yml
docker compose run --rm --entrypoint sh prometheus -c 'promtool check rules /etc/prometheus/alerts.yml /etc/prometheus/slo.yml /etc/prometheus/rules/*.yml'
docker compose run --rm --no-deps --entrypoint amtool alertmanager check-config /etc/alertmanager/alertmanager.yml
docker compose run --rm --no-deps -v "$PWD/alertmanager.telegram.yml:/tmp/check.yml:ro" --entrypoint amtool alertmanager check-config /tmp/check.yml
docker compose run --rm --entrypoint promtool -v "$PWD:/config:ro" -w /config prometheus test rules rules-test.yml
docker compose run --rm collector validate --config=/etc/otelcol-contrib/config.yaml
docker compose up -d
url=http://$(docker compose port grafana 3000)
curl -fsS --retry 30 --retry-all-errors --connect-timeout 3 --max-time 10 --retry-delay 2 "$url/api/health"
test "$(curl -s -o /dev/null -w '%{http_code}' "$url/api/search")" = 401
api() { curl -fsS -u "admin:$GRAFANA_PASSWORD" "$url/api/$1"; }
sleep 5
api 'search?type=dash-db' | python3 -c 'import json,sys; assert len(json.load(sys.stdin))==17'
api 'datasources/proxy/uid/prom/api/v1/query?query=up' | python3 -c 'import json,sys; assert json.load(sys.stdin)["status"]=="success"'
docker compose ps --services --status running | grep -c . | grep -x 8
# The synthetic path end to end: the exporter probes a URL of the private network.
probe='http://blackbox:9115/probe?module=http_2xx&target=http://prometheus:9090/-/healthy'
docker compose exec -T prometheus wget -qO- "$probe" | grep -x 'probe_success 1'
# The monitoring host watches its own disk.
for _ in $(seq 30); do
  api 'datasources/proxy/uid/prom/api/v1/query?query=node_filesystem_avail_bytes%7Binstance%3D%22monitoring%22%2Cmountpoint%3D%22%2F%22%7D' |
    python3 -c 'import json,sys; sys.exit(not json.load(sys.stdin)["data"]["result"])' && disk=ok && break
  sleep 3
done
test "${disk:-}" = ok
api 'datasources/proxy/uid/prom/api/v1/query?query=count(node_filesystem_size_bytes%7Binstance%3D%22monitoring%22%2Cmountpoint%3D~%22%2Fetc%2F.*%22%7D)' |
  python3 -c 'import json,sys; assert json.load(sys.stdin)["data"]["result"]==[]'
# Inhibition: an unreachable instance mutes its own symptoms and nothing of a healthy one.
amtool() { docker compose exec -T alertmanager amtool --alertmanager.url=http://localhost:9093 "$@"; }
amtool alert add alertname=TargetDown job=demo instance=a
amtool alert add alertname=PoolPressure job=demo instance=a
amtool alert add alertname=PoolPressure job=demo instance=b
sleep 2
muted=$(amtool alert query --inhibited -o json job=demo | python3 -c 'import json,sys; print(sorted(x["labels"]["alertname"]+":"+x["labels"]["instance"] for x in json.load(sys.stdin) if x["status"]["inhibitedBy"]))')
test "$muted" = "['PoolPressure:a']"
python3 trace_smoke.py
