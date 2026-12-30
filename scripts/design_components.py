#!/usr/bin/env python3
"""Component checks (stdlib only).

  validate   registry entries point at real Dart symbols; apps do not redeclare shared widgets; the design package has
             no new hard-coded styles
  report     hard-coded style counts per app and package (information only)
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
GENERATED = "tokens.g.dart"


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


def registry_errors(data, root):
    errors, names = [], set()
    for entry in data.get("components", []):
        name = entry.get("name")
        if not name or name in names:
            errors.append(f"component name missing or duplicated: {name!r}")
        names.add(name)
        for ref in entry.get("dart", []):
            path = root / ref["file"]
            if not path.is_file():
                errors.append(f"{name}: file does not exist: {ref['file']}")
            elif not re.search(rf"\b{re.escape(ref['symbol'])}\b", path.read_text(encoding="utf-8")):
                errors.append(f"{name}: symbol {ref['symbol']} not found in {ref['file']}")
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


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("command", choices=("validate", "report"))
    command = parser.parse_args(argv).command
    if command == "report":
        for lib in sorted([*ROOT.glob("apps/*/lib"), *ROOT.glob("packages/*/lib")]):
            counts = hardcoded(lib)
            if any(counts.values()):
                print(f"{lib.parent.relative_to(ROOT)}: " + " ".join(f"{k}={v}" for k, v in counts.items()))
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
