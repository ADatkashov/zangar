#!/usr/bin/env bash
# Records the released image as ZANGAR_IMAGE in a service's Lockbox secret (boot.sh reads it on a new host).
# Usage: record-image.sh <secret-id> <repository@sha256:digest>     Env: YC_IAM_TOKEN
# The new version is based on the current one. Secret values are never read; the entry names are compared
# afterwards, because the API documentation does not state that omitted entries are kept.
set -euo pipefail
die() { echo "record-image: $*" >&2; exit 1; }
secret=${1:-} image=${2:-}
[[ $secret =~ ^[a-z0-9]+$ ]] || die "invalid secret id"
[[ $image =~ ^[a-z0-9./_:-]+@sha256:[0-9a-f]{64}$ ]] || die "immutable image required"
: "${YC_IAM_TOKEN:?IAM token of an identity that may add versions to this secret}"
url=${ZANGAR_LOCKBOX_CPL_URL:-https://cpl.lockbox.api.yandexcloud.kz}/lockbox/v1/secrets/$secret

# The token goes through a config on stdin, not the command line.
call() { curl -fsS -m 30 -K - "$@" <<<"header = \"Authorization: Bearer $YC_IAM_TOKEN\""; }

before=$(call "$url") || die "cannot read the secret"
base=$(jq -er .currentVersion.id <<<"$before") || die "the secret has no version yet: add its variables first"
body=$(jq -nc --arg base "$base" --arg image "$image" \
  '{baseVersionId: $base, payloadEntries: [{key: "ZANGAR_IMAGE", textValue: $image}]}')
call -H 'Content-Type: application/json' -d "$body" "$url:addVersion" >/dev/null || die "cannot add a version"

for _ in $(seq 1 "${ZANGAR_POLL_ATTEMPTS:-15}"); do
  after=$(call "$url") || die "cannot read the secret back"
  if [[ $(jq -r .currentVersion.id <<<"$after") != "$base" ]]; then
    lost=$(jq -rn --argjson a "$before" --argjson b "$after" \
      '$a.currentVersion.payloadEntryKeys - $b.currentVersion.payloadEntryKeys | join(" ")')
    [[ -z $lost ]] || die "entries missing in the new version: $lost. Make version $base current again."
    echo "record-image: recorded"
    exit 0
  fi
  sleep "${ZANGAR_POLL_INTERVAL:-2}"
done
die "the new version did not become current"
