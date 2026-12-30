#!/usr/bin/env bash
# First boot of a host (new, autoscaled or recreated): fetch each service's secrets and start the image recorded in
# its Lockbox entry ZANGAR_IMAGE. The release pipeline updates that entry after a release succeeds, so a replaced
# host comes back with what was running. Usage: boot.sh <service>=<lockbox-secret-id>...
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
env_dir=${ZANGAR_ENV_DIR:-/etc/zangar}
failed=0
for pair in "$@"; do
  service=${pair%%=*}
  if ! "$here/fetch-secrets.sh" "$service" "${pair#*=}"; then
    echo "boot: secrets of $service are not set yet"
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
