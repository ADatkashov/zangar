#!/usr/bin/env bash
# Installs a DEV APK on the running emulator, launches it, and records evidence: screenshots of the first screen (a light start, a dark start and
# both theme switches under the running app; the phone locale is not changed here) and the absence of crashes. Usage: emulator-smoke.sh <apk> <outdir> [package]
# Sign-in itself is not automated: the DEV SMS code must never be stored in Git or CI.
set -euo pipefail
APK=${1:?apk}; OUT=${2:?outdir}; PKG=${3:-kz.zangar.zangar_client}
mkdir -p "$OUT"
# The emulator's adb transport drops now and then ("error: closed", seen right after switching night mode). Only that failure is
# retried, and only for commands that are safe to repeat; anything the app or device answers is returned as it is.
retry() {
  local tmp rc attempt
  tmp=$(mktemp -d)
  for attempt in 1 2 3; do
    rc=0
    adb "$@" >"$tmp/out" 2>"$tmp/err" || rc=$?
    cat "$tmp/err" >&2
    [ "$rc" != 0 ] && [ "$attempt" != 3 ] && grep -qE 'error: closed|device offline|no devices/emulators found|protocol fault' "$tmp/err" || break
    sleep $((attempt * 3))
    timeout 60 adb wait-for-device || true
  done
  cat "$tmp/out"
  rm -rf "$tmp"
  return "$rc"
}
live=""
# On failure, record whether the emulator itself is still there: its death looks to adb like any other error.
evidence() {
  local rc=$?
  [ -z "$live" ] || kill "$live" 2>/dev/null || true
  [ "$rc" = 0 ] && return 0
  {
    echo "exit $rc"; echo "--- emulator processes"; pgrep -af 'qemu-system|emulator' || echo "none: the emulator process is gone"
    echo "--- adb devices"; timeout 30 adb devices -l || true
    echo "--- memory"; free -m || true
    echo "--- kernel"; timeout 30 sudo -n dmesg 2>/dev/null | grep -iE 'qemu|emulator|segfault|out of memory|killed process' | tail -30
    echo "--- crash data"; ls -lR /tmp/android-* 2>/dev/null | head -40
  } >"$OUT/emulator-diagnostics.txt" 2>&1 || true
  cat "$OUT/emulator-diagnostics.txt" || true
}
trap evidence EXIT
adb wait-for-device
adb shell 'while [ "$(getprop sys.boot_completed)" != 1 ]; do sleep 1; done'
retry install -r "$APK"
retry logcat -c
# Streamed to a file while the test runs: a hung or dead emulator can no longer be asked for its log afterwards.
adb logcat >"$OUT/logcat-live.txt" 2>&1 &
live=$!
launch() {
  retry shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null
  sleep 12
}
alive() {
  if retry shell pidof "$PKG" >/dev/null; then return 0; fi
  echo "::error::app process is not running: $1"; grep -E "FATAL|AndroidRuntime" "$OUT/logcat-live.txt" | head -20 || true; exit 1
}
night() { # yes|no, screenshot name
  retry shell cmd uimode night "$1"
  sleep 6
  retry exec-out screencap -p > "$OUT/$2.png"
}
launch
retry exec-out screencap -p > "$OUT/1-launch-light.png"
alive "light start"
# A dark start and a theme switch under the running app are separate checks.
retry shell am force-stop "$PKG"
retry shell cmd uimode night yes
launch
retry exec-out screencap -p > "$OUT/2-launch-dark.png"
alive "dark start"
night no 3-switched-to-light
alive "switch to light"
night yes 4-switched-to-dark
alive "switch to dark"
retry shell cmd uimode night no
adb shell input keyevent KEYCODE_BACK || true
retry logcat -d > "$OUT/logcat.txt" || true
if grep -E "FATAL EXCEPTION" "$OUT/logcat.txt" | grep -q .; then echo "::error::fatal exception in logcat"; grep -A12 "FATAL EXCEPTION" "$OUT/logcat.txt" | head -40; exit 1; fi
echo "app $PKG installed, launched, no crash"
