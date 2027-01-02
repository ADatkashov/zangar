#!/usr/bin/env bash
# Puts the monitoring stack from this checkout (owned by ZANGAR-SRE: infrastructure/observability and the services'
# rule files) on the monitoring host and starts it. Targets and credentials on the host are left as they are.
# Usage: monitoring-release.sh <host> <environment>     Env: ZANGAR_SSH_USER (deploy), ZANGAR_SSH_OPTS
set -euo pipefail
die() { echo "monitoring-release: $*" >&2; exit 1; }

host=${1:-} environment=${2:-}
[[ $host =~ ^[A-Za-z0-9][A-Za-z0-9.-]*$ && $environment =~ ^(dev|stage|prod)$ ]] ||
  die "usage: monitoring-release.sh <host> <dev|stage|prod>"
root=$(cd "$(dirname "$0")/../.." && pwd)
read -ra ssh_opts <<<"${ZANGAR_SSH_OPTS:-}"
remote=(ssh "${ssh_opts[@]}" -o BatchMode=yes -o ConnectTimeout=10 "${ZANGAR_SSH_USER:-deploy}@$host")

# Only files that are in Git: nothing local to this checkout reaches the host.
git -C "$root" ls-files -z -- infrastructure/observability services/home-services/monitoring \
  services/beauty/monitoring platform/identity/monitoring \
  ':!infrastructure/observability/targets' ':!infrastructure/observability/credentials' |
  tar -C "$root" --null -T - -czf - |
  "${remote[@]}" "sudo tar -C /srv/monitoring/stack -xzf -"
"${remote[@]}" "sudo /opt/zangar/monitoring-up.sh $environment"
