#!/usr/bin/env python3
"""ZANGAR Design Registry: validate screens.json and render SCREEN_REGISTRY.md."""
import argparse
import datetime
import json
import re
import sys
from collections import Counter
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import design_apis  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
REGISTRY = "docs/design-system/registry/screens.json"
DOC = "docs/design-system/SCREEN_REGISTRY.md"
COMPONENTS = "docs/design-system/registry/components.json"
NODE = re.compile(r"\d+:\d+")
ENDPOINT = re.compile(r"(GET|POST|PUT|PATCH|DELETE) /\S+")

APPS = ("client", "business", "pro", "control")
DIRECTIONS = ("home-services", "beauty", "platform")
STATUSES = ("NOT_STARTED", "REFERENCE_IMPORTED", "FIGMA_READY", "COMPONENTS_MAPPED", "FLUTTER_IMPLEMENTED",
            "BACKEND_INTEGRATED", "VISUALLY_VERIFIED", "DEV_VERIFIED", "PRODUCTION_READY")
LIGHT_DARK = ("none", "light", "dark", "both")
LANGS = ("ru", "kk", "en")
FIELDS = ("id", "app", "direction", "title", "references", "figma", "flutter", "apis", "lightDark",
          "localization", "tests", "lastChecked", "dsVersion", "status", "blockers")
LIST_FIELDS = ("references", "flutter", "apis", "localization", "tests", "blockers")
PATH_FIELDS = ("references", "flutter", "tests")
RUN_ID = re.compile(r"run \d+")
ID = re.compile(r"(CL|BZ|PR|CT)-(HS|BE|PF)-\d{3}")


def _exists(root, path):
    if not isinstance(path, str) or not path or path.startswith("/") or ".." in Path(path).parts:
        return False
    return (root / path).exists()


def figma_link_errors(screens, root):
    """A link is all null, or complete, in the design file and used by one record only."""
    path = root / COMPONENTS
    file_key = json.loads(path.read_text(encoding="utf-8")).get("figmaFileKey") if path.is_file() else None
    errors, owners = [], {}
    for record in screens:
        figma = record.get("figma") if isinstance(record, dict) else None
        if not isinstance(figma, dict) or not any(figma.values()):
            continue
        name, key, node, url = record.get("id"), figma.get("fileKey"), figma.get("nodeId"), figma.get("url")
        if not (key and isinstance(node, str) and NODE.fullmatch(node)
                and url == f"https://www.figma.com/design/{key}?node-id={node.replace(':', '-')}"):
            errors.append(f"{name}: malformed figma link")
            continue
        if file_key and key != file_key:
            errors.append(f"{name}: figma fileKey differs from components.json")
        owner = owners.setdefault((key, node), name)
        if owner != name:
            errors.append(f"{name}: figma node {node} already used by {owner}")
    return errors


