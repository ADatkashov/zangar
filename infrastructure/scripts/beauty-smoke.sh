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
expect /api/v1/public/categories 200
expect /api/v1/public/salons 200
expect /api/v1/catalog/categories 401
expect /api/v1/consumer/favorites/salons 401
for path in /actuator/prometheus /actuator/env; do
  code=$(curl -s -m 60 -o /dev/null -w '%{http_code}' "$url$path"); echo "GET $path -> $code"
  [ "$code" != 200 ] || { echo "$path must not be public" >&2; exit 1; }
done
