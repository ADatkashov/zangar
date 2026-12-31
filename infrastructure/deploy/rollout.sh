#!/usr/bin/env bash
# Releases one image of one service to its hosts, one at a time, from an operator machine or a release runner.
# Usage: rollout.sh <service> <repository@sha256:digest> <host>...
# The first host that fails stops the rollout and the hosts already updated go back to the image they ran before.
# Env: ZANGAR_SSH_OPTS (e.g. "-J ubuntu@<bastion>"), ZANGAR_SSH_USER (deploy), ZANGAR_LOCKBOX_SECRET_ID
# (after success, record the image so that new hosts start it; see record-image.sh).
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
die() { echo "rollout: $*" >&2; exit 1; }

(($# >= 3)) || die "usage: rollout.sh <service> <image@sha256:...> <host>..."
service=$1 image=$2
shift 2
[[ $service =~ ^[a-z][a-z0-9-]*$ ]] || die "invalid service name"
[[ $image =~ ^[a-z0-9./_:-]+@sha256:[0-9a-f]{64}$ ]] || die "rollout needs an immutable image: repository@sha256:<64 hex>"
for host in "$@"; do
  [[ $host =~ ^[A-Za-z0-9][A-Za-z0-9.-]*$ ]] || die "invalid host: $host"
done

# Before any host changes: the secret that will be written must exist, belong to this service and be readable.
if [[ -n ${ZANGAR_LOCKBOX_SECRET_ID:-} ]]; then
  "$here/record-image.sh" check "$ZANGAR_LOCKBOX_SECRET_ID" "$service" || die "cannot record the image; nothing changed"
fi

read -ra ssh_opts <<<"${ZANGAR_SSH_OPTS:-}"
remote() { # host deploy.sh-arguments...
  local host=$1
  shift
  ssh "${ssh_opts[@]}" -o BatchMode=yes -o ConnectTimeout=10 -o ServerAliveInterval=15 \
    "${ZANGAR_SSH_USER:-deploy}@$host" sudo /opt/zangar/deploy.sh "$@"
}

# What every host runs now, read before anything changes: an unreachable host stops the rollout here.
declare -A before older
for host in "$@"; do
  status=$(remote "$host" status "$service") || die "cannot read the state of $host; nothing changed"
  before[$host]=$(sed -n 's/^current=//p' <<<"$status")
  older[$host]=$(sed -n 's/^previous=//p' <<<"$status")
done

touched=()
abort() { # message: put every host that may run the new image back, then stop
  trap '' INT TERM HUP
  local host status now left=()
  for host in "${touched[@]}"; do
    # Ask the host: a lost connection does not say whether the release finished.
    if ! status=$(remote "$host" status "$service"); then
      left+=("$host(unreachable)")
      continue
    fi
    now=$(sed -n 's/^current=//p' <<<"$status")
    [[ $now == "${before[$host]}" && $now != "$image" ]] && continue
    if [[ -z ${before[$host]} ]] || ! remote "$host" restore "$service" "${before[$host]}" ${older[$host]:+"${older[$host]}"}; then
      left+=("$host")
    fi
  done
  ((${#left[@]} == 0)) || die "$1; CHECK THESE HOSTS, not restored: ${left[*]}"
  die "$1; updated hosts were restored"
}
trap 'abort "interrupted"' INT TERM HUP

for host in "$@"; do
  # Give the load balancer time to see the previous host healthy again (two checks, 5 s apart).
  ((${#touched[@]} == 0)) || sleep "${ZANGAR_SETTLE_SECONDS:-15}"
  echo "rollout: $service on $host"
  touched+=("$host")
  remote "$host" release "$service" "$image" || abort "stopped at $host"
done
trap - INT TERM HUP

if [[ -n ${ZANGAR_LOCKBOX_SECRET_ID:-} ]]; then
  "$here/record-image.sh" record "$ZANGAR_LOCKBOX_SECRET_ID" "$service" "$image" ||
    die "released, but ZANGAR_IMAGE was not recorded: new hosts would start the old image"
fi
echo "rollout: $service runs $image on $# host(s)"
