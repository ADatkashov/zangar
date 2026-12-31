#!/usr/bin/env bash
# Records the released image as ZANGAR_IMAGE in a service's Lockbox secret (boot.sh reads it on a new host).
# Usage: record-image.sh check <secret-id> <service>
#        record-image.sh record <secret-id> <service> <repository@sha256:digest>
# Env: YC_IAM_TOKEN (lives a few hours at most: obtain it for the release, do not store it).
# The new version is based on the current one. Secret values are never read; the entry names are compared
# afterwards, because the API documentation does not state that omitted entries are kept.
set -euo pipefail
die() { echo "record-image: $*" >&2; exit 1; }
mode=${1:-} secret=${2:-} service=${3:-} image=${4:-}
[[ $mode =~ ^(check|record)$ && $service =~ ^[a-z][a-z0-9-]*$ ]] || die "usage: record-image.sh check|record <secret-id> <service> [image]"
[[ $secret =~ ^[a-z0-9]+$ ]] || die "invalid secret id"
[[ $mode == check || $image =~ ^[a-z0-9./_:-]+@sha256:[0-9a-f]{64}$ ]] || die "immutable image required"
: "${YC_IAM_TOKEN:?IAM token of an identity that may add versions to this secret}"
url=${ZANGAR_LOCKBOX_CPL_URL:-https://cpl.lockbox.api.yandexcloud.kz}/lockbox/v1/secrets/$secret

# The token goes through a config on stdin, not the command line.
call() { curl -fsS -m 30 -K - "$@" <<<"header = \"Authorization: Bearer $YC_IAM_TOKEN\""; }

before=$(call "$url") || die "cannot read the secret"
# Secrets are named zangar-<env>-<service>: never write one service's image into another's.
name=$(jq -er .name <<<"$before") || die "the secret has no name"
[[ $name == zangar-*-"$service" ]] || die "secret $name does not belong to $service"
base=$(jq -er .currentVersion.id <<<"$before") || die "the secret has no version yet: add its variables first"
[[ $mode == record ]] || exit 0
note="release $service ${image##*@}"
body=$(jq -nc --arg base "$base" --arg image "$image" --arg note "$note" \
  '{description: $note, baseVersionId: $base, payloadEntries: [{key: "ZANGAR_IMAGE", textValue: $image}]}')
call -H 'Content-Type: application/json' -d "$body" "$url:addVersion" >/dev/null || die "cannot add a version"

for _ in $(seq 1 "${ZANGAR_POLL_ATTEMPTS:-15}"); do
  after=$(call "$url") || die "cannot read the secret back"
  # The description tells this release's version apart from somebody else's edit.
  if [[ $(jq -r .currentVersion.description <<<"$after") == "$note" ]]; then
    lost=$(jq -rn --argjson a "$before" --argjson b "$after" \
      '$a.currentVersion.payloadEntryKeys - $b.currentVersion.payloadEntryKeys | join(" ")')
    [[ -z $lost ]] || die "entries missing in the new version: $lost. Make version $base current again."
    echo "record-image: recorded"
    exit 0
  fi
  sleep "${ZANGAR_POLL_INTERVAL:-2}"
done
die "the new version did not become current"
