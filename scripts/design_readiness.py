#!/usr/bin/env python3
"""Readiness of each screen for the Design V3.1 port (stdlib only, no network).

  validate   readiness.json covers every block of screens.json, and nothing is marked accepted or ready without a record
  render     write docs/design-system/IMPLEMENTATION_READINESS.md from screens.json, readiness.json and the code

`readiness.json` holds only what cannot be derived: per block the Figma acceptance and the owner's permission to
port (with their words; it may precede acceptance, the block then stays not accepted). The V3.1 node of a screen
comes from ZANGAR-FIGMA's `docs/design-system/v3.1/screen-node-map.json`; `screens.<id>.v31NodeId` overrides it.
Everything else comes from screens.json and the Flutter files it names.
"""
import argparse
import json
import pathlib
import re
import sys
from collections import Counter

ROOT = pathlib.Path(__file__).resolve().parents[1]
REGISTRY = "docs/design-system/registry/screens.json"
READINESS = "docs/design-system/registry/readiness.json"
DOC = "docs/design-system/IMPLEMENTATION_READINESS.md"
PACKAGE_LIB = "packages/zangar_design/lib"
COMPONENTS = "docs/design-system/registry/components.json"
FIGMA = "docs/design-system/registry/figma-v31.json"
NODE_MAP = "docs/design-system/v3.1/screen-node-map.json"
COMPONENT_DOC = "docs/design-system/COMPONENT_READINESS.md"
SHOWCASE = (f"{PACKAGE_LIB}/showcase.dart",)
GOLDENS = ("packages/zangar_design/test/catalog/catalog.dart", "packages/zangar_design/test/gallery_golden_test.dart")
FIGMA_STATES = ("FIGMA_PENDING", "FIGMA_QA_IN_PROGRESS", "FIGMA_ACCEPTED", "BLOCKED")
NODE = re.compile(r"\d+:\d+")
SHARED = re.compile(r"^(?:(?:abstract|final|sealed)\s+)*class\s+(Z\w+)", re.M)


def load(root, path):
    return json.loads((root / path).read_text(encoding="utf-8"))


def block_key(record):
    return record["app"], record["direction"]


def node_map(root):
    """ZANGAR-FIGMA's map, or an empty one where it does not exist."""
    path = root / NODE_MAP
    return load(root, NODE_MAP) if path.is_file() else {"screens": {}, "unmapped": {}}


def with_nodes(readiness, root):
    """Per screen extras: the mapped V3.1 node, overridden by what readiness.json records."""
    extras = {screen: {"v31NodeId": entry["v31NodeId"]} for screen, entry in node_map(root)["screens"].items()}
    for screen, extra in readiness.get("screens", {}).items():
        extras[screen] = {**extras.get(screen, {}), **extra}
    return extras


def map_errors(screens, root):
    errors, mapping = [], node_map(root)
    apps = {s["id"]: s["app"] for s in screens}
    for screen, entry in mapping["screens"].items():
        node = entry.get("v31NodeId")
        if screen not in apps:
            errors.append(f"{screen}: in the node map but not in screens.json")
        elif entry.get("app") != apps[screen]:
            errors.append(f"{screen}: node map app {entry.get('app')!r} differs from screens.json")
        elif not (isinstance(node, str) and NODE.fullmatch(node)):
            errors.append(f"{screen}: node map has a malformed v31NodeId {node!r}")
    errors += [f"{screen}: both mapped and unmapped in the node map"
               for screen in sorted(set(mapping["screens"]) & set(mapping.get("unmapped", {})))]
    return errors


def validate(readiness, screens, root):
    errors, blocks = [], {}
    for block in readiness.get("blocks", []):
        key = block_key(block)
        name = "/".join(key)
        if key in blocks:
            errors.append(f"{name}: duplicate block")
        blocks[key] = block
        if block.get("figma") not in FIGMA_STATES:
            errors.append(f"{name}: invalid figma state {block.get('figma')!r}")
        record = block.get("acceptanceRecord")
        if block.get("figma") == "FIGMA_ACCEPTED" and not (record and (root / record).is_file()):
            errors.append(f"{name}: FIGMA_ACCEPTED requires acceptanceRecord, a committed document")
        permission = block.get("ownerPermission")
        if permission and block.get("figma") != "FIGMA_ACCEPTED" and not block.get("permissionNote"):
            errors.append(f"{name}: ownerPermission before FIGMA_ACCEPTED needs permissionNote, the owner's words")
    errors += [f"{app}/{direction}: screens exist but the block is not listed"
               for app, direction in sorted({block_key(s) for s in screens} - set(blocks))]
    known = {s["id"] for s in screens}
    for screen, extra in readiness.get("screens", {}).items():
        node = extra.get("v31NodeId")
        if screen not in known:
            errors.append(f"{screen}: not in screens.json")
        elif node and not NODE.fullmatch(node):
            errors.append(f"{screen}: malformed v31NodeId {node!r}")
    return errors + map_errors(screens, root)


def state(screen, block, extra):
    """Port state of one screen. The current app code predates V3.1, so it never counts as implemented here."""
    if block["figma"] != "FIGMA_ACCEPTED":
        allowed = block.get("ownerPermission") and block["figma"] != "BLOCKED"
        return "PORT_ALLOWED_UNACCEPTED" if allowed else block["figma"]
    if not block.get("ownerPermission"):
        return "FIGMA_ACCEPTED"
    return "READY_FOR_IMPLEMENTATION" if extra.get("v31NodeId") else "BLOCKED"


