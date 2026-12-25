#!/usr/bin/env python3
"""Validates the committed DEV Firebase client configs (Android google-services.json and iOS GoogleService-Info.plist):
present files must carry the app's package / bundle id, belong to one Firebase project, and never contain a private key
(service-account material). Missing files are reported, not fatal: an app without one builds with push disabled."""
import json, pathlib, plistlib, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
APPS = ("client", "business", "pro", "control")


def has_secret(raw):
    return any(marker in raw for marker in (b"private_key", b"PRIVATE KEY", b'"type": "service_account"',
                                            b"<string>service_account</string>"))


def check_ios(root, app, problems, projects):
    path = root / f"apps/zangar_{app}/ios/Runner/GoogleService-Info.plist"
    if not path.exists():
        print(f"{app}: no GoogleService-Info.plist (push disabled in the iOS build)")
        return
    raw = path.read_bytes()
    if has_secret(raw):
        problems.append(f"{app}: GoogleService-Info.plist contains service-account material - remove it and rotate the key")
        return
    try:
        data = plistlib.loads(raw)
        bundle, project = data["BUNDLE_ID"], data["PROJECT_ID"]
    except Exception as error:  # plistlib raises several unrelated types for malformed input
        problems.append(f"{app}: GoogleService-Info.plist is unreadable ({type(error).__name__})")
        return
    expected = f"kz.zangar.{app}.dev"
    if bundle != expected:
        problems.append(f"{app}: iOS bundle id {bundle} is not {expected}")
    projects.add(project)
    print(f"{app}: ios ok project={project}")


def check_android(root, app, problems, projects):
    path = root / f"apps/zangar_{app}/android/app/google-services.json"
    if not path.exists():
        print(f"{app}: no google-services.json (push disabled in this build)")
        return
    text = path.read_text(encoding="utf-8")
    if has_secret(text.encode()):
        problems.append(f"{app}: contains service-account material - remove it and rotate the key")
        return
    data = json.loads(text)
    packages = {c["client_info"]["android_client_info"]["package_name"] for c in data.get("client", [])}
    expected = f"kz.zangar.zangar_{app}"
    if expected not in packages:
        problems.append(f"{app}: package {sorted(packages)} does not include {expected}")
    projects.add(data["project_info"]["project_id"])
    print(f"{app}: ok project={data['project_info']['project_id']}")


def check(root=ROOT):
    problems, projects = [], set()
    for app in APPS:
        check_android(root, app, problems, projects)
        check_ios(root, app, problems, projects)
    if len(projects) > 1:
        problems.append(f"apps point at different Firebase projects: {sorted(projects)} (DEV and PROD must not be mixed)")
    return problems


if __name__ == "__main__":
    issues = check()
    for i in issues:
        print("ERROR", i)
    sys.exit(1 if issues else 0)
