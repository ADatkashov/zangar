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

read -ra ssh_opts <<<"${ZANGAR_SSH_OPTS:-}"
remote() { # host deploy.sh-arguments...
  local host=$1
  shift
  ssh "${ssh_opts[@]}" -o BatchMode=yes "${ZANGAR_SSH_USER:-deploy}@$host" sudo /opt/zangar/deploy.sh "$@"
}

# What every host runs now, read before anything changes: an unreachable host stops the rollout here.
declare -A before
for host in "$@"; do
  status=$(remote "$host" status "$service") || die "cannot read the state of $host; nothing changed"
  before[$host]=$(sed -n 's/^current=//p' <<<"$status")
done

updated=()
for host in "$@"; do
  echo "rollout: $service on $host"
  if remote "$host" release "$service" "$image"; then
    updated+=("$host")
    continue
  fi
  echo "rollout: $host failed; restoring ${#updated[@]} updated host(s)" >&2
  left=()
  for done_host in "${updated[@]}"; do
    previous=${before[$done_host]}
    if [[ -z $previous ]] || ! remote "$done_host" release "$service" "$previous"; then
      left+=("$done_host")
    fi
  done
  ((${#left[@]} == 0)) || die "stopped; these hosts still run the new image: ${left[*]}"
  die "stopped at $host; updated hosts were restored"
done

if [[ -n ${ZANGAR_LOCKBOX_SECRET_ID:-} ]]; then
  "$here/record-image.sh" "$ZANGAR_LOCKBOX_SECRET_ID" "$image" ||
    die "released, but ZANGAR_IMAGE was not recorded: new hosts would start the old image"
fi
echo "rollout: $service runs $image on $# host(s)"
