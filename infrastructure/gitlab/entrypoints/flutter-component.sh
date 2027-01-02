#!/usr/bin/env bash
# Analyze and test one Flutter app or package. Usage: flutter-component.sh apps/zangar_client
set -euo pipefail
cd "$(dirname "$0")/../../.."
dir=${1:?apps/<app> or packages/<package>}
[[ "$dir" =~ ^(apps|packages)/[a-z_]+$ ]] && [ -f "$dir/pubspec.yaml" ] || { echo "not a Flutter component: $dir" >&2; exit 2; }
cd "$dir"
flutter pub get
flutter analyze --fatal-infos
flutter test --reporter expanded
