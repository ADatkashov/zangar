#!/usr/bin/env bash
# On the monitoring host: refresh the targets and (re)start the stack. Usage: monitoring-up.sh <environment>
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
stack=${ZANGAR_STACK_DIR:-/srv/monitoring/stack}/infrastructure/observability
env_dir=${ZANGAR_ENV_DIR:-/etc/zangar}
environment=${1:?environment}

# `install … /dev/stdin <file>` onto an existing file fails with uutils coreutils (Ubuntu 26.04).
put() { rm -f "${!#}" && install "$@"; }

mkdir -p "$stack/targets" "$stack/credentials"
"$here/fetch-secrets.sh" monitoring "$(cat "$env_dir/monitoring-secret-id")"
# The OAuth client secret Prometheus will use for metrics tokens (ZANGAR-SECURITY: a 0400 file of its own user).
quote="'"
secret=$(sed -n "s/^METRICS_CLIENT_SECRET=$quote\(.*\)$quote\$/\1/p" "$env_dir/monitoring.env")
if [[ -n $secret ]]; then
  uid=${ZANGAR_PROMETHEUS_UID:-65534}
  printf '%s' "${secret//\\$quote/$quote}" |
    put -m 0400 -o "$uid" -g "${ZANGAR_PROMETHEUS_GID:-$uid}" /dev/stdin "$stack/credentials/metrics-client-secret"
fi

# The CA that signed the hosts' certificates, for Prometheus to verify them.
ca=$(sed -n "s/^TLS_CA_B64=$quote\(.*\)$quote\$/\1/p" "$env_dir/monitoring.env")
# A broken value must not stop the stack: alerting comes up without the services' metrics.
if [[ -n $ca ]]; then
  if pem=$(base64 -d <<<"$ca" 2>/dev/null) && openssl x509 -noout <<<"$pem" 2>/dev/null; then
    printf '%s\n' "$pem" | put -m 0444 /dev/stdin "$stack/credentials/app-ca.crt"
  else
    echo "monitoring-up: TLS_CA_B64 is not a base64 PEM certificate; ignored" >&2
    ca=""
  fi
fi

# Service metrics: only with the client secret, the CA and the token URL; otherwise the services are not scraped.
token_url=$(sed -n "s/^METRICS_TOKEN_URL=$quote\(.*\)$quote\$/\1/p" "$env_dir/monitoring.env")
prometheus_config=prometheus.yml
if [[ -n $secret && -n $ca && -n $token_url ]] &&
  bash "$stack/cloud-config.sh" "$token_url" >"$stack/prometheus.cloud.yml.tmp"; then
  chmod 0644 "$stack/prometheus.cloud.yml.tmp"
  mv "$stack/prometheus.cloud.yml.tmp" "$stack/prometheus.cloud.yml"
  prometheus_config=prometheus.cloud.yml
else
  rm -f "$stack"/prometheus.cloud.yml* "$stack"/targets/{home,beauty,flags,core}-cloud.json
  echo "monitoring-up: METRICS_CLIENT_SECRET, TLS_CA_B64 and METRICS_TOKEN_URL are needed to scrape the services" >&2
fi
# After the config: the targets script adds the services only when they can be scraped.
systemctl start zangar-monitoring-targets.service || echo "monitoring-up: targets are incomplete" >&2

# Telegram alerts (ZANGAR-SRE's receiver): only with both values and its config; otherwise alerts stay in Alertmanager.
# The shell value wins over monitoring.env, so a half-filled secret cannot select the Telegram config.
alerting=$stack/credentials/alerting
alertmanager_config=alertmanager.yml
mkdir -p "$alerting"
chmod 0755 "$alerting"
token=$(sed -n "s/^TELEGRAM_BOT_TOKEN=$quote\(.*\)$quote\$/\1/p" "$env_dir/monitoring.env")
chat=$(sed -n "s/^TELEGRAM_CHAT_ID=$quote\(.*\)$quote\$/\1/p" "$env_dir/monitoring.env")
if [[ -n $token && -n $chat && -f $stack/alertmanager.telegram.yml ]]; then
  uid=${ZANGAR_PROMETHEUS_UID:-65534} # Alertmanager runs as the same user
  printf '%s' "$token" | put -m 0400 -o "$uid" -g "${ZANGAR_PROMETHEUS_GID:-$uid}" /dev/stdin "$alerting/telegram-bot-token"
  printf '%s' "$chat" | put -m 0400 -o "$uid" -g "${ZANGAR_PROMETHEUS_GID:-$uid}" /dev/stdin "$alerting/telegram-chat-id"
  alertmanager_config=alertmanager.telegram.yml
else
  rm -f "$alerting/telegram-bot-token" "$alerting/telegram-chat-id"
  echo "monitoring-up: Telegram is not configured; alerts are not sent anywhere" >&2
fi

# Traces and logs from the app hosts: the collector listens for them only with its own certificate.
otlp=$stack/credentials/otlp
compose_files=(-f "$stack/compose.yaml" -f "$here/monitoring-compose.yaml")
otlp_cert=$(sed -n "s/^OTLP_TLS_CERT_B64=$quote\(.*\)$quote\$/\1/p" "$env_dir/monitoring.env")
otlp_key=$(sed -n "s/^OTLP_TLS_KEY_B64=$quote\(.*\)$quote\$/\1/p" "$env_dir/monitoring.env")
# A pair that does not match would leave the collector restarting; alerting must still come up.
pubkey() { base64 -d <<<"$1" 2>/dev/null | openssl "$2" -pubout 2>/dev/null || true; }
cert_pub=$(base64 -d <<<"$otlp_cert" 2>/dev/null | openssl x509 -noout -pubkey 2>/dev/null || true)
if [[ -n $cert_pub && $cert_pub == "$(pubkey "$otlp_key" pkey)" ]]; then
  uid=${ZANGAR_COLLECTOR_UID:-10001}
  mkdir -p "$otlp"
  chmod 0755 "$otlp"
  base64 -d <<<"$otlp_cert" | put -m 0444 /dev/stdin "$otlp/cert.pem"
  base64 -d <<<"$otlp_key" | put -m 0400 -o "$uid" -g "${ZANGAR_COLLECTOR_GID:-$uid}" /dev/stdin "$otlp/key.pem"
  export ZANGAR_DEPLOY_DIR=$here
  ZANGAR_HOST_IP=${ZANGAR_HOST_IP:-$(ip -4 route get 1.1.1.1 | sed -n 's/.* src \([0-9.]*\).*/\1/p')}
  export ZANGAR_HOST_IP
  compose_files+=(-f "$here/monitoring-otlp.yaml")
else
  rm -rf "$otlp"
  echo "monitoring-up: no usable collector certificate and key; traces and logs from the app hosts are not received" >&2
fi

# Compose reads the secret file itself: its quoting is not shell quoting. --force-recreate: the configs are bind
# mounted files, and a container keeps the old file after a release replaced it.
PROMETHEUS_CONFIG=$prometheus_config ALERTMANAGER_CONFIG=$alertmanager_config ENVIRONMENT=$environment docker compose --env-file "$env_dir/monitoring.env" --project-directory "$stack" \
  "${compose_files[@]}" up -d --force-recreate
