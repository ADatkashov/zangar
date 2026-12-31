#!/usr/bin/env bash
# First boot of a host (new, autoscaled or recreated): fetch each service's secrets and start the image recorded in
# its Lockbox entry ZANGAR_IMAGE. The release pipeline updates that entry after a release succeeds, so a replaced
# host comes back with what was running. Usage: boot.sh <service>=<lockbox-secret-id>...
# The pair tls=<id> is the certificate: it starts the TLS proxy for the listed services (tls-proxy.sh).
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
env_dir=${ZANGAR_ENV_DIR:-/etc/zangar}
failed=0
# The proxy goes first: it does not need the services, and a slow or failing one must not keep the others closed.
services=() tls=() pairs=()
for pair in "$@"; do
  if [[ ${pair%%=*} == tls ]]; then tls=("$pair"); else services+=("${pair%%=*}") pairs+=("$pair"); fi
done
for pair in "${tls[@]}" "${pairs[@]}"; do
  service=${pair%%=*}
  fetched=0
  for _ in 1 2 3 4 5; do
    "$here/fetch-secrets.sh" "$service" "${pair#*=}" && { fetched=1; break; }
    sleep "${ZANGAR_RETRY_DELAY:-10}"
  done
  if ((!fetched)); then
    echo "boot: no secrets for $service (not set yet, or Lockbox unreachable)"
    failed=1
    continue
  fi
  if [[ $service == tls ]]; then
    "$here/tls-proxy.sh" "${services[@]}" || failed=1
    # Before the services start, so that they start with it.
    if grep -q '^ZANGAR_MONITORING_IP=.' "$env_dir/telemetry.env" 2>/dev/null; then
      "$here/otel-agent.sh" || echo "boot: services start without telemetry"
    fi
    continue
  fi
  image=$(sed -n "s/^ZANGAR_IMAGE='\(.*\)'$/\1/p" "$env_dir/$service.env")
  if [[ -z $image ]]; then
    echo "boot: no ZANGAR_IMAGE recorded for $service"
  elif ! "$here/deploy.sh" release "$service" "$image"; then
    failed=1
  fi
done
exit "$failed"
