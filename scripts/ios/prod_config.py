#!/usr/bin/env python3
"""Fail-closed checks for PROD builds: every endpoint must be set, HTTPS and not a DEV host."""
import argparse
import os
import pathlib
import plistlib
import re
import sys
from urllib.parse import urlsplit

REQUIRED = ("PROD_IDENTITY_ISSUER", "PROD_HOME_SERVICES_URL", "PROD_BEAUTY_URL", "PROD_KUNDE_WEB_URL",
            "PROD_KUNDE_SEARCH_URL", "PROD_KUNDE_ROUTING_URL", "PROD_KUNDE_TILE_URL")
# `dev` as a whole label/segment: foo-dev.onrender.com, dev.example.kz, /realms/zangar-dev
DEV_MARKER = re.compile(r"(^|[^a-z])dev([^a-z]|$)", re.I)
# Public R2 bucket the SDK uses as its DEV tile default.
DEV_HOSTS = ("localhost", "127.0.0.1", "10.0.2.2", "pub-237f2a01acb04791aad25708c16f3d8a.r2.dev")


def problems(env):
    found = []
    for name in REQUIRED:
        value = env.get(name, "").strip()
        if not value:
            found.append(f"{name} is not set")
            continue
        url = urlsplit(value)
        host = url.hostname or ""
        if url.scheme != "https" or not host or url.username:
            found.append(f"{name} must be a plain https URL")
        elif host in DEV_HOSTS or DEV_MARKER.search(host.removesuffix(".r2.dev")) or DEV_MARKER.search(url.path):
            found.append(f"{name} points to a DEV or local endpoint")
    return found


def drop_foreign_firebase(app_dir, bundle_id):
    """A DEV GoogleService-Info.plist must never ship in a PROD bundle. Returns True if removed."""
    path = pathlib.Path(app_dir) / "ios/Runner/GoogleService-Info.plist"
    if not path.exists():
        return False
    if plistlib.loads(path.read_bytes()).get("BUNDLE_ID") == bundle_id:
        return False
    path.unlink()
    return True


def main(argv=None):
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("check")
    firebase = sub.add_parser("firebase")
    firebase.add_argument("--app", required=True, choices=("client", "business", "pro", "control"))
    args = parser.parse_args(argv)
    if args.command == "firebase":
        if drop_foreign_firebase(f"apps/zangar_{args.app}", f"kz.zangar.{args.app}"):
            print("::warning::removed a GoogleService-Info.plist of another bundle id; push is disabled in this build")
        return 0
    found = problems(os.environ)
    for problem in found:
        print(f"::error::{problem}")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
