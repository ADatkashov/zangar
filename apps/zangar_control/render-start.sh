#!/bin/sh
set -eu
export SERVER_PORT="${PORT:-10000}"
export CONTROL_WEB_ORIGIN="${CONTROL_WEB_ORIGIN:-${RENDER_EXTERNAL_URL:-}}"
if [ -z "${CONTROL_WEB_OIDC_SECRET:-}" ]; then
  echo 'Control Web: Identity is not configured. Login and API access disabled.'
  set -- --spring.profiles.active=setup
fi
exec java -XX:MaxRAMPercentage=55 -XX:ActiveProcessorCount=2 -jar /app/control.jar "$@"
