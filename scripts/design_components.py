#!/usr/bin/env python3
"""Component checks (stdlib only).

  validate   registry entries point at real Dart symbols; apps do not redeclare shared widgets; the design package has
             no new hard-coded styles
  drift      warn when an app gained hard-coded styles since the baseline
  report     unmapped components and hard-coded style counts per app and package (information only)
"""
import argparse
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
REGISTRY = "docs/design-system/registry/components.json"
BASELINE = "docs/design-system/registry/hardcode-baseline.json"
PACKAGE_LIB = "packages/zangar_design/lib"
CLASS = re.compile(r"^(?:(?:abstract|final|sealed|base|interface)\s+)*(?:class|enum|mixin)\s+(\w+)", re.M)
PATTERNS = {
    "color": re.compile(r"\bColor\(0x[0-9A-Fa-f]{8}\)"),
    "textStyle": re.compile(r"\bTextStyle\("),
    "radius": re.compile(r"\b(?:BorderRadius|Radius)\.circular\(\d"),
}
APP_BASELINE = "docs/design-system/registry/app-hardcode-baseline.json"
GENERATED = "tokens.g.dart"
NODE = re.compile(r"\d+:\d+")


def declared(directory):
    """Public class/enum names -> file, for every Dart file below `directory`."""
    found = {}
    for path in sorted(directory.rglob("*.dart")):
        for name in CLASS.findall(path.read_text(encoding="utf-8")):
            if not name.startswith("_"):
                found.setdefault(name, path)
    return found


def hardcoded(directory):
    counts = dict.fromkeys(PATTERNS, 0)
    for path in directory.rglob("*.dart"):
        if path.name != GENERATED:
            text = path.read_text(encoding="utf-8")
            for key, pattern in PATTERNS.items():
                counts[key] += len(pattern.findall(text))
    return counts


def declares(source, symbol):
    """Is `symbol` declared here (type, function or constant), not merely mentioned?"""
    name = re.escape(symbol)
    return bool(re.search(rf"\b(?:class|mixin|enum|extension|typedef)\s+{name}\b"
                          rf"|^(?:[\w<>?, ]+\s)?{name}\s*(?:<[^>]*>)?\("
                          rf"|^(?:const|final)\s+(?:[\w<>?, ]+\s)?{name}\s*=", source, re.M))


def registry_errors(data, root):
    errors, names, nodes = [], set(), {}
    for entry in data.get("components", []):
        name = entry.get("name")
        if not name or name in names:
            errors.append(f"component name missing or duplicated: {name!r}")
        names.add(name)
        node = entry.get("figmaNodeId")
        if node and not NODE.fullmatch(node):
            errors.append(f"{name}: malformed figmaNodeId {node!r}")
        elif node and nodes.setdefault(node, name) != name:
            errors.append(f"{name}: figmaNodeId {node} already used by {nodes[node]}")
        for ref in entry.get("dart", []):
            path = root / ref["file"]
            if not path.is_file():
                errors.append(f"{name}: file does not exist: {ref['file']}")
            elif not declares(path.read_text(encoding="utf-8"), ref["symbol"]):
                errors.append(f"{name}: symbol {ref['symbol']} is not declared in {ref['file']}")
    if not names:
        errors.append("component registry is empty")
    return errors


def duplicate_errors(root):
    shared = declared(root / PACKAGE_LIB)
    errors = []
    for lib in sorted([*root.glob("apps/*/lib"), *root.glob("packages/*/lib")]):
        if lib == root / PACKAGE_LIB:
            continue
        for name, path in declared(lib).items():
            if name in shared and name.startswith("Z"):
                errors.append(f"{path.relative_to(root)}: redeclares shared {name} ({shared[name].relative_to(root)})")
    return errors


def ratchet_errors(root):
    baseline = json.loads((root / BASELINE).read_text(encoding="utf-8"))
    current = hardcoded(root / PACKAGE_LIB)
    return [
        f"{PACKAGE_LIB}: {key} literals grew from {baseline[key]} to {count}; use tokens (tokens/tokens.json)"
        for key, count in current.items()
        if count > baseline[key]
    ]


def app_counts(root):
    return {app.name: hardcoded(app / "lib") for app in sorted(root.glob("apps/*")) if (app / "lib").is_dir()}


def drift_warnings(root):
    """Apps whose hard-coded colours, text styles or radii grew since the baseline. Warnings only: the app teams own
    their code, so a design check must not fail their pull request."""
    baseline = json.loads((root / APP_BASELINE).read_text(encoding="utf-8"))
    return [
        f"{app}: {key} literals grew from {baseline.get(app, {}).get(key, 0)} to {count}; use zangar_design tokens"
        for app, counts in app_counts(root).items()
        for key, count in counts.items()
        if count > baseline.get(app, {}).get(key, 0)
    ]


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("command", choices=("validate", "report", "drift"))
    command = parser.parse_args(argv).command
    if command == "report":
        entries = json.loads((ROOT / REGISTRY).read_text(encoding="utf-8"))["components"]
        print(f"components: {len(entries)}, without Figma node: {sum(not e.get('figmaNodeId') for e in entries)}, "
              f"without Flutter widget: {sum(not e.get('dart') for e in entries)}")
        for lib in sorted([*ROOT.glob("apps/*/lib"), *ROOT.glob("packages/*/lib")]):
            counts = hardcoded(lib)
            if any(counts.values()):
                print(f"{lib.parent.relative_to(ROOT)}: " + " ".join(f"{k}={v}" for k, v in counts.items()))
        return 0
    if command == "drift":
        for line in drift_warnings(ROOT):
            print(f"::warning::{line}")
        return 0
    data = json.loads((ROOT / REGISTRY).read_text(encoding="utf-8"))
    errors = registry_errors(data, ROOT) + duplicate_errors(ROOT) + ratchet_errors(ROOT)
    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    print(f"ok: {len(data['components'])} components")
    return 0


if __name__ == "__main__":
    sys.exit(main())