def validate(data, root=ROOT, warnings=None):
    """Return a list of error strings; empty means valid.

    With a `warnings` list, vanished Flutter/test files and endpoints are reported there instead: app teams may rename
    them without touching this registry, and that must not fail their pull request.
    """
    screens = data.get("screens") if isinstance(data, dict) else None
    if not isinstance(screens, list) or not screens:
        return ["'screens' must be a non-empty list"]
    errors, seen = figma_link_errors(screens, root), set()
    operations = design_apis.spec_operations(root)
    for index, record in enumerate(screens):
        if not isinstance(record, dict):
            errors.append(f"record {index}: not an object")
            continue
        name = record.get("id") or f"record {index}"

        def bad(message):
            errors.append(f"{name}: {message}")

        missing = [f for f in FIELDS if f not in record]
        if missing:
            bad("missing fields " + ", ".join(missing))
            continue
        if not isinstance(record["id"], str) or not ID.fullmatch(record["id"]):
            bad("invalid id")
        if record["id"] in seen:
            bad("duplicate id")
        seen.add(record["id"])
        for field, allowed in (("app", APPS), ("direction", DIRECTIONS), ("status", STATUSES),
                               ("lightDark", LIGHT_DARK)):
            if record[field] not in allowed:
                bad(f"invalid {field} {record[field]!r}")
        if not isinstance(record["title"], str) or not record["title"].strip():
            bad("empty title")
        wrong = [f for f in LIST_FIELDS
                 if not isinstance(record[f], list) or not all(isinstance(v, str) for v in record[f])]
        if wrong:
            bad("not a list of strings: " + ", ".join(wrong))
            continue
        if any(lang not in LANGS for lang in record["localization"]):
            bad("invalid localization")
        figma = record["figma"]
        if not isinstance(figma, dict) or set(figma) != {"fileKey", "nodeId", "url"}:
            bad("figma must have exactly fileKey, nodeId, url")
            figma = {}
        if record["status"] in ("FIGMA_READY", "COMPONENTS_MAPPED") and not (figma.get("fileKey") and figma.get("nodeId")):
            bad(f"{record['status']} requires figma fileKey and nodeId")
        if record["dsVersion"] != "1.0.0":
            bad("dsVersion must be 1.0.0")
        checked = record["lastChecked"]
        if checked is not None:
            try:
                datetime.date.fromisoformat(checked)
            except (TypeError, ValueError):
                bad("lastChecked must be YYYY-MM-DD or null")
        for field in PATH_FIELDS:
            for path in record[field]:
                if not _exists(root, path):
                    if warnings is not None and field in ("flutter", "tests"):
                        warnings.append(f"{name}: {field} path does not exist: {path}")
                    else:
                        bad(f"{field} path does not exist: {path}")
        for entry in record["apis"]:
            if not ENDPOINT.fullmatch(entry):
                bad(f"api must be 'VERB /path': {entry}")
            elif any(operations.values()) and not design_apis.known(entry, operations):
                if warnings is None:
                    bad(f"api is in no OpenAPI spec: {entry}")
                else:
                    warnings.append(f"{name}: api is in no OpenAPI spec: {entry}")
        evidence = record.get("evidence", [])
        if not isinstance(evidence, list):
            bad("evidence must be a list")
            evidence = []
        for item in evidence:
            if not (isinstance(item, str) and (RUN_ID.fullmatch(item) or _exists(root, item))):
                bad(f"evidence is neither an existing path nor 'run <id>': {item}")
        if record["status"] in STATUSES:
            rank = STATUSES.index(record["status"])
            if record["status"] in ("VISUALLY_VERIFIED", "DEV_VERIFIED", "PRODUCTION_READY") and not evidence:
                bad(f"{record['status']} requires evidence")
            if rank >= STATUSES.index("FLUTTER_IMPLEMENTED") and not record["flutter"]:
                bad(f"{record['status']} requires flutter paths")
    return errors


def _cell(text):
    return str(text).replace("|", "\\|").replace("\n", " ")


def _table(header, rows):
    lines = ["| " + " | ".join(header) + " |", "|" + "---|" * len(header)]
    lines += ["| " + " | ".join(_cell(c) for c in row) + " |" for row in rows]
    return lines


def render(data):
    screens = data["screens"]
    out = ["# ZANGAR Screen Registry", "",
           "<!-- Generated by scripts/design_registry.py render. Do not edit by hand. -->", "",
           f"Source of truth: `registry/screens.json` ({len(screens)} records). Edit the JSON, then run",
           "`python3 scripts/design_registry.py validate` and `python3 scripts/design_registry.py render`.", "",
           "## Fields", ""]
    out += _table(("Field", "Meaning"), [
        ("id", "Stable id: app (CL, BZ, PR, CT), direction (HS, BE, PF) and number. Never renumber."),
        ("app, direction, title", "Application, business direction (platform = Super App, cross-direction) and screen name."),
        ("references", "Reference files kept in the repository; empty where the Figma frame is the only reference."),
        ("figma", "fileKey, nodeId, url of the frame the record was imported from, on the pages that predate V3.1: "
                  "not a design reference. The V3.1 node is in `v3.1/screen-node-map.json` "
                  "(see IMPLEMENTATION_READINESS.md)."),
        ("flutter", "Implementation files. Some are section level; see the record's blockers."),
        ("apis", "Endpoints reached from the record's Flutter files (`design_registry.py apis`), each present in an "
                 "OpenAPI spec. File level and incomplete; [] means nothing was derived, not that there are no calls."),
        ("lightDark", "Themes seen in captures (implemented screens) or in references (others)."),
        ("localization", "Languages evidenced by capture names or references. ru only does not mean kk/en are missing."),
        ("tests", "Test files that import the screen's code or are named by a source matrix."),
        ("lastChecked", "Latest date found in the source row or evidence notes; null if none."),
        ("dsVersion", "Design system version."),
        ("blockers", "Open gaps, deviations and pending work."),
        ("evidence", "Extra field: captures, comparison notes or CI run ids behind the status."),
    ])
    out += ["", "## Statuses (ascending)", ""]
    out += _table(("Status", "Rule"), [
        ("NOT_STARTED", "No implementation and no reference for this record (or a listed concept only)."),
        ("REFERENCE_IMPORTED", "A reference (Figma frame) exists but there is no implementation."),
        ("FIGMA_READY", "A Figma frame exists. Not used yet."),
        ("COMPONENTS_MAPPED", "Figma components are mapped to code. Not used yet."),
        ("FLUTTER_IMPLEMENTED", "Screen or a partial version exists in Flutter."),
        ("BACKEND_INTEGRATED", "Connected to the real API; visual match not confirmed."),
        ("VISUALLY_VERIFIED", "A comparison with the reference is recorded in the repository (may be headless, not a device)."),
        ("DEV_VERIFIED", "Also has recorded signed-in DEV evidence for this screen."),
        ("PRODUCTION_READY", "Nothing has this status."),
    ])
    out += ["", "## Summary by app and status", ""]
    used = [s for s in STATUSES if any(r["status"] == s for r in screens)]
    counts = Counter((r["app"], r["status"]) for r in screens)
    out += _table(("App", *used, "Total"),
                  [(a, *(counts[a, s] for s in used), sum(counts[a, s] for s in used)) for a in APPS])
    out += ["", "## Summary by app and direction", ""]
    by_direction = Counter((r["app"], r["direction"]) for r in screens)
    out += _table(("App", *DIRECTIONS), [(a, *(by_direction[a, d] for d in DIRECTIONS)) for a in APPS])
    for app in APPS:
        out += ["", f"## {app.capitalize()}", ""]
        out += _table(("ID", "Screen", "Status", "Flutter", "Theme", "Lang"), [
            (r["id"], r["title"], r["status"],
             ", ".join(Path(p).name for p in r["flutter"][:2]) + (" +" if len(r["flutter"]) > 2 else "") or "-",
             r["lightDark"], " ".join(r["localization"]) or "-")
            for r in screens if r["app"] == app])
    return "\n".join(out) + "\n"


