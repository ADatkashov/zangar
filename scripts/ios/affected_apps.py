#!/usr/bin/env python3
"""Which iOS apps does a diff affect? Prints a JSON list; with --shard-size, the matrix shards
(space-separated apps sharing one macOS runner).

An app's own non-Android, non-test, non-docs files affect that app; a shared package affects the
apps that depend on it (its tests, example and Android code affect none, they are not compiled for
iOS); the iOS tooling itself affects all of them. The OpenAPI files are not read by the build, so
they affect none: the Linux app workflows check the contracts. Scripts used only at
publish or planning time are never part of a build (unit tests cover them). Unknown base -> all.
"""
import argparse
import json
import re
import subprocess
import sys

APPS = ("client", "business", "pro", "control")
SHARED_PREFIXES = ("packages/", "scripts/ios/", ".github/actions/ios-flutter-setup/")
SHARED_FILES = (".github/workflows/ios.yml",)
# Packages that not every app depends on; a repository test compares this with the pubspecs.
PACKAGE_USERS = {"zangar_calendar": ("client", "pro"), "zangar_chat": ("client", "pro"),
                 "zangar_workspaces": ("business", "pro")}
NOT_COMPILED = re.compile(r"packages/[^/]+/(test|example|android)/")
NOT_BUILD_INPUTS = tuple(f"scripts/ios/{name}.py" for name in
                         ("affected_apps", "asc_signing", "green_main", "prod_config", "runner_recovery"))


def affected(paths):
    hit = set()
    for path in paths:
        if path.endswith(".md") or path in NOT_BUILD_INPUTS:
            continue
        if NOT_COMPILED.match(path):
            continue
        package = path.split("/")[1] if path.startswith("packages/") else None
        if package in PACKAGE_USERS:
            hit.update(PACKAGE_USERS[package])
            continue
        if path in SHARED_FILES or path.startswith(SHARED_PREFIXES):
            return list(APPS)
        for app in APPS:
            prefix = f"apps/zangar_{app}/"
            if path.startswith(prefix) and not path[len(prefix):].startswith(("android/", "test/", "docs/")):
                hit.add(app)
    return [a for a in APPS if a in hit]


def shards(apps, size):
    return [" ".join(apps[i:i + size]) for i in range(0, len(apps), size)]


def changed(base, head, merge_base):
    spec = [f"{base}...{head}"] if merge_base else [base, head]
    out = subprocess.run(["git", "diff", "--name-only", "--no-renames", "-z", *spec, "--"],
                         capture_output=True, check=True).stdout.decode("utf-8", errors="surrogateescape")
    return [p for p in out.split("\0") if p]


def main(argv=None):
    parser = argparse.ArgumentParser()
    parser.add_argument("--base", default="")
    parser.add_argument("--head", default="HEAD")
    parser.add_argument("--merge-base", action="store_true")
    parser.add_argument("--shard-size", type=int, default=0)
    args = parser.parse_args(argv)
    apps = list(APPS)
    if args.base.strip("0"):
        try:
            apps = affected(changed(args.base, args.head, args.merge_base))
        except subprocess.CalledProcessError:
            print("diff failed; building every app", file=sys.stderr)
    print(json.dumps(shards(apps, args.shard_size) if args.shard_size else apps))
    return 0


if __name__ == "__main__":
    sys.exit(main())
