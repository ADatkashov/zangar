"""Prepare native app links and domain files in a clean release checkout."""
import argparse
import json
import re
from pathlib import Path

ROLES = ("client", "business", "pro", "control")


def prepare(root, output, role, host, package, fingerprint, team, bundle):
    if role not in ROLES or not re.fullmatch(r"(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}", host):
        raise ValueError("Expected a DNS hostname without a scheme, port or path")
    if not re.fullmatch(r"(?:[0-9A-Fa-f]{2}:){31}[0-9A-Fa-f]{2}", fingerprint):
        raise ValueError("Expected the Play signing certificate SHA-256 fingerprint")
    if not re.fullmatch(r"[A-Z0-9]{10}", team) or not re.fullmatch(r"[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+", bundle):
        raise ValueError("Check the Apple Team ID and bundle ID")
    app = root / "apps" / f"zangar_{role}"
    android = app / "android/app"
    if package != f"kz.zangar.zangar_{role}" or f'applicationId = "{package}"' not in (android / "build.gradle.kts").read_text():
        raise ValueError("Package ID does not match the app")
    manifest = android / "src/main/AndroidManifest.xml"
    entitlement = app / "ios/Runner/Runner.entitlements"
    dart = app / "lib/verified_link_host.dart"
    source = manifest.read_text()
    ios = entitlement.read_text()
    config = dart.read_text()
    marker = '            <intent-filter>\n                <action android:name="android.intent.action.MAIN"/>'
    if (source.count(marker) != 1 or 'android:autoVerify="true"' in source or
            "associated-domains" in ios or ios.count("</dict>") != 1 or "verifiedLinkHost = '';" not in config):
        raise ValueError("Start from a clean, supported checkout")
    paths = ["orders/*", "inbox"] if role != "control" else ["orders/*", "disputes/*", "applications/*", "support"]
    paths = [f"/{role}/{p}" for p in paths]
    filters = ""
    for path in paths:
        attribute = "pathPrefix" if path.endswith("*") else "path"
        filters += f'''            <intent-filter android:autoVerify="true">
                <action android:name="android.intent.action.VIEW"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <category android:name="android.intent.category.BROWSABLE"/>
                <data android:scheme="https" android:host="{host}" android:{attribute}="{path.rstrip('*')}"/>
            </intent-filter>
'''
    files = output / host / ".well-known"
    files.mkdir(parents=True, exist_ok=False)
    android_links = [{"relation": ["delegate_permission/common.handle_all_urls"], "target": {
        "namespace": "android_app", "package_name": package, "sha256_cert_fingerprints": [fingerprint.upper()]}}]
    apple_links = {"applinks": {"apps": [], "details": [{"appID": f"{team}.{bundle}", "paths": paths}]}}
    for name, data in (("assetlinks.json", android_links), ("apple-app-site-association", apple_links)):
        (files / name).write_text(json.dumps(data, indent=2) + "\n")
    manifest.write_text(source.replace(marker, filters + marker))
    entitlement.write_text(ios.replace("</dict>", f"""    <key>com.apple.developer.associated-domains</key>
    <array><string>applinks:{host}</string></array>
</dict>"""))
    dart.write_text(config.replace("verifiedLinkHost = '';", f"verifiedLinkHost = '{host}';"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--output", type=Path, required=True)
    for name in ("role", "host", "package", "fingerprint", "team", "bundle"):
        parser.add_argument("--" + name, required=True)
    prepare(**vars(parser.parse_args()))
