#!/usr/bin/env bash
# Writes /etc/zangar/<service>.env from one Yandex Lockbox secret, using the VM's service account (no stored key).
# Values are written single-quoted, so Compose takes them literally ($ and # included).
# Usage: fetch-secrets.sh <service> <lockbox-secret-id>. Entry keys are the environment variable names.
set -euo pipefail

service=${1:?service}
secret_id=${2:?lockbox secret id}
[[ $service =~ ^[a-z][a-z0-9-]*$ && $secret_id =~ ^[a-z0-9]+$ ]] || { echo "fetch-secrets: invalid argument" >&2; exit 1; }
env_dir=${ZANGAR_ENV_DIR:-/etc/zangar}

token=$(curl -fsS -m 10 -H 'Metadata-Flavor: Google' \
  http://169.254.169.254/computeMetadata/v1/instance/service-accounts/default/token | jq -er .access_token)
umask 077
mkdir -p "$env_dir"
tmp=$(mktemp "$env_dir/.$service.XXXXXX")
trap 'rm -f "$tmp"' EXIT
# The token goes through a config on stdin so it never appears in the process list. Values are never printed.
printf 'header = "Authorization: Bearer %s"\n' "$token" |
  curl -fsS -m 20 -K - "${ZANGAR_LOCKBOX_URL:-https://dpl.lockbox.api.yandexcloud.kz}/lockbox/v1/secrets/$secret_id/payload" |
  jq -er --arg q "'" '.entries[] | select(.textValue != null)
          | if (.key | test("^[A-Z][A-Z0-9_]*$")) and (.textValue | (test("[\r\n]") or endswith("\\") or contains("\\" + $q)) | not)
            then "\(.key)=\($q)\(.textValue | gsub($q; "\\" + $q))\($q)" else error("unsupported entry") end' >"$tmp"
mv "$tmp" "$env_dir/$service.env"
echo "fetch-secrets: wrote $env_dir/$service.env"
