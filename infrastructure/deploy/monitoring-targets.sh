#!/usr/bin/env bash
# Writes Prometheus file_sd targets for the hosts of this environment's instance groups (run by a timer on the
# monitoring host). A file is replaced only when the group was read completely, so an API error keeps the old targets.
# Usage: monitoring-targets.sh <targets-dir>
# Env: ZANGAR_GROUPS="apps=<instance-group-id> identity=<id>"; ZANGAR_METRICS_SCHEME=http|https adds the service
# metrics targets. Unset (default): node targets only; plain HTTP would send the scrape token unencrypted.
set -euo pipefail
die() { echo "monitoring-targets: $*" >&2; exit 1; }

out=${1:?targets directory}
api=${ZANGAR_COMPUTE_URL:-https://compute.api.yandexcloud.kz}
scheme=${ZANGAR_METRICS_SCHEME:-}
[[ -z $scheme || $scheme == http || $scheme == https ]] || die "ZANGAR_METRICS_SCHEME must be http or https"
[[ -n ${ZANGAR_GROUPS:-} ]] || die "ZANGAR_GROUPS is empty"

token=$(curl -fsS -m 10 -H 'Metadata-Flavor: Google' \
  "${ZANGAR_METADATA_URL:-http://169.254.169.254}/computeMetadata/v1/instance/service-accounts/default/token" |
  jq -er .access_token)

write() { # job port labels-json addresses
  local tmp
  tmp=$(mktemp "$out/.targets.XXXXXX")
  jq -Rn --arg port "$2" --argjson labels "$3" \
    '[inputs | select(length > 0) | {targets: ["\(.):\($port)"], labels: $labels}]' <<<"$4" >"$tmp"
  chmod 0644 "$tmp"
  mv "$tmp" "$out/$1-cloud.json"
}

failed=0
for pair in $ZANGAR_GROUPS; do
  group=${pair%%=*} id=${pair#*=}
  [[ $group =~ ^(apps|identity)$ && $id =~ ^[a-z0-9]+$ ]] || die "invalid group: $pair"
  addresses="" page="" complete=1
  while :; do
    # The token goes through a config on stdin so it never appears in the process list.
    if ! body=$(printf 'header = "Authorization: Bearer %s"\n' "$token" |
      curl -fsS -m 20 -K - "$api/compute/v1/instanceGroups/$id/instances?pageSize=100${page:+&pageToken=$page}"); then
      complete=0
      break
    fi
    addresses+=$(jq -r '.instances[]? | select(.status | IN("STOPPED", "DELETED", "DELETING_INSTANCE") | not)
      | .networkInterfaces[0].primaryV4Address.address // empty' <<<"$body")$'\n'
    page=$(jq -r '.nextPageToken // "" | @uri' <<<"$body")
    [[ -n $page ]] || break
  done
  if ((!complete)); then
    echo "monitoring-targets: cannot list $group; keeping the previous targets" >&2
    failed=1
    continue
  fi
  write "node-$group" 9100 "{\"group\": \"$group\"}" "$addresses"
  if [[ $group == apps && -n $scheme ]]; then
    for service in home:8081 beauty:8082 flags:8083 core:8084; do # ports: services.conf
      write "${service%:*}" "${service#*:}" "{\"__scheme__\": \"$scheme\"}" "$addresses"
    done
  fi
done
exit "$failed"
