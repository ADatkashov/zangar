"""Prepare native app links and domain files in a clean release checkout."""
import argparse
import json
import re
from pathlib import Path

ROLES = ("client", "business", "pro", "control")


HOST = r"(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}"


def prepare(root, output, role, host, package, fingerprint, team, bundle, link_host=None):
    if link_host is not None and (role != "client" or not re.fullmatch(HOST, link_host)):
        raise ValueError("The deep link host is a DNS hostname and belongs to the client app")
    if role not in ROLES or not re.fullmatch(HOST, host):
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
            "associated-domains" in ios or ios.count("</dict>") != 1 or "verifiedLinkHost = '';" not in config or
            (link_host is not None and "deepLinkHost = '';" not in config)):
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
    domains = [host]
    if link_host is not None:
        # The association files of this host are served by Home Services from its configuration.
        filters += f'''            <intent-filter android:autoVerify="true">
                <action android:name="android.intent.action.VIEW"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <category android:name="android.intent.category.BROWSABLE"/>
                <data android:scheme="https" android:host="{link_host}" android:pathPrefix="/l/"/>
            </intent-filter>
'''
        if link_host != host:
            domains.append(link_host)
    applinks = "".join(f"<string>applinks:{d}</string>" for d in domains)
    files = output / host / ".well-known"
    files.mkdir(parents=True, exist_ok=False)
    android_links = [{"relation": ["delegate_permission/common.handle_all_urls"], "target": {
        "namespace": "android_app", "package_name": package, "sha256_cert_fingerprints": [fingerprint.upper()]}}]
    apple_links = {"applinks": {"apps": [], "details": [{"appID": f"{team}.{bundle}", "paths": paths}]}}
    for name, data in (("assetlinks.json", android_links), ("apple-app-site-association", apple_links)):
        (files / name).write_text(json.dumps(data, indent=2) + "\n")
    manifest.write_text(source.replace(marker, filters + marker))
    entitlement.write_text(ios.replace("</dict>", f"""    <key>com.apple.developer.associated-domains</key>
    <array>{applinks}</array>
</dict>"""))
    config = config.replace("verifiedLinkHost = '';", f"verifiedLinkHost = '{host}';")
    if link_host is not None:
        config = config.replace("deepLinkHost = '';", f"deepLinkHost = '{link_host}';")
    dart.write_text(config)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--output", type=Path, required=True)
    for name in ("role", "host", "package", "fingerprint", "team", "bundle"):
        parser.add_argument("--" + name, required=True)
    parser.add_argument("--link-host", help="domain of the marketing deep links (client only)")
    prepare(**vars(parser.parse_args()))
