#!/usr/bin/env python3
"""Turn an Android `google-services.json` (owner secret) into the public Firebase client options the apps need as dart-defines.

Usage:  GOOGLE_SERVICES_JSON='<json>' firebase_defines.py <android package name> [env-file]
        appends FIREBASE_DEFINES=<--dart-define args> to env-file (default: $GITHUB_ENV, else stdout); masks and warnings go to stdout

The file is NOT committed and never uploaded; only the four public client identifiers (API key, app id, project id, sender id) are
extracted, they are masked in CI logs, and a package mismatch or a missing/invalid secret leaves push OFF (the apps keep polling).
Nothing here is a server credential: the service-account key lives only on the backend (Render).
"""
import json
import os
import sys


def extract(raw: str, package: str):
    """Returns (defines dict | None, reason)."""
    if not raw or not raw.strip():
        return None, "secret not provisioned"
    try:
        doc = json.loads(raw)
        project = doc["project_info"]
        clients = [c for c in doc["client"] if c["client_info"]["android_client_info"]["package_name"] == package]
        if not clients:
            return None, f"no client for package {package}"
        client = clients[0]
        out = {
            "ZANGAR_FIREBASE_API_KEY": client["api_key"][0]["current_key"],
            "ZANGAR_FIREBASE_APP_ID": client["client_info"]["mobilesdk_app_id"],
            "ZANGAR_FIREBASE_PROJECT_ID": project["project_id"],
            "ZANGAR_FIREBASE_SENDER_ID": project["project_number"],
        }
    except (KeyError, IndexError, TypeError, ValueError):
        return None, "unreadable google-services.json"
    if not all(isinstance(v, str) and v for v in out.values()):
        return None, "incomplete google-services.json"
    return out, "ok"


def main(argv) -> int:
    if len(argv) not in (2, 3):
        print("usage: firebase_defines.py <android package> [env-file]", file=sys.stderr)
        return 2
    target = argv[2] if len(argv) == 3 else os.environ.get("GITHUB_ENV", "")
    defines, reason = extract(os.environ.get("GOOGLE_SERVICES_JSON", ""), argv[1])
    if defines is None:
        print(f"::warning::Firebase options not applied for {argv[1]} ({reason}); push stays disabled in this build")
        line = "FIREBASE_DEFINES="
    else:
        for v in defines.values():
            print(f"::add-mask::{v}")
        line = "FIREBASE_DEFINES=" + " ".join(f"--dart-define={k}={v}" for k, v in defines.items())
    if target:
        with open(target, "a", encoding="utf-8") as f:
            f.write(line + "\n")
    else:
        print(line)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
