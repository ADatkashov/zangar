#!/usr/bin/env python3
"""Validates the committed DEV google-services.json files: present files must carry the app's package id, belong to
one Firebase project, and never contain a private key (service-account material). Missing files are reported, not fatal:
an app without one builds with push disabled."""
import json, pathlib, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
APPS = ("client", "business", "pro", "control")


def check(root=ROOT):
    problems, projects = [], set()
    for app in APPS:
        path = root / f"apps/zangar_{app}/android/app/google-services.json"
        if not path.exists():
            print(f"{app}: no google-services.json (push disabled in this build)")
            continue
        text = path.read_text(encoding="utf-8")
        if "private_key" in text or '"type": "service_account"' in text:
            problems.append(f"{app}: contains service-account material - remove it and rotate the key")
            continue
        data = json.loads(text)
        packages = {c["client_info"]["android_client_info"]["package_name"] for c in data.get("client", [])}
        expected = f"kz.zangar.zangar_{app}"
        if expected not in packages:
            problems.append(f"{app}: package {sorted(packages)} does not include {expected}")
        projects.add(data["project_info"]["project_id"])
        print(f"{app}: ok project={data['project_info']['project_id']}")
    if len(projects) > 1:
        problems.append(f"apps point at different Firebase projects: {sorted(projects)} (DEV and PROD must not be mixed)")
    return problems


if __name__ == "__main__":
    issues = check()
    for i in issues:
        print("ERROR", i)
    sys.exit(1 if issues else 0)
