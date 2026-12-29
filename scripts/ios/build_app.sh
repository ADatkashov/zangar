#!/usr/bin/env bash
# Unsigned iOS verification of one app: release device build, bundle id check, simulator build,
# launch smoke. Run from the repository root after pub get. Usage: build_app.sh <app>
set -euo pipefail
app="$1"
dir="apps/zangar_$app"
# The next app of the same runner needs the disk space.
trap 'rm -rf "$dir/build"' EXIT
defines=(--dart-define=ZANGAR_ENV=DEV --dart-define=ZANGAR_ISSUER="$ZANGAR_ISSUER" --dart-define=ZANGAR_HOME_SERVICES_URL="$ZANGAR_HOME_SERVICES_URL" --dart-define=ZANGAR_BEAUTY_URL="${ZANGAR_BEAUTY_URL:-}")

(cd "$dir" && flutter build ios --release --no-codesign "${defines[@]}")
built=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$dir/build/ios/iphoneos/Runner.app/Info.plist")
test "$built" = "kz.zangar.$app.dev" || { echo "::error::unexpected bundle id $built"; exit 1; }
(cd "$dir" && flutter build ios --simulator --debug "${defines[@]}")
bash scripts/ios/sim_smoke.sh "$dir/build/ios/iphonesimulator/Runner.app" "shots/$app"
df -h . | tail -1
