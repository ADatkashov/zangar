"""Screen -> backend API mapping (stdlib only; used by design_registry.py).

Endpoints come from the OpenAPI specs. A screen's calls are derived from Dart source without a Dart parser:

  * a transport call with a path literal is matched against the spec operations (a pair that no spec has is dropped);
  * `receiver.method(...)` is followed when the receiver's declared type is a class in the same app or in packages,
    including its implementations, until nothing new is found.

It under-reports on purpose: callbacks, tear-offs, untyped receivers and calls made by child widgets in other files are
not followed. The result is per file, so records that share a file share its calls.
"""
import collections
import functools
import re

SPECS = {"home-services": "services/home-services/api/openapi.yaml", "beauty": "services/beauty/api/openapi.yaml",
         "feature-flags": "services/feature-flags/api/openapi.yaml"}
VERBS = ("GET", "POST", "PUT", "PATCH", "DELETE")
CALLEE_VERB = {"_get": "GET", "get": "GET", "_getList": "GET", "list": "GET", "page": "GET", "_post": "POST",
               "post": "POST", "_put": "PUT", "put": "PUT", "_patch": "PATCH", "patch": "PATCH",
               "_delete": "DELETE", "delete": "DELETE", "_read": "GET", "_list": "GET", "_payouts": "GET"}
# Classes that only transport data: their methods count when a screen calls them, not because they share its file.
TRANSPORT = re.compile(r"(Api|Backend|Transport|Repository|Delegate)$|^_?Http|Calls$")
TOKEN = re.compile(r"//[^\n]*|/\*.*?\*/|'''.*?'''|\"\"\".*?\"\"\"|'(?:\\.|\$\{(?:[^{}]|\{[^{}]*\})*\}|[^'\\\n])*'"
                   r"|\"(?:\\.|\$\{(?:[^{}]|\{[^{}]*\})*\}|[^\"\\\n])*\"", re.S)
CLASS = re.compile(r"^(?:(?:abstract|final|sealed|base|interface)\s+)*(?:mixin\s+class|class|mixin|extension)\s+"
                   r"(\w+)([^{;]*)\{", re.M)
TYPED = re.compile(r"\b(_?[A-Z]\w*)(?:<[^;(){}=]*>)?\??\s+(_?[a-z]\w*)\b")
# A literal that is a call argument: after a verb literal, or right inside a call (possibly `Uri(path:`).
ARGUMENT = re.compile(r"(?:'(?:%s)'[^;]*?,\s*|[\w.]+(?:<[\w<>, ?]*>)?\(\s*(?:path:\s*)?)(?:[\w.]+\(\s*(?:path:\s*)?)*$"
                      % "|".join(VERBS))
TERNARY = re.compile(r"\$\{[^{}?]*\?\s*'([\w-]*)'\s*:\s*'([\w-]*)'\s*\}")
CONSTANT = re.compile(r"static\s+const\s+(\w+)\s*=\s*'(/api/v1/[\w/-]+)';")
GETTER = re.compile(r"\b(_?[A-Z]\w*)(?:<[^;(){}=]*>)?\??\s+get\s+(_?[a-z]\w*)\b")
BUILT = re.compile(r"\b(?:final|var)\s+(_?[a-z]\w*)\s*=\s*(?:const\s+)?(_?[A-Z]\w*)(?:<[\w<>, ?]*>)?\(")
THIS_PARAM = re.compile(r"\b(?:final|var)\s+(_?[a-z]\w*)\s*=\s*(?:widget\.)?(_?[a-z]\w*)\s*(?:;|!;|\?\?)")
CASCADE = re.compile(r"\b(_?[A-Z]\w*)\([^;{}]*?\)\s*\.\.(_?[a-z]\w*)\(")
TEAR_OFF = re.compile(r"(?<![\w.])((?:_?[a-z]\w*[!?]?\.)+)(_?[a-z]\w*)(?=\s*[,)])")
CHAIN = re.compile(r"(?<![\w.])((?:_?[a-z]\w*[!?]?\.)*)(_?[a-zA-Z]\w*)\s*(?:<[\w<>, ?]*>)?\(")


