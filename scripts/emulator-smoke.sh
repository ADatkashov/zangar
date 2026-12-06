#!/usr/bin/env bash
# Installs a DEV APK on the running emulator, launches it, and records evidence: screenshots of the first screen (light, then dark,
# then Kazakh phone locale is NOT changed here) and the absence of crashes. Usage: emulator-smoke.sh <apk> <outdir> [package]
# Sign-in itself is not automated: the DEV SMS code must never be stored in Git or CI.
set -euo pipefail
APK=${1:?apk}; OUT=${2:?outdir}; PKG=${3:-kz.zangar.zangar_client}
mkdir -p "$OUT"
adb wait-for-device
adb shell 'while [ "$(getprop sys.boot_completed)" != 1 ]; do sleep 1; done'
adb install -r "$APK"
adb logcat -c
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null
sleep 12
adb exec-out screencap -p > "$OUT/1-launch-light.png"
adb shell cmd uimode night yes
sleep 4
adb exec-out screencap -p > "$OUT/2-launch-dark.png"
adb shell cmd uimode night no
adb shell input keyevent KEYCODE_BACK || true
adb logcat -d > "$OUT/logcat.txt" || true
if ! adb shell pidof "$PKG" >/dev/null; then echo "::error::app process is not running after launch"; grep -E "FATAL|AndroidRuntime" "$OUT/logcat.txt" | head -20 || true; exit 1; fi
if grep -E "FATAL EXCEPTION" "$OUT/logcat.txt" | grep -q .; then echo "::error::fatal exception in logcat"; grep -A12 "FATAL EXCEPTION" "$OUT/logcat.txt" | head -40; exit 1; fi
echo "app $PKG installed, launched, no crash"