def _shape(entries):
    return {re.sub(r"\{[^}]*\}", "{}", entry) for entry in entries}


def api_mapping(data, root, fill):
    """Coverage of the screen -> API mapping and drift from the code; `fill` writes empty fields only."""
    derived = design_apis.derive(data["screens"], root)
    filled, lines = 0, []
    for record in data["screens"]:
        found = derived.get(record["id"], [])
        if fill and found and not record["apis"]:
            record["apis"], filled = found, filled + 1
        elif record["apis"] and record["id"] in derived:
            gone = sorted(e for e in record["apis"] if _shape([e]) - _shape(found) and "{action}" not in e)
            new = sorted(e for e in found if _shape([e]) - _shape(record["apis"]))
            if gone or new:
                lines.append(f"{record['id']}: recorded only {gone}; in code only {new}")
    mapped = sum(bool(r["apis"]) for r in data["screens"])
    implemented = [r for r in data["screens"] if r["flutter"]]
    lines.append(f"apis: {mapped} records mapped, {sum(not r['apis'] for r in implemented)} of "
                 f"{len(implemented)} records with Flutter files unmapped, {filled} filled now")
    return lines


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("validate", "render", "apis"))
    parser.add_argument("--check", action="store_true", help="render: fail if the document is stale")
    parser.add_argument("--fill", action="store_true", help="apis: write derived endpoints into empty fields")
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--soft-app-paths", action="store_true", help="vanished Flutter/test paths only warn")
    args = parser.parse_args(argv)
    try:
        data = json.loads((args.root / REGISTRY).read_text(encoding="utf-8"))
    except (OSError, ValueError) as error:
        print(f"cannot read {REGISTRY}: {error}", file=sys.stderr)
        return 1
    warnings = [] if args.soft_app_paths else None
    errors = validate(data, args.root, warnings)
    for warning in warnings or []:
        print(f"::warning::{warning}")
    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    if args.command == "apis":
        print("\n".join(api_mapping(data, args.root, args.fill)))
        if args.fill:
            path = args.root / REGISTRY
            newline = "\n" if path.read_text(encoding="utf-8").endswith("\n") else ""
            path.write_text(json.dumps(data, indent=1, ensure_ascii=False) + newline, encoding="utf-8")
        return 0
    if args.command == "validate":
        print(f"OK: {len(data['screens'])} screens")
        return 0
    text, doc = render(data), args.root / DOC
    if args.check:
        if not doc.exists() or doc.read_text(encoding="utf-8") != text:
            print(f"{DOC} is stale; run scripts/design_registry.py render", file=sys.stderr)
            return 1
        print(f"OK: {DOC} is current")
        return 0
    doc.write_text(text, encoding="utf-8")
    print(f"wrote {DOC}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
