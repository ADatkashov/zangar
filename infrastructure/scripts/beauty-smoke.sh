#!/usr/bin/env bash
# Read-only smoke of a deployed Beauty service: readiness incl. DB, public catalogue served from the database, authentication enforced,
# management surface closed. Usage: beauty-smoke.sh <base url>
set -euo pipefail
url=${1:?base url}; url=${url%/}
curl -fsS -m 60 --retry 30 --retry-all-errors --retry-delay 10 "$url/actuator/health/readiness" | jq -e '.status == "UP"' >/dev/null
echo "readiness UP"
expect() { # path, expected status
  code=$(curl -s -m 60 -o /dev/null -w '%{http_code}' "$url$1"); echo "GET $1 -> $code"
  [ "$code" = "$2" ] || { echo "expected $2 for $1" >&2; exit 1; }
}
# Beauty reads the direction switch from Feature Flags and treats no answer as "off". On the free tier that
# service needs well over a minute to wake, so ask until it answers. A switch that stays off still fails.
enabled=false
for _ in $(seq 1 "${DIRECTION_ATTEMPTS:-18}"); do
  enabled=$(curl -s -m 60 "$url/api/v1/public/status" | jq -r '.enabled // false' 2>/dev/null) || enabled=false
  [ "$enabled" = true ] && break
  sleep "${DIRECTION_PAUSE:-10}"
done
[ "$enabled" = true ] || { echo "Beauty direction is off, or Feature Flags never answered" >&2; exit 1; }
echo "direction enabled"
expect /api/v1/public/categories 200
expect /api/v1/public/salons 200
expect /api/v1/catalog/categories 401
expect /api/v1/consumer/favorites/salons 401
for path in /actuator/prometheus /actuator/env; do
  code=$(curl -s -m 60 -o /dev/null -w '%{http_code}' "$url$path"); echo "GET $path -> $code"
  [ "$code" != 200 ] || { echo "$path must not be public" >&2; exit 1; }
done
