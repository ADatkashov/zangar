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
# Compose reads the secret file itself: its quoting is not shell quoting.
ENVIRONMENT=$environment docker compose --env-file "$env_dir/monitoring.env" --project-directory "$stack" \
  -f "$stack/compose.yaml" up -d
