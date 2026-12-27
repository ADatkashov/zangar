#!/usr/bin/env python3
"""Preparation steps of the manual Android release workflow (.github/workflows/android-release.yml). Publishes nothing."""
import argparse
import base64
import binascii
import json
import os
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2]))
from scripts.ios.prod_config import DEV_MARKER  # noqa: E402 - one definition of "this is DEV"

REQUIRED_SECRETS = ("ANDROID_KEYSTORE_BASE64", "ANDROID_KEYSTORE_PASSWORD")


def write_keystore(env, out):
    """Decodes the keystore secret into a private file. Returns the problems; values are never echoed."""
    missing = [name for name in REQUIRED_SECRETS if not env.get(name, "").strip()]
    if missing:
        return [f"Android release signing is not configured: set {', '.join(missing)} in the android-release environment "
                "(docs/mobile/ANDROID_SIGNING.md)"]
    try:
        data = base64.b64decode("".join(env["ANDROID_KEYSTORE_BASE64"].split()), validate=True)
    except binascii.Error:
        return ["ANDROID_KEYSTORE_BASE64 is not valid base64"]
    descriptor = os.open(out, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(descriptor, "wb") as keystore:
        keystore.write(data)
    return []


def prod_firebase(app_dir, package, config):
    """The committed google-services.json is DEV's and must not ship in a release. With a PROD config (public client
    values, not a secret) it is replaced, otherwise removed and push is disabled. Returns the problems."""
    path = pathlib.Path(app_dir) / "android/app/google-services.json"
    if not config.strip():
        path.unlink(missing_ok=True)
        print("::warning::no PROD google-services.json configured; push is disabled in this build")
        return []
    if "private_key" in config or "PRIVATE KEY" in config:
        return ["PROD_GOOGLE_SERVICES_JSON contains a private key: it must be the client config, not a service account"]
    try:
        data = json.loads(config)
        project = data["project_info"]["project_id"]
        packages = [c["client_info"]["android_client_info"]["package_name"] for c in data["client"]]
    except (ValueError, KeyError, TypeError):
        return ["PROD_GOOGLE_SERVICES_JSON is not a google-services.json"]
    if DEV_MARKER.search(project):
        return ["PROD_GOOGLE_SERVICES_JSON belongs to a DEV Firebase project"]
    if package not in packages:
        return [f"PROD_GOOGLE_SERVICES_JSON has no client for {package}"]
    path.write_text(config, encoding="utf-8")
    return []


def main(argv=None):
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("keystore").add_argument("--out", required=True)
    sub.add_parser("firebase").add_argument("--app", required=True, choices=("client", "business", "pro", "control"))
    args = parser.parse_args(argv)
    if args.command == "keystore":
        found = write_keystore(os.environ, args.out)
    else:
        found = prod_firebase(f"apps/zangar_{args.app}", f"kz.zangar.zangar_{args.app}",
                              os.environ.get("PROD_GOOGLE_SERVICES_JSON", ""))
    for problem in found:
        print(f"::error::{problem}")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