def spec_operations(root):
    """{(VERB, path)} per service, read from the block-style YAML of the specs."""
    found = {}
    for service, relative in SPECS.items():
        path = root / relative
        operations, current, inside = set(), None, False
        for line in path.read_text(encoding="utf-8").splitlines() if path.is_file() else []:
            if line and not line.startswith((" ", "#")):
                inside = line.startswith("paths:")
            elif inside and (match := re.match(r"  ['\"]?(/[^'\":]*)['\"]?:\s*$", line)):
                current = match.group(1)
            elif inside and current and (match := re.match(r"    (get|post|put|patch|delete):", line)):
                operations.add((match.group(1).upper(), current))
        found[service] = operations
    return found


def _segments_match(template, actual):
    """`actual` comes from code or the registry; `{}`-style parts match a spec parameter, `{action}` also a literal."""
    wanted, given = template.strip("/").split("/"), actual.strip("/").split("/")
    if len(wanted) != len(given):
        return False
    for spec, code in zip(wanted, given):
        if code.startswith("{"):
            if not (spec.startswith("{") or code == "{action}"):
                return False
        elif spec != code:
            return False
    return True


def known(entry, operations):
    """Is a registry entry such as 'GET /api/v1/x/{id}' in any spec?"""
    verb, _, path = entry.partition(" ")
    return any(verb == v and _segments_match(p, path) for ops in operations.values() for v, p in ops)


def _resolve(verb, path, operations):
    """Spec entries for a call. A literal match wins over `{}` swallowing a literal segment."""
    exact = [p for v, p in operations if v == verb and p == path]
    if exact:
        return {f"{verb} {path}"}
    matches = [p for v, p in operations if v == verb and _segments_match(p, path)]
    if "{action}" in path and len(matches) > 1:
        return {f"{verb} {path}"}
    shape = re.sub(r"\{[^}]*\}", "{}", path)
    matches = [p for p in matches if re.sub(r"\{[^}]*\}", "{}", p) == shape]
    return {f"{verb} {matches[0]}"} if matches else set()


def _blank(source):
    """(code without comments, same code with string contents blanked) - equal lengths."""
    def comment(match):
        text = match.group(0)
        return re.sub(r"[^\n]", " ", text) if text.startswith("/") else text

    code = TOKEN.sub(comment, source)
    mask = TOKEN.sub(lambda m: m.group(0)[0] + re.sub(r"[^\n]", "_", m.group(0)[1:-1]) + m.group(0)[-1], code)
    return code, mask


def _block_end(mask, start):
    depth = 0
    for index in range(start, len(mask)):
        depth += {"{": 1, "}": -1}.get(mask[index], 0)
        if depth == 0:
            return index
    return len(mask)


def _members(code, mask, start, end):
    """Top-level members of a class body as source chunks."""
    depth, begin = 0, start
    for index in range(start, end):
        char = mask[index]
        if char in "([{":
            depth += 1
        elif char in ")]}":
            depth -= 1
        if depth == 0 and (char == ";" or (char == "}" and not mask[index + 1:end].lstrip().startswith((";", ")")))):
            yield code[begin:index + 1], mask[begin:index + 1]
            begin = index + 1


def _name_of(mask):
    head = re.sub(r"@\w+(\([^)]*\))?", "", mask)
    match = re.search(r"\b(?!(?:Function|if|for|switch)\b)(_?\w+)\s*(?:<[\w<>, ?]*>)?\(|\bget\s+(\w+)", head)
    return (match.group(1) or match.group(2)) if match else ""


def typed_names(mask):
    """{name: type} from declarations (`Type name`) and constructor calls (`final name = Type(`)."""
    built = {name: kind for name, kind in BUILT.findall(mask)}
    built.update({name: kind for kind, name in GETTER.findall(mask)})
    return {**built, **{name: kind for kind, name in TYPED.findall(mask)}}


class Unit:
    """One class (or the top level of a file)."""

    def __init__(self, name, supers):
        self.name, self.supers, self.types, self.members = name, supers, {}, []


def parse(source):
    """Classes of a Dart file as Units, plus one unnamed Unit for top-level code."""
    code, mask = _blank(source)
    units, rest, taken = [], [], 0
    for match in CLASS.finditer(mask):
        if match.start() < taken:
            continue
        end = _block_end(mask, match.end() - 1)
        header = match.group(2)
        unit = Unit(match.group(1), re.findall(r"\b_?[A-Z]\w*", header))
        state = re.search(r"\bState<(\w+)>", header)
        unit.widget = state.group(1) if state else None
        unit.types = typed_names(mask[match.end():end])
        unit.members = list(_members(code, mask, match.end(), end))
        units.append(unit)
        rest.append((taken, match.start()))
        taken = end + 1
    rest.append((taken, len(code)))
    top = Unit("", [])
    top.widget = None
    for begin, end in rest:
        top.types.update(typed_names(mask[begin:end]))
        top.members += list(_members(code, mask, begin, end))
    return [*units, top]


