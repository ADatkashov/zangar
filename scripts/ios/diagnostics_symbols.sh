#!/usr/bin/env bash
# Run only from an app's trusted, signed TestFlight build. Never use a fallback project.
set -euo pipefail
archive=build/ios/archive/Runner.xcarchive
app="$archive/Products/Applications/Runner.app"
plist="$app/GoogleService-Info.plist"
: "${EXPECTED_PROJECT:?Set the Firebase project for this release environment}"
test -f "$plist"
test "$(/usr/libexec/PlistBuddy -c 'Print :BUNDLE_ID' "$plist")" = "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")"
test "$(/usr/libexec/PlistBuddy -c 'Print :PROJECT_ID' "$plist")" = "$EXPECTED_PROJECT"
test -d "$archive/dSYMs/Runner.app.dSYM"
shopt -s nullglob
uploaders=(ios/Pods/FirebaseCrashlytics/upload-symbols "$HOME"/Library/Developer/Xcode/DerivedData/Runner-*/SourcePackages/checkouts/firebase-ios-sdk/Crashlytics/upload-symbols)
for tool in "${uploaders[@]}"; do
  if [[ -x "$tool" ]]; then
    exec "$tool" -gsp "$plist" -p ios "$archive/dSYMs"
  fi
done
echo 'Firebase Crashlytics upload-symbols not found in the iOS build' >&2
exit 1
