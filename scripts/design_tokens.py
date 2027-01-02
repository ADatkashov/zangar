#!/usr/bin/env python3
"""ZANGAR design token pipeline (stdlib only, no network, no CI-provider specifics).

Source snapshot: packages/zangar_design/tokens/tokens.json

  validate            check structure, aliases, layering and version
  generate [--check]  write (or verify) tokens.g.dart and tokens.lock.json
  diff --base <ref>   compare with a git ref: removed/renamed tokens and version bump
  figma-script        print the use_figma script that syncs variables into a Figma file
  compare <export>    compare a Figma variable export with the snapshot (drift report)

`validate` also warns when tokens.json differs from the committed export docs/design-system/registry/figma-variables.json.
"""
import argparse
import json
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
TOKENS = ROOT / "packages/zangar_design/tokens/tokens.json"
LOCK = ROOT / "packages/zangar_design/tokens/tokens.lock.json"
DART = ROOT / "packages/zangar_design/lib/src/tokens.g.dart"
FIGMA_TEMPLATE = ROOT / "design/figma/sync-tokens.js"
FIGMA_EXPORT = ROOT / "docs/design-system/registry/figma-variables.json"

MODES = ("light", "dark")
ALIAS = re.compile(r"^\{([A-Za-z0-9_.\-]+)\}$")
HEX = re.compile(r"^#[0-9A-F]{6}([0-9A-F]{2})?$")
SEMVER = re.compile(r"^(\d+)\.(\d+)\.(\d+)$")
# Themes that override a subset of the core semantic colours. Other themes (client) define their own set.
OVERLAY_THEMES = ("pro", "business")
# Design V3.1 values are read FROM its Figma `V3/*` variables (registry/figma-v31.json), never written back by this
# pipeline: they stay out of the sync script and of the drift report. `v31_theme_test.dart` checks their parity.
READ_FROM_FIGMA = ("primitive.color.v31.", "theme.v31", "component.v31-")
TYPE_PREFIX = "component.v31-type."
V31_FONT = "packages/zangar_design/Golos Text"


class TokenError(Exception):
    pass


def load(text=None):
    return json.loads(text if text is not None else TOKENS.read_text(encoding="utf-8"))


def is_leaf(node):
    return isinstance(node, dict) and ("$value" in node or any(m in node for m in MODES))


def walk(node, path=()):
    """Yields (dotted path, leaf) for every token."""
    if is_leaf(node):
        yield ".".join(path), node
        return
    for key, child in node.items():
        if key.startswith("$") or (not path and key in ("deprecated", "version")):
            continue
        if not isinstance(child, dict):
            raise TokenError(f"{'.'.join(path + (key,))}: expected a token or a group")
        yield from walk(child, path + (key,))


def flatten(doc):
    return dict(walk(doc))


def resolve(tokens, value, mode, seen=()):
    """Follows aliases down to a literal."""
    match = ALIAS.match(value) if isinstance(value, str) else None
    if not match:
        return value
    name = match.group(1)
    if name in seen:
        raise TokenError(f"alias cycle: {' -> '.join(seen + (name,))}")
    target = tokens.get(name)
    if target is None:
        raise TokenError(f"unknown token referenced: {name}")
    nxt = target.get("$value", target.get(mode))
    if nxt is None:
        raise TokenError(f"{name} has no value for mode {mode}")
    return resolve(tokens, nxt, mode, seen + (name,))


