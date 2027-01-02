#!/usr/bin/env bash
# Logs Docker in to the Yandex Cloud Registry with the VM's short-lived service account token. No stored key.
set -euo pipefail
curl -fsS -m 10 -H 'Metadata-Flavor: Google' \
  http://169.254.169.254/computeMetadata/v1/instance/service-accounts/default/token |
  jq -er .access_token | docker login --username iam --password-stdin registry.yandexcloud.kz >/dev/null
echo "registry-login: ok"
