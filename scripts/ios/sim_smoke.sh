#!/usr/bin/env bash
# Install a simulator build, launch it in light and dark appearance, screenshot, and fail if
# the process dies. Usage: sim_smoke.sh <Runner.app> <output dir>
set -euo pipefail
app="$1"; out="$2"
mkdir -p "$out"

udid=$(xcrun simctl list devices available -j | python3 -c '
import json, re, sys
best = None
for runtime, devices in json.load(sys.stdin)["devices"].items():
    match = re.search(r"SimRuntime\.iOS-([\d-]+)$", runtime)
    if not match:
        continue
    version = tuple(int(x) for x in match.group(1).split("-"))
    for d in devices:
        if d["name"].startswith("iPhone"):
            key = (version, d["name"] == "iPhone 17")
            if best is None or key > best[0]:
                best = (key, d["udid"])
if not best:
    sys.exit("no iPhone simulator available")
print(best[1])')

# `bootstatus -b` boots the device when needed; it stays booted for the next app of the job.
xcrun simctl bootstatus "$udid" -b
bundle=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")
xcrun simctl install "$udid" "$app"

fail() {
  echo "::error::$1"
  xcrun simctl spawn "$udid" log show --last 3m --style compact --predicate 'process == "Runner"' >"$out/runner.log" 2>&1 || true
  cp "$HOME"/Library/Logs/DiagnosticReports/Runner*.ips "$out/" 2>/dev/null || true
  tail -n 80 "$out/runner.log" || true
  exit 1
}

for mode in light dark; do
  xcrun simctl ui "$udid" appearance "$mode"
  # `simctl launch` prints "<bundle id>: <pid>"; simulator apps are host processes.
  pid=$(xcrun simctl launch --terminate-running-process "$udid" "$bundle" | awk '{print $NF}') || fail "$mode: launch failed"
  sleep 25
  kill -0 "$pid" 2>/dev/null || fail "$mode: the app process exited after launch"
  xcrun simctl io "$udid" screenshot "$out/$mode.png"
done
