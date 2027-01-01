#!/usr/bin/env python3
"""Does this pull request need the DEV APK and emulator smoke? (Owner decision 2026-12-31: otherwise main only.)

stdin: changed paths, one per line. Prints `true` for Android files, dependencies and the APK pipeline itself.
"""
import re
import sys

NEEDS = re.compile(
    r"(apps|packages)/[^/]+/(android/|pubspec\.(yaml|lock)$)"
    r"|packages/[^/]+/example/android/"
    r"|\.github/workflows/(client|business|pro|control)-app\.yml$"
    r"|\.github/(dev\.env|dev-endpoints\.sh)$"
    r"|scripts/(emulator-smoke\.sh$|android/|ci/(needs_apk|retry_infra|artifacts)\.py$)")


def needed(paths):
    return any(NEEDS.match(path) for path in paths)


if __name__ == "__main__":
    print("true" if needed(sys.stdin.read().split()) else "false")
