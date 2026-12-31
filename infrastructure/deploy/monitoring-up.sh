#!/usr/bin/env bash
# On the monitoring host: refresh the targets and (re)start the stack. Usage: monitoring-up.sh <environment>
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
stack=${ZANGAR_STACK_DIR:-/srv/monitoring/stack}/infrastructure/observability
env_dir=${ZANGAR_ENV_DIR:-/etc/zangar}
environment=${1:?environment}

mkdir -p "$stack/targets" "$stack/credentials"
"$here/fetch-secrets.sh" monitoring "$(cat "$env_dir/monitoring-secret-id")"
systemctl start zangar-monitoring-targets.service || echo "monitoring-up: targets are incomplete" >&2
# The OAuth client secret Prometheus will use for metrics tokens (ZANGAR-SECURITY: a 0400 file of its own user).
quote="'"
secret=$(sed -n "s/^METRICS_CLIENT_SECRET=$quote\(.*\)$quote\$/\1/p" "$env_dir/monitoring.env")
if [[ -n $secret ]]; then
  uid=${ZANGAR_PROMETHEUS_UID:-65534}
  printf '%s' "${secret//\\$quote/$quote}" |
    install -m 0400 -o "$uid" -g "${ZANGAR_PROMETHEUS_GID:-$uid}" /dev/stdin "$stack/credentials/metrics-client-secret"
fi

# The CA that signed the hosts' certificates, for Prometheus to verify them.
ca=$(sed -n "s/^TLS_CA_B64=$quote\(.*\)$quote\$/\1/p" "$env_dir/monitoring.env")
[[ -z $ca ]] || base64 -d <<<"$ca" | install -m 0444 /dev/stdin "$stack/credentials/app-ca.crt"

# Compose reads the secret file itself: its quoting is not shell quoting. --force-recreate: the configs are bind
# mounted files, and a container keeps the old file after a release replaced it.
ENVIRONMENT=$environment docker compose --env-file "$env_dir/monitoring.env" --project-directory "$stack" \
  -f "$stack/compose.yaml" -f "$here/monitoring-compose.yaml" up -d --force-recreate