def _literal_paths(chunk, prefixes):
    """(match, path, callee-context) for every string literal that can be an API path."""
    for match in re.finditer(r"'((?:\$\{(?:[^{}]|\{[^{}]*\})*\}|[^'\n\\])*)'", chunk):
        text = match.group(1)
        before = chunk[max(0, match.start() - 90):match.start()]
        if not ARGUMENT.search(before):
            continue
        text = re.sub(r"^\$\{?\w*[uU]rl\}?", "", text).split("?")[0]
        text = re.sub(r"(?<=[^/])\$\{?(query|qs|suffix|q)\}?$", "", text)
        choice = TERNARY.search(text)
        texts = [text[:choice.start()] + part + text[choice.end():] for part in choice.groups()] if choice else [text]
        for one in texts:
            one = re.sub(r"\$\{(?:[^{}]|\{[^{}]*\})*\}|\$\w+",
                         lambda m: "{action}" if "action" in m.group(0).lower() else "{id}", one)
            if not one or " " in one:
                continue
            relative = [p.rstrip("/") + "/" + one.lstrip("/") for p in prefixes]
            yield match.start(), before, [one] if one.startswith("/api/") else relative


def _verbs(before):
    """Verbs of the call that the literal is an argument of."""
    tail = before[max(before.rfind(";"), before.rfind("{ ")) + 1:]
    named = re.findall(r"'(%s)'" % "|".join(VERBS), tail)
    if named:
        return named
    for callee in reversed(re.findall(r"(\w+)(?:<[\w<>, ?]*>)?\(", tail)):
        if callee in CALLEE_VERB:
            return [CALLEE_VERB[callee]]
    return []


def _later_verbs(chunk, position):
    """`final uri = _u('...'); ... _get(uri)`: the verb is where the variable is used."""
    head = chunk[:position]
    assigned = re.search(r"\b(?:final|var)\s+(\w+)\s*=[^;]*$", head)
    if not assigned:
        return []
    name, rest = assigned.group(1), chunk[position:]
    named = re.findall(r"'(%s)',\s*%s\b" % ("|".join(VERBS), name), rest)
    used = [CALLEE_VERB[c] for c in re.findall(r"(\w+)\(\s*%s\b" % name, rest) if c in CALLEE_VERB]
    return named + used


def direct_calls(chunk, prefixes, operations):
    found = set()
    for position, before, options in _literal_paths(chunk, prefixes):
        for verb in _verbs(before) or _later_verbs(chunk, position):
            for path in options:
                hit = _resolve(verb, path, operations)
                if hit:
                    found |= hit
                    break
    return found


def _inline(chunk, name, value):
    """Puts a path constant where it is used, so that the literal rules see the whole path."""
    if re.match(r"\s*static\s+const\s+%s\b" % name, chunk):
        return ""
    chunk = re.sub(r"\$\{?%s\b\}?" % name, value, chunk)
    return re.sub(r"(?<=[(\s])%s(?=\s*[,)])" % name, f"'{value}'", chunk)


def prefixes_of(source):
    """Base paths that a file's transport puts in front of relative literals."""
    found = re.findall(r"'\$\{?\w*[uU]rl\}?(/api/v1[\w/-]*?)/?\$\{?(?:path|suffix)\}?'", source)
    found += re.findall(r"'(/api/v1/[\w/-]+?)/?\$\{?(?:path|suffix)\}?'", source)
    return found