def validate(doc):
    errors = []
    if not SEMVER.match(str(doc.get("version", ""))):
        errors.append("version must be MAJOR.MINOR.PATCH")
    for section in ("primitive", "semantic", "theme", "component"):
        if not isinstance(doc.get(section), dict):
            errors.append(f"missing section: {section}")
    if errors:
        return errors
    try:
        tokens = flatten(doc)
    except TokenError as error:
        return [str(error)]
    core = set(doc["semantic"].get("color", {}))
    for name, leaf in tokens.items():
        layer = name.split(".")[0]
        if not all(re.match(r"^[A-Za-z0-9\-]+$", part) for part in name.split(".")):
            errors.append(f"{name}: invalid characters in name")
        unknown = set(leaf) - {"$value", "light", "dark", "$description"}
        if unknown:
            errors.append(f"{name}: unknown keys {sorted(unknown)}")
        if "$value" in leaf and any(m in leaf for m in MODES):
            errors.append(f"{name}: use either $value or light/dark")
        parts = name.split(".")
        is_color = "color" in parts[:3]
        if is_color and layer == "semantic" and not all(m in leaf for m in MODES):
            errors.append(f"{name}: semantic colours need both light and dark")
        for mode in MODES:
            raw = leaf.get("$value", leaf.get(mode))
            if raw is None:
                continue
            alias = ALIAS.match(raw) if isinstance(raw, str) else None
            target_layer = alias.group(1).split(".")[0] if alias else None
            if layer == "primitive" and alias:
                errors.append(f"{name}: primitives hold literals only")
            if layer in ("semantic", "theme") and target_layer != "primitive":
                errors.append(f"{name}: must reference a primitive token")
            if layer == "component" and alias and target_layer != "semantic":
                errors.append(f"{name}: components reference semantic tokens only")
            try:
                value = resolve(tokens, raw, mode)
            except TokenError as error:
                errors.append(f"{name}: {error}")
                continue
            if isinstance(value, str) and not HEX.match(value):
                errors.append(f"{name}: colour must be #RRGGBB or #RRGGBBAA, got {value}")
            elif not isinstance(value, str) and not isinstance(value, (int, float)):
                errors.append(f"{name}: unsupported value {value!r}")
    for theme in OVERLAY_THEMES:
        extra = set(doc["theme"].get(theme, {}).get("color", {})) - core
        if extra:
            errors.append(f"theme.{theme}: overrides unknown semantic colours {sorted(extra)}")
    for old, info in doc.get("deprecated", {}).items():
        replacement = info.get("replacement")
        if replacement and replacement not in tokens:
            errors.append(f"deprecated {old}: replacement {replacement} does not exist")
    return errors


def dart_color(value):
    body = value[1:]
    argb = body[6:] + body[:6] if len(body) == 8 else "FF" + body
    return f"Color(0x{argb})"


def camel(*parts):
    words = [w for part in parts for w in part.split("-") if w]
    return words[0] + "".join(w[0].upper() + w[1:] for w in words[1:])


def theme_colors(doc, tokens, theme, mode):
    """Resolved colour map of a theme: overlay themes start from the core semantic set."""
    out = {}
    if theme is None or theme in OVERLAY_THEMES:
        for key, leaf in doc["semantic"]["color"].items():
            out[key] = resolve(tokens, leaf[mode], mode)
    if theme is not None:
        for key, leaf in doc["theme"][theme]["color"].items():
            if mode in leaf:
                out[key] = resolve(tokens, leaf[mode], mode)
    return out


def render_dart(doc):
    tokens = flatten(doc)
    lines = [
        "// GENERATED by scripts/design_tokens.py from tokens/tokens.json. Do not edit by hand.",
        f"// Token snapshot version {doc['version']}.",
        "",
        "import 'package:flutter/painting.dart' show Color, FontWeight, TextStyle;",
        "",
        f"const zTokensVersion = '{doc['version']}';",
    ]
    for theme in [None, *sorted(doc["theme"])]:
        for mode in MODES:
            name = "ZToken" + (theme or "core").title().replace("-", "") + mode.title()
            lines += ["", f"abstract final class {name} {{"]
            for key, value in theme_colors(doc, tokens, theme, mode).items():
                lines.append(f"  static const {camel(key)} = {dart_color(value)};")
            lines.append("}")
    groups = (("ZTokenSpace", "spacing"), ("ZTokenRadius", "radius"), ("ZTokenSize", "size"), ("ZTokenDuration", "motion"),
              ("ZTokenBreakpoint", "breakpoint"))
    for cls, group in groups:
        lines += ["", f"abstract final class {cls} {{"]
        for key, leaf in doc["semantic"][group].items():
            value = resolve(tokens, leaf["$value"], "light")
            if group == "motion":
                lines.append(f"  static const {camel(key)} = Duration(milliseconds: {int(value)});")
            else:
                lines.append(f"  static const double {camel(key)} = {float(value)};")
        lines.append("}")
    lines += ["", "abstract final class ZTokenComponent {"]
    for name, leaf in tokens.items():
        if not name.startswith("component.") or name.startswith(TYPE_PREFIX):
            continue
        parts = name.split(".")[1:]
        value = resolve(tokens, leaf["$value"], "light")
        if not isinstance(value, str):
            lines.append(f"  static const double {camel(*parts)} = {float(value)};")
    lines.append("}")
    lines += render_type(tokens)
    return "\n".join(lines) + "\n"


