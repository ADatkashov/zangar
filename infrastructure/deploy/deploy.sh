#!/usr/bin/env bash
# Release or roll back one service on one host. Usage:
#   deploy.sh release <service> <repository@sha256:digest>
#   deploy.sh rollback <service>
#   deploy.sh restore <service> <image> [previous]   (rollout.sh: undo a release, keeping the earlier rollback target)
#   deploy.sh status <service>
# A release that does not become healthy is replaced by the previous image before the script exits non-zero.
# Run it host by host behind the load balancer; the health check takes the restarting host out of rotation.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
state_dir=${ZANGAR_STATE_DIR:-/var/lib/zangar/releases}
env_dir=${ZANGAR_ENV_DIR:-/etc/zangar}
health_timeout=${ZANGAR_HEALTH_TIMEOUT:-180}
health_interval=${ZANGAR_HEALTH_INTERVAL:-5}

die() { echo "deploy: $*" >&2; exit 1; }

command_name=${1:-}
service=${2:-}
[[ $command_name =~ ^(release|rollback|restore|status)$ ]] || die "usage: deploy.sh release|rollback|status <service> [image@sha256:...]"
[[ $service =~ ^[a-z][a-z0-9-]*$ ]] || die "invalid service name"

read -r _ host_port container_port health_path memory < <(grep -E "^${service}[[:space:]]" "$here/services.conf") \
  || die "unknown service: $service (see services.conf)"

mkdir -p "$state_dir"
current_file=$state_dir/$service.current
previous_file=$state_dir/$service.previous
read_state() { [[ -f $1 ]] && cat "$1" || true; }

if [[ $command_name == status ]]; then
  echo "current=$(read_state "$current_file")"
  echo "previous=$(read_state "$previous_file")"
  exit 0
fi

# One release per service at a time.
exec 9>"$state_dir/$service.lock"
flock -n 9 || die "another release of $service is running"

env_file=$env_dir/$service.env
[[ -r $env_file ]] || die "missing $env_file (see fetch-secrets.sh)"

files=(-f "$here/compose.yaml")
[[ -f $here/compose.$service.yaml ]] && files+=(-f "$here/compose.$service.yaml")
# Traces and logs: only for the Spring services, only with a collector address and the agent in place (otel-agent.sh).
otel_dir=${ZANGAR_OTEL_DIR:-/var/lib/zangar/otel}
telemetry_value() { sed -n "s/^$1=//p" "$env_dir/telemetry.env" 2>/dev/null || true; }
monitoring_ip=$(telemetry_value ZANGAR_MONITORING_IP)
telemetry=()
if [[ $service != identity && -n $monitoring_ip && -r $otel_dir/agent.jar && -r $otel_dir/ca.crt ]]; then
  telemetry=(-f "$here/compose.telemetry.yaml")
fi
host_ip=${ZANGAR_HOST_IP:-$(ip -4 route get 1.1.1.1 2>/dev/null | sed -n 's/.* src \([0-9.]*\).*/\1/p')}

start() { # image
  IMAGE=$1 ENV_FILE=$env_file HOST_PORT=$host_port CONTAINER_PORT=$container_port MEM_LIMIT=$memory \
    ZANGAR_HOST_IP=$host_ip ZANGAR_SERVICE=$service ZANGAR_OTEL_DIR=$otel_dir ZANGAR_MONITORING_IP=$monitoring_ip \
    ZANGAR_ENVIRONMENT="$(telemetry_value ZANGAR_ENVIRONMENT)" docker compose -p "zangar-$service" "${files[@]}" "${telemetry[@]}" up -d --remove-orphans
}

healthy() {
  local deadline=$((SECONDS + health_timeout))
  while ((SECONDS < deadline)); do
    curl -fsS -m 5 -o /dev/null "http://127.0.0.1:$host_port$health_path" && return 0
    sleep "$health_interval"
  done
  return 1
}

# Brings a service back: should the agent be what keeps it from starting, it starts without telemetry.
recover() { # image
  start "$1" && healthy && return 0
  ((${#telemetry[@]})) || return 1
  echo "deploy: retrying $service without telemetry" >&2
  telemetry=()
  start "$1" && healthy
}

current=$(read_state "$current_file")
if [[ $command_name == release || $command_name == restore ]]; then
  target=${3:-}
  [[ $target =~ ^[a-z0-9./_:-]+@sha256:[0-9a-f]{64}$ ]] || die "release needs an immutable image: repository@sha256:<64 hex>"
else
  target=$(read_state "$previous_file")
  [[ -n $target ]] || die "no previous release of $service to roll back to"
fi

# The registry token from the VM's service account lives a few hours, so log in for every release.
if [[ $target == registry.yandexcloud.kz/* ]]; then
  "$here/registry-login.sh" >/dev/null || die "cannot log in to the registry; $service left unchanged"
fi

# Pull before touching the running container: a missing image changes nothing.
docker pull "$target" >/dev/null || die "cannot pull $target; $service left unchanged"

if start "$target" && healthy; then
  if [[ $command_name == restore ]]; then
    # The rejected image must not become the rollback target.
    if [[ -n ${4:-} ]]; then echo "$4" >"$previous_file"; else rm -f "$previous_file"; fi
  elif [[ -n $current && $current != "$target" ]]; then echo "$current" >"$previous_file"; fi
  echo "$target" >"$current_file"
  echo "deploy: $service is healthy on $target"
  exit 0
fi

echo "deploy: $service did not become healthy on $target" >&2
if [[ -n $current && $current != "$target" ]]; then
  if recover "$current"; then
    die "restored the previous image $current"
  fi
  die "RESTORE FAILED: $service is down, previous image $current did not become healthy"
fi
# A new host has nothing to restore: the image itself, without telemetry, is better than no service.
if ((${#telemetry[@]})) && telemetry=() && start "$target" && healthy; then
  echo "$target" >"$current_file"
  echo "deploy: $service is healthy on $target WITHOUT telemetry" >&2
  exit 0
fi
die "no earlier release to restore"