class Index:
    """Call graph of one app: its own lib plus every package."""

    def __init__(self, root, app, operations):
        self.root, self.operations = root, operations
        self.files, self.classes, self.children = {}, collections.defaultdict(list), collections.defaultdict(set)
        sources = [*root.glob(f"apps/zangar_{app}/lib/**/*.dart"), *root.glob("packages/*/lib/**/*.dart")]
        for path in sources:
            self._add(path)
        self.calls = self._solve()

    def _add(self, path):
        relative = path.relative_to(self.root).as_posix()
        source = path.read_text(encoding="utf-8")
        service = "beauty" if "beauty" in relative.lower() else "home-services"
        prefixes = prefixes_of(source) or self._imported_prefixes(path, source)
        if relative.startswith("packages/zangar_beauty_api/"):
            prefixes.append("/api/v1")
        units = parse(source)
        for name, value in CONSTANT.findall(source):
            for unit in units:
                unit.members = [(_inline(chunk, name, value), mask) for chunk, mask in unit.members]
        self.files[relative] = units
        for unit in units:
            unit.prefixes, unit.operations = prefixes, self.operations.get(service, set())
            if unit.name:
                self.classes[unit.name].append(unit)
                for parent in unit.supers:
                    self.children[parent].add(unit.name)

    def _imported_prefixes(self, path, source):
        """A client whose transport lives in an imported file of the same directory tree shares its base path."""
        found = []
        for target in re.findall(r"^import '(?!package:|dart:)([^']+\.dart)'", source, re.M):
            imported = path.parent / target
            if imported.is_file():
                found += prefixes_of(imported.read_text(encoding="utf-8"))
        return found

    def _family(self, name, implementations=True):
        """A type with what it inherits (up) and, for a call on a typed receiver, its implementations (down)."""
        def walk(start, step, seen):
            if start in self.classes and start not in seen:
                seen.add(start)
                for other in step(start):
                    walk(other, step, seen)
            return seen

        down = walk(name, lambda n: self.children.get(n, ()), set()) if implementations else set()
        up = walk(name, lambda n: [p for u in self.classes[n] for p in u.supers], set())
        return down | up

    def _type_of(self, unit, chain):
        kind, scope = None, [unit, *self.classes.get(unit.widget or "", [])]
        for part in [p.rstrip("!?") for p in chain if p.rstrip("!?") not in ("widget", "this")]:
            kind = next((u.types[part] for u in scope if part in u.types), None)
            if kind is None:
                return None
            scope = self.classes.get(kind, [])
        return kind

    def _targets(self, unit, chunk):
        """(class, method) pairs a member calls."""
        aliases = {name: source for name, source in THIS_PARAM.findall(chunk)}
        local = typed_names(chunk)
        for kind, method in CASCADE.findall(chunk):
            for name in self._family(kind):
                yield name, method
        for chain, method in CHAIN.findall(chunk) + TEAR_OFF.findall(chunk):
            parts = [p for p in chain.split(".") if p]
            if parts and parts[0] in aliases:
                parts[0] = aliases[parts[0]]
            receivers = [p for p in parts if p.rstrip("!?") not in ("widget", "this")]
            if not receivers:
                kind = unit.name or None
            elif len(receivers) == 1 and receivers[0].rstrip("!?") in local:
                kind = local[receivers[0].rstrip("!?")]
            else:
                kind = self._type_of(unit, parts)
            for name in self._family(kind, bool(receivers)) if kind else ():
                yield name, method

    def _solve(self):
        calls, edges = collections.defaultdict(set), collections.defaultdict(set)
        for units in self.files.values():
            for unit in units:
                for chunk, mask in unit.members:
                    key = (unit.name, _name_of(mask))
                    calls[key] |= direct_calls(chunk, unit.prefixes, unit.operations)
                    edges[key] |= set(self._targets(unit, chunk))
        changed = True
        while changed:
            changed = False
            for key, targets in edges.items():
                new = set().union(*(calls.get(t, set()) for t in targets)) - calls[key]
                if new:
                    calls[key] |= new
                    changed = True
        return calls

    def screen_calls(self, paths):
        found = set()
        for relative in paths:
            for unit in self.files.get(relative, []):
                for chunk, mask in unit.members:
                    if not (unit.name and TRANSPORT.search(unit.name)):
                        found |= direct_calls(chunk, unit.prefixes, unit.operations)
                        for target in self._targets(unit, chunk):
                            found |= self.calls.get(target, set())
        return found


def derive(screens, root):
    """{screen id: sorted 'VERB /path'} for every record with Flutter files; [] when nothing could be followed."""
    operations = spec_operations(root)
    index = functools.lru_cache(maxsize=None)(lambda app: Index(root, app, operations))
    return {r["id"]: sorted(index(r["app"]).screen_calls(r["flutter"]), key=lambda e: e.split(" ")[::-1])
            for r in screens if r["flutter"]}