def shared_widgets(root):
    names = set()
    for path in (root / PACKAGE_LIB).rglob("*.dart"):
        names.update(SHARED.findall(path.read_text(encoding="utf-8")))
    return names


def used(root, files, names, cache):
    found = set()
    for file in files:
        if file not in cache:
            path = root / file
            text = path.read_text(encoding="utf-8") if path.is_file() else ""
            cache[file] = names.intersection(re.findall(r"\bZ\w+", text))
        found |= cache[file]
    return sorted(found)


def render(readiness, screens, root):
    blocks = {block_key(b): b for b in readiness["blocks"]}
    names, cache = shared_widgets(root), {}
    extras = with_nodes(readiness, root)
    out = [
        "# Implementation readiness: Design V3.1",
        "",
        "Generated by `python3 scripts/design_readiness.py render` (ZANGAR-FLUTTER-DS). A snapshot: regenerate after",
        "changing a registry; CI checks `readiness.json`, not this file.",
        "",
        "`Now` is the status of the current, pre-V3.1 screen in `registry/screens.json`. `V3.1` is the port state. There",
        "are no named Flutter routes (all four apps use imperative Navigator), so a screen is identified by its files.",
        "`Shared` lists `zangar_design` classes named in those files (text match).",
        "",
        "## Summary",
        "",
        "| App | Domain | Screens | V3.1 | With V3.1 node | With API | With tests | With open blockers |",
        "|---|---|---|---|---|---|---|---|",
    ]
    for key in sorted(blocks):
        items = [s for s in screens if block_key(s) == key]
        if not items:
            continue
        states = Counter(state(s, blocks[key], extras.get(s["id"], {})) for s in items)
        out.append(f"| {key[0]} | {key[1]} | {len(items)} | "
                   + ", ".join(f"{k} {v}" for k, v in sorted(states.items()))
                   + f" | {sum('v31NodeId' in extras.get(s['id'], {}) for s in items)}"
                   + f" | {sum(bool(s['apis']) for s in items)} | {sum(bool(s['tests']) for s in items)}"
                   + f" | {sum(bool(s['blockers']) for s in items)} |")

    def cell(values):
        return "<br>".join(str(v).replace("|", "\\|") for v in values) or "—"

    for app in sorted({s["app"] for s in screens}):
        out += ["", f"## {app.title()}", "",
                "| ID | Screen | Domain | V3.1 | V3.1 node | Now | Flutter | API | Shared | Tests | Blockers |",
                "|---|---|---|---|---|---|---|---|---|---|---|"]
        for screen in (s for s in screens if s["app"] == app):
            extra = extras.get(screen["id"], {})
            short = [f.split("/lib/")[-1] for f in screen["flutter"]]
            out.append("| " + " | ".join((
                screen["id"], cell([screen["title"]]), screen["direction"],
                state(screen, blocks[block_key(screen)], extra), extra.get("v31NodeId") or "—", screen["status"],
                cell(short), cell(screen["apis"]), cell(used(root, screen["flutter"], names, cache)),
                str(len(screen["tests"])), str(len(screen["blockers"])),
            )) + " |")
    return "\n".join(out) + "\n"


def render_components(root):
    components = load(root, COMPONENTS)["components"]
    v31 = {c["name"].lower(): c["id"] for c in load(root, FIGMA)["components"]}

    def text(paths):
        return "".join((root / p).read_text(encoding="utf-8") for p in paths if (root / p).is_file())

    showcase, goldens = text(SHOWCASE), text(GOLDENS)
    rows, done = [], 0
    for entry in components:
        symbols = [d["symbol"] for d in entry.get("dart", [])]

        def named(source):
            return "yes" if any(re.search(rf"\b{s}\b", source) for s in symbols) else "no"

        done += bool(symbols)
        name = entry["name"]
        node = v31.get(f"v3/{name}".lower()) or v31.get(f"v3.1/{name}".lower()) or "—"
        rows.append(f"| {name} | {entry.get('category', '')} | {'<br>'.join(symbols) or 'missing'} | {node} "
                    f"| {named(showcase)} | {named(goldens)} |")
    return "\n".join([
        "# Component readiness",
        "",
        "Generated by `python3 scripts/design_readiness.py render` (ZANGAR-FLUTTER-DS). `V3.1 node` is matched by the",
        "exact component name only; `—` means no such name, not that the design lacks it. No V3.1 component is",
        "accepted. `Showcase` and `Golden` mean a symbol is named in those sources. Theme styling through",
        "`zangarLightTheme` counts as named only where the theme builder is.",
        "",
        f"{len(components)} registry components, {done} with a Flutter symbol, {len(components) - done} without.",
        "",
        "| Component | Category | Flutter | V3.1 node | Showcase | Golden |",
        "|---|---|---|---|---|---|",
        *rows,
    ]) + "\n"


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("command", choices=("validate", "render"))
    command = parser.parse_args(argv).command
    readiness, screens = load(ROOT, READINESS), load(ROOT, REGISTRY)["screens"]
    errors = validate(readiness, screens, ROOT)
    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    if command == "render":
        (ROOT / DOC).write_text(render(readiness, screens, ROOT), encoding="utf-8")
        (ROOT / COMPONENT_DOC).write_text(render_components(ROOT), encoding="utf-8")
    print(f"ok: {len(screens)} screens, {len(readiness['blocks'])} blocks")
    return 0


if __name__ == "__main__":
    sys.exit(main())
