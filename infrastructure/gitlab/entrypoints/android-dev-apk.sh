#!/usr/bin/env bash
# DEV APK of one app (debug-signed, sideload only), with checksum. Usage: android-dev-apk.sh client
# Repository-level IDENTITY_ISSUER / HOME_SERVICES_URL override .github/dev.env, as on GitHub.
set -euo pipefail
cd "$(dirname "$0")/../../.."
app=${1:?client|business|pro|control}
case "$app" in client|business|pro|control) ;; *) echo "unknown app: $app" >&2; exit 2 ;; esac
endpoints=$(bash .github/dev-endpoints.sh)
while IFS='=' read -r key value; do export "$key=$value"; done <<< "$endpoints"
cd "apps/zangar_$app"
flutter pub get
python3 ../../scripts/ci/retry_infra.py --attempts 3 --delay 15 -- flutter build apk --release \
  --dart-define=ZANGAR_ENV=DEV --dart-define=ZANGAR_ISSUER="$IDENTITY_ISSUER" \
  --dart-define=ZANGAR_HOME_SERVICES_URL="$HOME_SERVICES_URL"
cd build/app/outputs/flutter-apk
sha256sum app-release.apk | tee app-release.apk.sha256
