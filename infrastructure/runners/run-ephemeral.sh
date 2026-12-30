#!/usr/bin/env bash
# Runs exactly one job, then destroys the container. Usage: run-ephemeral.sh linux|android /path/to/credential
# The credential file is deleted afterwards: obtain a new one for the next job (never store a long-lived token here).
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
service=${1:?linux or android}
credential=$(realpath -e "${2:?credential file}")
: "${RUNNER_REPOSITORY:?OWNER/REPO}"
case "$service" in linux|android) ;; *) echo "unknown service $service" >&2; exit 2 ;; esac
case "$credential" in "$(realpath "$here/../..")"/*) echo "keep the credential outside the repository" >&2; exit 2 ;; esac
files=(-f "$here/compose.yaml")
[ "$service" = android ] && [ -e /dev/kvm ] && files+=(-f "$here/compose.kvm.yaml") && export KVM_GID="${KVM_GID:-$(stat -c %g /dev/kvm)}"
# Compose mounts the file with its host owner and mode, and the container user is a different uid: hand it a
# world-readable copy inside a private (0700) directory, and remove both copies when the job ends.
private=$(mktemp -d)
trap 'rm -rf "$private" "$credential"' EXIT
install -m 0444 "$credential" "$private/runner_credential"
export RUNNER_CREDENTIAL_FILE="$private/runner_credential"
docker compose "${files[@]}" run --rm -T "$service"
