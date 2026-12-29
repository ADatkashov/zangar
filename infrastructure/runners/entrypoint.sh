#!/usr/bin/env bash
# One container, one job. The single credential is read from a mounted file, never from the image or the environment.
#   /run/secrets/runner_credential   a just-in-time config (RUNNER_CREDENTIAL_KIND=jit, preferred, single use)
#                                    or a registration token (RUNNER_CREDENTIAL_KIND=token, expires in one hour)
set -euo pipefail
die() { echo "entrypoint: $*" >&2; exit 1; }

dist=${RUNNER_DIST:-/opt/actions-runner}
work=${RUNNER_DIR:-/runner}
file=${RUNNER_CREDENTIAL_FILE:-/run/secrets/runner_credential}

[ "$(id -u)" -ne 0 ] || die "refusing to run as root"
[ ! -S "${RUNNER_DOCKER_SOCKET:-/var/run/docker.sock}" ] || die "refusing to run with the host Docker socket mounted"
[[ "${RUNNER_REPOSITORY:-}" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || die "RUNNER_REPOSITORY must be OWNER/REPO"
[ -s "$file" ] || die "credential file is missing or empty"
[ -z "$(ls -A "$work" 2>/dev/null)" ] || die "$work is not empty: start a new container for every job"

mkdir -p "$work/home" "$work/_work"
cp -a "$dist/." "$work/"
cd "$work"
case "${RUNNER_CREDENTIAL_KIND:-jit}" in
  jit) exec ./run.sh --jitconfig "$(cat "$file")" ;;
  token)
    ./config.sh --unattended --ephemeral --disableupdate \
      --url "https://github.com/$RUNNER_REPOSITORY" --token "$(cat "$file")" \
      --name "${RUNNER_NAME:-zangar-$(hostname)}" --labels "${RUNNER_LABELS:-zangar-trusted}" --work "$work/_work"
    exec ./run.sh ;;
  *) die "RUNNER_CREDENTIAL_KIND must be jit or token" ;;
esac