def render_type(tokens):
    """The V3.1 text styles: one TextStyle per `component.v31-type.<style>-size/-line/-weight/-tracking` set.
    Tracking is in percent of the size, as Figma states it."""
    names = [n[len(TYPE_PREFIX):-len("-size")] for n in tokens if n.startswith(TYPE_PREFIX) and n.endswith("-size")]
    if not names:
        return []
    lines = ["", f"const zV31FontFamily = '{V31_FONT}';", "", "abstract final class ZV31Text {"]
    for name in names:
        size, line, weight, tracking = (tokens[f"{TYPE_PREFIX}{name}-{part}"]["$value"]
                                        for part in ("size", "line", "weight", "tracking"))
        spacing = f", letterSpacing: {round(size * tracking / 100, 3)}" if tracking else ""
        lines.append(f"  static const {camel(name)} = TextStyle(fontFamily: zV31FontFamily, fontSize: {size}, "
                     f"height: {line} / {size}, fontWeight: FontWeight.w{weight}{spacing});")
    lines.append("}")
    return lines


def render_lock(doc):
    names = sorted(flatten(doc))
    return json.dumps({"version": doc["version"], "tokens": names}, indent=2) + "\n"


def bump_level(old_doc, new_doc):
    """Minimum semver step required between two snapshots."""
    old, new = flatten(old_doc), flatten(new_doc)
    if set(old) - set(new):
        return "major"
    if set(new) - set(old):
        return "minor"
    if any(old[k] != new[k] for k in old):
        return "patch"
    return None


def diff_errors(old_doc, new_doc):
    errors = []
    removed = sorted(set(flatten(old_doc)) - set(flatten(new_doc)))
    deprecated = new_doc.get("deprecated", {})
    for name in removed:
        if name not in deprecated:
            errors.append(f"token removed or renamed without a `deprecated` entry: {name}")
    level = bump_level(old_doc, new_doc)
    if level:
        old_v = [int(x) for x in SEMVER.match(old_doc["version"]).groups()]
        new_v = [int(x) for x in SEMVER.match(new_doc["version"]).groups()]
        needed = {
            "major": [old_v[0] + 1, 0, 0],
            "minor": [old_v[0], old_v[1] + 1, 0],
            "patch": [old_v[0], old_v[1], old_v[2] + 1],
        }[level]
        if new_v < needed:
            errors.append(f"{level} change needs version >= {'.'.join(map(str, needed))}, got {new_doc['version']}")
    return errors


def figma_payload(doc):
    """Compact [name, light, dark?] rows in dependency order; aliases are "@name" ("~x" = primitive.color.x)."""
    def pack(raw):
        alias = ALIAS.match(raw) if isinstance(raw, str) else None
        if not alias:
            return raw
        name = alias.group(1)
        return "~" + name[len("primitive.color."):] if name.startswith("primitive.color.") else "@" + name

    rows = []
    for name, leaf in flatten(doc).items():
        if name.startswith(READ_FROM_FIGMA):
            continue
        light = leaf.get("$value", leaf.get("light"))
        dark = leaf.get("$value", leaf.get("dark"))
        row = [name, None if light is None else pack(light)]
        # An overlay theme that states the same dark value must keep it: absent means "inherit the core dark".
        if dark is not None and (dark != light or name.startswith("theme.")):
            row.append(pack(dark))
        rows.append(row)
    order = ("primitive", "semantic", "theme", "component")
    rows.sort(key=lambda r: order.index(r[0].split(".")[0]))
    return {"version": doc["version"], "rows": rows}


