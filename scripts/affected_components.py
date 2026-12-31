"""Conservative component selection for CI; never a deployment selector."""
import argparse
import json
import subprocess
import sys
from pathlib import Path
import yaml

APPS = {"client", "business", "pro", "control"}
# Platform components own their directory under platform/<name>/ and have an independent pipeline.
# A change inside them selects only that component. Only the published contract directory
# (platform/<name>/contract/) fans out to declared dependents and apps (consumer compatibility).
PLATFORM = {"identity"}
# Shared libraries under platform/<name>/ and the services that compile them in: a change tests both.
LIBRARIES = {"db-routing": ("feature-flags", "home-services", "beauty"), "global-data": ("platform-core", "home-services", "beauty")}
APP_PACKAGES = {"zangar_identity", "zangar_design", "zangar_maps_launcher"}

def affected(paths, services):
    all_components = set(services) | {"app:" + a for a in APPS}
    selected = set()
    isolated = set()
    for path in paths:
        parts = path.split("/")
        if len(parts) >= 3 and parts[0] == "platform" and parts[1] in PLATFORM and parts[1] in services:
            selected.add(parts[1])
            if parts[2] != "contract":
                isolated.add(parts[1])
        elif len(parts) >= 3 and parts[0] == "platform" and parts[1] in LIBRARIES:
            selected.add(parts[1])
            selected.update(name for name in LIBRARIES[parts[1]] if name in services)
        elif len(parts) >= 3 and parts[0] == "packages" and parts[1] in APP_PACKAGES:
            selected.update("app:" + a for a in APPS)
        elif len(parts) >= 3 and parts[0] == "services" and parts[1] in services:
            selected.add(parts[1])
        elif len(parts) >= 3 and parts[0] == "apps" and parts[1].removeprefix("zangar_") in APPS:
            selected.add("app:" + parts[1].removeprefix("zangar_"))
        elif path.endswith(".md") and (len(parts) == 1 or parts[0] == "architecture"):
            continue
        else:
            return sorted(all_components)
    # Until contract-level consumer mapping exists, conservatively test
    # declared transitive consumers and app consumers of backend changes.
    # A platform component touched only outside its contract directory does not fan out.
    isolated_only = {n for n in isolated if not any(
        p.startswith(f"platform/{n}/contract/") for p in paths)}
    changed = True
    while changed:
        before = len(selected)
        for name, spec in services.items():
            if selected.difference(isolated_only).intersection(spec.get("dependencies", [])):
                selected.add(name)
        changed = len(selected) != before
    if selected.difference(isolated_only).intersection(services):
        selected.update("app:" + a for a in APPS)
    return sorted(selected)

def affected_for_diff(base, head, services, *, merge_base=False):
    if not base or not head:
        return affected([""], services)
    revision_range = f"{base}...{head}" if merge_base else f"{base}..{head}"
    diff = subprocess.run(
        ["git", "diff", "--name-only", "--no-renames", "-z", revision_range, "--"],
        capture_output=True,
        check=False,
    )
    if diff.returncode:
        print("Git diff unavailable. Selecting every component.", file=sys.stderr)
        return affected([""], services)
    paths = diff.stdout.decode("utf-8", errors="surrogateescape").split("\0")
    return affected(paths[:-1], services)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("paths", nargs="*")
    parser.add_argument("--git-diff", nargs=2, metavar=("BASE", "HEAD"))
    parser.add_argument("--merge-base", action="store_true")
    parser.add_argument("--all", action="store_true")
    args = parser.parse_args()
    if args.merge_base and not args.git_diff:
        parser.error("--merge-base requires --git-diff")
    if sum((bool(args.paths), bool(args.git_diff), args.all)) > 1:
        parser.error("choose paths, --git-diff, or --all")
    registry = yaml.safe_load(Path("architecture/service-registry.yaml").read_text())
    services = registry["services"]
    if args.git_diff:
        selected = affected_for_diff(*args.git_diff, services, merge_base=args.merge_base)
    else:
        selected = affected([""] if args.all else args.paths, services)
    print(json.dumps(selected))