def figma_script(doc):
    template = FIGMA_TEMPLATE.read_text(encoding="utf-8")
    payload = json.dumps(figma_payload(doc), separators=(",", ":"))
    return template.replace("/*PAYLOAD*/null", payload)


def compare_export(doc, export):
    """`export` maps token name -> {mode: "#RRGGBB" | number} as returned by design/figma/export-tokens.js."""
    tokens = flatten(doc)
    report = []
    for name, leaf in tokens.items():
        if name.startswith(READ_FROM_FIGMA):
            continue
        if name not in export:
            report.append(f"missing in Figma: {name}")
            continue
        for mode in MODES:
            raw = leaf.get("$value", leaf.get(mode))
            if raw is None or mode not in export[name]:
                continue
            ours, theirs = resolve(tokens, raw, mode), export[name][mode]
            same = ours.upper() == str(theirs).upper() if isinstance(ours, str) else float(ours) == float(theirs)
            if not same:
                report.append(f"changed: {name} [{mode}] snapshot={ours} figma={theirs}")
    report += [f"only in Figma: {name}" for name in sorted(set(export) - set(tokens))]
    return report


def snapshot_warnings(doc, path=None):
    """Drift from the committed Figma export. A warning: only someone with Figma access can refresh either side."""
    path = path or FIGMA_EXPORT
    if not path.is_file():
        return []
    return [f"::warning::Figma variables: {line}" for line in compare_export(doc, json.loads(path.read_text(encoding="utf-8")))]


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("validate")
    sub.add_parser("generate").add_argument("--check", action="store_true")
    sub.add_parser("diff").add_argument("--base", required=True)
    sub.add_parser("figma-script")
    sub.add_parser("compare").add_argument("export", type=pathlib.Path)
    args = parser.parse_args(argv)
    doc = load()
    errors = validate(doc)
    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    if args.command == "validate":
        for line in snapshot_warnings(doc):
            print(line)
        print(f"ok: {len(flatten(doc))} tokens, version {doc['version']}")
    elif args.command == "generate":
        outputs = {DART: render_dart(doc), LOCK: render_lock(doc)}
        stale = [p for p, text in outputs.items() if not p.exists() or p.read_text(encoding="utf-8") != text]
        if args.check:
            for path in stale:
                print(f"stale generated file: {path.relative_to(ROOT)} (run: python3 scripts/design_tokens.py generate)", file=sys.stderr)
            return 1 if stale else 0
        for path, text in outputs.items():
            path.write_text(text, encoding="utf-8")
        print(f"generated {len(outputs)} files")
    elif args.command == "diff":
        relative = TOKENS.relative_to(ROOT).as_posix()
        if subprocess.run(["git", "rev-parse", "--verify", "--quiet", f"{args.base}^{{commit}}"], cwd=ROOT, capture_output=True).returncode:
            print(f"unknown git ref: {args.base}", file=sys.stderr)
            return 1
        shown = subprocess.run(["git", "show", f"{args.base}:{relative}"], cwd=ROOT, capture_output=True, text=True)
        if shown.returncode:
            print(f"no token snapshot at {args.base}: nothing to compare")
            return 0
        errors = diff_errors(load(shown.stdout), doc)
        print("\n".join(errors) if errors else "ok: compatible with " + args.base)
        return 1 if errors else 0
    elif args.command == "figma-script":
        print(figma_script(doc))
    elif args.command == "compare":
        report = compare_export(doc, json.loads(args.export.read_text(encoding="utf-8")))
        print("\n".join(report) if report else "ok: Figma matches the snapshot")
        return 1 if report else 0
    return 0


if __name__ == "__main__":
    sys.exit(main())
