"""API breaking-change gate: released mobile apps must keep working against the new OpenAPI specs.

Compares every spec at a base ref with the same spec at head (both read with `git show`), checks the head
spec structurally, and fails on a breaking change unless quality/api-breaking-allowlist.yaml (read from
head, so it is reviewed with the change) accepts it:

    entries:
      - spec: services/home-services/api/openapi.yaml
        rule: response-enum-value-added
        location: "GET /api/v1/booking-requests* *.status"   # exact, or with * wildcards
        reason: why released apps survive this
        expires: 2027-01-31                                   # inclusive; an expired entry allows nothing

Severity of a new response enum value (or new oneOf variant) follows how the Dart clients parse it:
- Home Services: BREAKING. Order statuses are parsed by exhaustive switches that throw
  (zangar_client booking/http_backend.dart `_status` and orders/orders_models.dart `orderStatus`,
  zangar_business orders/orders_api.dart `_status`, zangar_pro jobs/jobs_api.dart `_status`), and
  zangar_chat ChatAuthor uses `values.byName`, which throws too. Some other enums have a fallback, but
  the gate cannot tell from the spec which parser reads a field, so tolerance needs an allowlist entry.
- Home Services /api/v1/control/*: WARNING. Only zangar_control calls these and it has no throwing enum
  parser (roles and permissions are plain strings, the status enums have `orElse`/`_` fallbacks).
- Beauty: WARNING. packages/zangar_beauty_api keeps statuses as raw String and the apps map unknown
  values to a neutral label. Revisit TOLERANT_SPECS if a throwing Beauty parser appears.
Enum values on error responses are warnings everywhere: apps show a generic message for unknown codes.

Limits: the base is the merge base / previous push, not the last store release, so a removal split
across "make optional, then delete" releases is still reported only step by step. Constraint tightening
(maxLength, pattern, ...) and request fields that disappear are warnings.
"""

import argparse
import datetime
import json
import re
import subprocess
import sys

import yaml

SPECS = (
    "services/home-services/api/openapi.yaml",
    "services/beauty/api/openapi.yaml",
    "services/feature-flags/api/openapi.yaml",
)
ALLOWLIST = "quality/api-breaking-allowlist.yaml"
# (spec, path prefix) whose clients survive an unknown enum value; see the module docstring.
TOLERANT = (("services/beauty/api/openapi.yaml", "/"),
            ("services/home-services/api/openapi.yaml", "/api/v1/control/"))
METHODS = ("get", "put", "post", "delete", "options", "head", "patch", "trace")
BREAKING, WARNING = "breaking", "warning"
TIGHTER = {"maxLength": -1, "maximum": -1, "maxItems": -1, "minLength": 1, "minimum": 1, "minItems": 1}


class GateError(Exception):
    """The gate cannot decide; it fails closed."""


class Merged(list):
    """Schemas that all apply to the same value (a property declared by several allOf members)."""


class _Loader(yaml.SafeLoader):
    pass


def _mapping(loader, node):
    seen = set()
    for key_node, _ in node.value:
        if key_node.tag != "tag:yaml.org,2002:merge":
            key = loader.construct_object(key_node, deep=True)
            if str(key) in seen:
                loader.duplicates.append(f"duplicate key {str(key)!r} at line {key_node.start_mark.line + 1} "
                                         "(the earlier definition is silently lost)")
            seen.add(str(key))
    loader.flatten_mapping(node)
    return {str(loader.construct_object(k, deep=True)): loader.construct_object(v, deep=True)
            for k, v in node.value}


_Loader.add_constructor(yaml.resolver.BaseResolver.DEFAULT_MAPPING_TAG, _mapping)


def load(text):
    """Returns (document, duplicate key messages). The last duplicate wins, as in YAML consumers."""
    loader = _Loader(text)
    loader.duplicates = []
    try:
        return loader.get_single_data(), loader.duplicates
    except yaml.YAMLError as error:
        raise GateError(f"invalid YAML: {error}") from error
    finally:
        loader.dispose()


def parse(text):
    doc, duplicates = load(text)
    if not isinstance(doc, dict) or not isinstance(doc.get("paths"), dict):
        raise GateError("not an OpenAPI document: no paths")
    return doc, duplicates


def lookup(doc, ref):
    if not isinstance(ref, str) or not ref.startswith("#/"):
        raise GateError(f"unsupported $ref {ref!r} (only local references)")
    node = doc
    for part in ref[2:].split("/"):
        part = part.replace("~1", "/").replace("~0", "~")
        if not isinstance(node, dict) or part not in node:
            raise GateError(f"unresolved $ref {ref}")
        node = node[part]
    return node


def deref(doc, node):
    seen = set()
    while isinstance(node, dict) and "$ref" in node:
        if node["$ref"] in seen:
            raise GateError(f"circular $ref {node['$ref']}")
        seen.add(node["$ref"])
        node = lookup(doc, node["$ref"])
    return node


# ---- structural validation ------------------------------------------------------------------------

def _refs(node):
    if isinstance(node, dict):
        if isinstance(node.get("$ref"), str):
            yield node["$ref"]
        for value in node.values():
            yield from _refs(value)
    elif isinstance(node, list):
        for value in node:
            yield from _refs(value)


def operations(doc):
    """{(normalised path, method): (path, operation, {(in, name): parameter})}."""
    result = {}
    for path, item in doc["paths"].items():
        item = deref(doc, item)
        template = re.findall(r"\{([^}]*)\}", path)
        for method in METHODS:
            if method not in item:
                continue
            params = {}
            for raw in list(item.get("parameters", [])) + list(item[method].get("parameters", [])):
                param = deref(doc, raw)
                where, name = param.get("in"), param.get("name")
                if where == "header":
                    name = str(name).lower()
                elif where == "path" and name in template:
                    name = template.index(name)  # renaming {id} does not change the wire
                params[(where, name)] = param
            key = (re.sub(r"\{[^}]*\}", "{}", path), method)
            result[key] = (path, item[method], params)
    return result


def validate(doc):
    errors = []
    for ref in sorted(set(_refs(doc))):
        try:
            deref(doc, {"$ref": ref})
        except GateError as error:
            errors.append(str(error))
    if errors:
        return errors
    ids, shapes = {}, {}
    for path in doc["paths"]:
        shape = re.sub(r"\{[^}]*\}", "{}", path)
        if shape in shapes:
            errors.append(f"paths {shapes[shape]} and {path} are the same route")
        shapes[shape] = path
    for (_, method), (path, operation, params) in operations(doc).items():
        label = f"{method.upper()} {path}"
        template = set(re.findall(r"\{([^}]*)\}", path))
        declared = {p["name"] for (where, _), p in params.items() if where == "path"}
        for name in sorted(template - declared):
            errors.append(f"{label}: path parameter {{{name}}} is not declared")
        for name in sorted(declared - template):
            errors.append(f"{label}: declared path parameter {name} is not in the path")
        errors += [f"{label}: path parameter {p['name']} must be required"
                   for (where, _), p in params.items() if where == "path" and p.get("required") is not True]
        if not operation.get("responses"):
            errors.append(f"{label}: no responses")
        if "operationId" in operation:
            ids.setdefault(operation["operationId"], []).append(label)
    errors += [f"duplicate operationId {name}: {', '.join(where)}"
               for name, where in ids.items() if len(where) > 1]
    return errors


# ---- schema shapes --------------------------------------------------------------------------------

def _identity(node):
    if isinstance(node, Merged):
        return tuple(_identity(item) for item in node)
    if isinstance(node, dict) and "$ref" in node and len(node) == 1:
        return node["$ref"]
    return id(node)


def _ref_name(node):
    if isinstance(node, Merged):
        return next((name for name in map(_ref_name, node) if name), None)
    if isinstance(node, dict):
        if "$ref" in node:
            return node["$ref"].rsplit("/", 1)[-1]
        for item in node.get("allOf", []):
            if _ref_name(item):
                return _ref_name(item)
    return None


def _empty():
    return {"types": None, "enum": None, "required": set(), "props": {}, "items": [], "extra": [],
            "closed": False, "variants": None, "limits": {}, "format": None, "nullable": False}


def _narrow(a, b):
    if a is None or b is None:
        return b if a is None else a
    return a & b


def _merge(into, other):
    """Conjunction (allOf)."""
    into["types"] = _narrow(into["types"], other["types"])
    into["enum"] = _narrow(into["enum"], other["enum"])
    into["required"] |= other["required"]
    for name, schemas in other["props"].items():
        into["props"].setdefault(name, []).extend(schemas)
    into["items"] += other["items"]
    into["extra"] += other["extra"]
    into["closed"] |= other["closed"]
    into["nullable"] |= other["nullable"]
    into["limits"].update(other["limits"])
    into["format"] = into["format"] or other["format"]
    if other["variants"]:
        into["variants"] = {**(into["variants"] or {}), **other["variants"]}


def shape(doc, node, stack=()):
    """Normalises $ref, allOf, oneOf/anyOf, nullable and const into one comparable description."""
    result = _empty()
    if isinstance(node, Merged):
        for item in node:
            _merge(result, shape(doc, item, stack))
        return result
    if not isinstance(node, dict):
        return result
    if "$ref" in node:
        if node["$ref"] not in stack:
            _merge(result, shape(doc, lookup(doc, node["$ref"]), stack + (node["$ref"],)))
        if len(node) == 1:
            return result
    own = _empty()
    declared = node.get("type")
    if declared is not None:
        own["types"] = set(declared if isinstance(declared, list) else [declared])
    values = [node["const"]] if "const" in node else node.get("enum")
    if values is not None:
        own["enum"] = {json.dumps(v, sort_keys=True, default=str) for v in values}
    own["required"] = set(node.get("required") or [])
    own["props"] = {name: [sub] for name, sub in (node.get("properties") or {}).items()}
    if isinstance(node.get("items"), dict):
        own["items"] = [node["items"]]
    extra = node.get("additionalProperties")
    if isinstance(extra, dict):
        own["extra"] = [extra]
    own["closed"] = extra is False
    own["limits"] = {k: node[k] for k in (*TIGHTER, "pattern") if k in node}
    own["format"] = node.get("format")
    _merge(result, own)
    for item in node.get("allOf", []):
        _merge(result, shape(doc, item, stack))
    nullable = bool(node.get("nullable"))
    alternatives = node.get("oneOf") or node.get("anyOf")
    if alternatives:
        real = [a for a in alternatives if deref(doc, a).get("type") != "null"]
        nullable = nullable or len(real) < len(alternatives)
        if len(real) == 1:
            _merge(result, shape(doc, real[0], stack))
        else:
            result["variants"] = {_ref_name(a) or f"#{i}": a for i, a in enumerate(real)}
    result["nullable"] |= nullable
    if nullable and result["types"] is not None:
        result["types"] = result["types"] | {"null"}
    return result


def union(doc, described):
    """Flattens oneOf/anyOf when only one side has it: a field is guaranteed only if every variant has it."""
    if not described["variants"]:
        return described
    parts = [union(doc, shape(doc, v)) for v in described["variants"].values()]
    result = _empty()
    for key in ("types", "enum"):
        sets = [p[key] for p in parts]
        result[key] = None if any(s is None for s in sets) else set().union(*sets)
    result["required"] = set.intersection(*(p["required"] for p in parts))
    for part in parts:
        for name, schemas in part["props"].items():
            result["props"].setdefault(name, []).extend(schemas)
        result["items"] += part["items"]
    result["nullable"] = described["nullable"] or any(p["nullable"] or "null" in (p["types"] or ()) for p in parts)
    if result["nullable"] and result["types"] is not None:
        result["types"].add("null")
    result["required"] |= described["required"]
    result["props"].update(described["props"])
    return result


def _child(schemas):
    return schemas[0] if len(schemas) == 1 else Merged(schemas)


ANY = {}  # an unconstrained schema


def _takes_null(described):
    if described["nullable"] or "null" in (described["types"] or ()):
        return True
    # a schema that names no type, values or variants is unconstrained
    return (described["types"] is None and not described["variants"]
            and (described["enum"] is None or "null" in described["enum"]))


def _accepts(accepting, produced):
    """Every JSON type in `produced` is covered by `accepting` (None = anything)."""
    if accepting is None:
        return True
    if produced is None:
        return False
    return all(t in accepting or (t == "integer" and "number" in accepting) for t in produced)


def _names(types):
    return "any" if types is None else "|".join(sorted(map(str, types)))


DOCUMENTATION = ("description", "title", "example", "examples")


def _facts(node, path=(), named=False):
    """What a schema says, as a set of (path, value), without its documentation. `named`: the keys are names."""
    if isinstance(node, dict):
        return set().union(*(_facts(v, path + (str(k),), not named and k in ("properties", "patternProperties"))
                             for k, v in node.items() if named or k not in DOCUMENTATION), set())
    if isinstance(node, list):
        return set().union(*(_facts(v, path) for v in node), set())
    return {(path, str(node))}


def _aligned(old, new):
    """Renames the new unnamed variants to the old ones they are most alike, so that their order does not matter."""
    def likeness(a, b):
        first, second = _facts(a), _facts(b)
        return len(first & second) / len(first | second) if first | second else 1

    candidates = sorted(((likeness(old[o], new[n]), o, n) for o in old for n in new
                         if o.startswith("#") and n.startswith("#") and old[o].get("type") == new[n].get("type")),
                        key=lambda c: -c[0])
    pairs = {}
    for _, o, n in candidates:
        if n not in pairs and o not in pairs.values():
            pairs[n] = o
    return {pairs.get(n, f"#new{n[1:]}" if n.startswith("#") else n): schema for n, schema in new.items()}


def _transport(doc, name):
    """How a credential of this scheme is sent; documentation may change freely."""
    declared = ((doc.get("components") or {}).get("securitySchemes") or {}).get(name)
    scheme = deref(doc, declared) or {}
    sent = {k: str(scheme.get(k, "")) for k in ("type", "scheme", "in", "name", "openIdConnectUrl")}
    sent["scheme"] = sent["scheme"].lower()  # HTTP auth schemes and header names ignore case; nothing else does
    if sent["in"] == "header":
        sent["name"] = sent["name"].lower()
    return sent


class Comparison:
    def __init__(self, spec, old, new):
        self.spec, self.old, self.new = spec, old, new
        self.findings, self._seen = [], set()

    def add(self, rule, location, detail, severity=BREAKING):
        key = (rule, location, detail)
        if key not in self._seen:
            self._seen.add(key)
            self.findings.append({"spec": self.spec, "rule": rule, "severity": severity,
                                  "location": location, "detail": detail})

    # ---- operations ------------------------------------------------------------------------------

    def run(self):
        old_ops, new_ops = operations(self.old), operations(self.new)
        new_paths = {path for path, _ in new_ops}
        for key, (path, operation, params) in old_ops.items():
            label = f"{key[1].upper()} {path}"
            if key not in new_ops:
                rule = "operation-removed" if key[0] in new_paths else "path-removed"
                self.add(rule, label, "removed")
                continue
            _, current, current_params = new_ops[key]
            self.auth(label, operation, current)
            self.parameters(label, params, current_params)
            self.request_body(label, operation, current)
            self.responses(label, operation, current)
        return self.findings

    def auth(self, label, old, new):
        before = old.get("security", self.old.get("security", [])) or [{}]
        after = new.get("security", self.new.get("security", [])) or [{}]
        if {} in after:
            return
        if {} in before:
            self.add("authentication-now-required", label, "anonymous access removed")

        def satisfies(held, wanted):
            return all(name in held and set(scopes or []) <= set(held[name] or [])
                       and _transport(self.old, name) == _transport(self.new, name)
                       for name, scopes in wanted.items())
        # Alternatives: every way a caller could authenticate before must still be accepted.
        for held in before:
            if held and not any(satisfies(held, wanted) for wanted in after):
                detail = " + ".join(f"{name}[{','.join(sorted(scopes or []))}]" for name, scopes in sorted(held.items()))
                self.add("authentication-requirement-tightened", label, f"{detail} is no longer enough")

    def parameters(self, label, old, new):
        for key, param in new.items():
            where = f"{label} {param.get('in')} parameter {param.get('name')}"
            previous = old.get(key)
            # a path parameter is always sent, so declaring it cannot break a caller
            if key[0] != "path" and param.get("required") and not (previous and previous.get("required")):
                self.add("request-required-parameter-added", where, "is now required")
            if previous:
                self.schema(previous.get("schema"), param.get("schema"), where, "request")

    def request_body(self, label, old, new):
        before = deref(self.old, old.get("requestBody")) or {}
        after = deref(self.new, new.get("requestBody")) or {}
        if after.get("required") and not before.get("required"):
            self.add("request-body-required", f"{label} request body", "is now required")
        self.content(f"{label} request body", before, after, "request")

    def responses(self, label, old, new):
        current = new.get("responses", {})
        for status, response in old.get("responses", {}).items():
            success = status.startswith("2")
            where = f"{label} response {status}"
            if status not in current:
                if success:
                    self.add("response-status-removed", where, "success status removed")
                continue
            self.content(where, deref(self.old, response), deref(self.new, current[status]),
                         "response" if success else "error")

    def content(self, where, old, new, direction):
        before, after = old.get("content") or {}, new.get("content") or {}
        for media, body in before.items():
            if media not in after:
                if direction != "error":
                    side = "request" if direction == "request" else "response"
                    self.add(f"{side}-content-type-removed", where, media)
                continue
            self.schema(body.get("schema"), after[media].get("schema"), f"{where} body"
                        if direction != "request" else where, direction)

    # ---- schemas ---------------------------------------------------------------------------------

    def schema(self, old, new, where, direction, stack=()):
        if old is None:
            if new is not None and direction == "request":
                old = {}
            else:
                return
        if new is None:
            if direction != "request":
                self.add("response-type-changed", where, "schema removed")
            return
        key = (_identity(old), _identity(new))
        if key in stack:
            return
        stack += (key,)
        name = _ref_name(new)
        if name and "." not in where:
            where = f"{where} <{name}>"
        before, after = shape(self.old, old), shape(self.new, new)
        if before["variants"] and after["variants"]:
            self.variants(before, after, where, direction, stack)
        elif after["variants"] and direction != "request":
            if after["nullable"] and not _takes_null(before):
                self.add("response-type-changed", where, "may now be null")
            for variant in after["variants"].values():
                self.schema(old, variant, where, direction, stack)
            return
        elif before["variants"] and direction == "request":
            if before["nullable"] and after["types"] is not None and not _takes_null(after):
                self.add("request-type-changed", where, "null is no longer accepted")
            for variant in before["variants"].values():
                self.schema(variant, new, where, direction, stack)
            return
        both = before["variants"] and after["variants"]
        before, after = union(self.old, before), union(self.new, after)
        # with known types the comparison below already sees "null"
        if both and (before["types"] is None or after["types"] is None):
            if direction == "request" and before["nullable"] and not _takes_null(after):
                self.add("request-type-changed", where, "null is no longer accepted")
            elif direction != "request" and after["nullable"] and not _takes_null(before):
                self.add("response-type-changed", where, "may now be null")
        if direction == "request":
            self.request_shape(before, after, where)
        else:
            self.response_shape(before, after, where, direction)
        # A name one side does not declare follows that side's map value schema, if it has one.
        for field in [*before["props"], *(f for f in after["props"] if f not in before["props"])]:
            values = [side["props"].get(field) or side["extra"] for side in (before, after)]
            if all(values):
                self.schema(*map(_child, values), f"{where}.{field}", direction, stack)
        # Items on one side only: an array on the other side takes or returns any item.
        if (before["items"] or after["items"]) and all(
                side["items"] or side["types"] is None or "array" in side["types"] for side in (before, after)):
            values = [_child(side["items"]) if side["items"] else ANY for side in (before, after)]
            self.schema(*values, f"{where}[]", direction, stack)
        # A map value schema on one side only: the other side takes or returns anything, unless it is closed.
        if ((before["extra"] or after["extra"]) and (before["extra"] or not before["closed"])
                and (after["extra"] or not after["closed"])):
            values = [_child(side["extra"]) if side["extra"] else ANY for side in (before, after)]
            self.schema(*values, f"{where}.*", direction, stack)

    def variants(self, before, after, where, direction, stack):
        old, new = before["variants"], _aligned(before["variants"], after["variants"])
        if direction == "request":
            for name in old.keys() - new.keys():
                self.add("request-variant-removed", where, name)
        else:
            for name in new.keys() - old.keys():
                self.add("response-variant-added", where, name, self.addition(where, direction))
        for name in old.keys() & new.keys():
            self.schema(old[name], new[name], f"{where}|{name}", direction, stack)

    def addition(self, where, direction):
        path = where.split(" ")[1]
        tolerant = any(self.spec == spec and path.startswith(prefix) for spec, prefix in TOLERANT)
        return WARNING if direction == "error" or tolerant else BREAKING

    def request_shape(self, old, new, where):
        if not _accepts(new["types"], old["types"]):
            self.add("request-type-changed", where, f"{_names(old['types'])} -> {_names(new['types'])}")
        elif new["format"] and old["format"] != new["format"] and (old["format"], new["format"]) != ("int32", "int64"):
            # a format that appears from nowhere is usually the spec catching up with the server
            self.add("request-type-changed", where, f"format {old['format']} -> {new['format']}",
                     BREAKING if old["format"] else WARNING)
        if new["enum"] is not None:
            if old["enum"] is None:
                self.add("request-enum-added", where, f"now limited to {sorted(new['enum'])}")
            else:
                for value in sorted(old["enum"] - new["enum"]):
                    self.add("request-enum-value-removed", where, value)
        for field in sorted(new["required"] - old["required"]):
            self.add("request-required-field-added", f"{where}.{field}", "is now required")
        if new["closed"] and not old["closed"]:
            self.add("request-additional-properties-forbidden", where, "additionalProperties: false")
        for field in sorted(old["props"].keys() - new["props"].keys()):
            self.add("request-property-removed", f"{where}.{field}", "no longer accepted",
                     BREAKING if new["closed"] else WARNING)
        for limit, value in new["limits"].items():
            previous = old["limits"].get(limit)
            if previous is None or (value != previous if limit == "pattern"
                                    else (value - previous) * TIGHTER[limit] > 0):
                self.add("request-constraint-tightened", where, f"{limit} {previous} -> {value}", WARNING)

    def response_shape(self, old, new, where, direction):
        if not _accepts(old["types"], new["types"]):
            self.add("response-type-changed", where, f"{_names(old['types'])} -> {_names(new['types'])}")
        elif old["format"] and old["format"] != new["format"]:
            self.add("response-type-changed", where, f"format {old['format']} -> {new['format']}")
        if old["enum"] is not None:
            added = ["any value"] if new["enum"] is None else sorted(new["enum"] - old["enum"])
            for value in added:
                self.add("response-enum-value-added", where, value, self.addition(where, direction))
        for field in sorted(old["props"].keys() - new["props"].keys()):
            self.add("response-property-removed", f"{where}.{field}", "removed")
        for field in sorted(old["required"] - new["required"]):
            if field in new["props"] or field not in old["props"]:
                self.add("response-property-no-longer-required", f"{where}.{field}", "may now be absent")


def compare(spec, old, new):
    return Comparison(spec, old, new).run()


# ---- allowlist ------------------------------------------------------------------------------------

def load_allowlist(text, today):
    """Returns (usable entries, errors)."""
    if text is None:
        return [], []
    try:
        data, duplicates = load(text)
    except GateError as error:
        return [], [f"{ALLOWLIST}: {error}"]
    if duplicates:
        return [], [f"{ALLOWLIST}: {d}" for d in duplicates]
    data = data or {}
    raw = data.get("entries") if isinstance(data, dict) else None
    if data and not isinstance(raw, list):
        return [], [f"{ALLOWLIST}: expected a list under `entries`"]
    entries, errors = [], []
    for index, entry in enumerate(raw or [], 1):
        label = f"{ALLOWLIST} entry {index}"
        if not isinstance(entry, dict):
            errors.append(f"{label}: not a mapping")
            continue
        missing = [k for k in ("spec", "rule", "location", "reason", "expires")
                   if not str(entry.get(k) or "").strip()]
        if missing:
            errors.append(f"{label}: missing {', '.join(missing)}")
            continue
        expires = entry["expires"]
        if not isinstance(expires, datetime.date):
            try:
                expires = datetime.date.fromisoformat(str(expires))
            except ValueError:
                errors.append(f"{label}: expires must be YYYY-MM-DD")
                continue
        if expires < today:
            entries.append({**entry, "expires": expires.isoformat(), "expired": True})
            continue
        entries.append({**entry, "expires": expires.isoformat()})
    return entries, errors


def _matches(entry, finding):
    pattern = ".*".join(map(re.escape, str(entry["location"]).split("*")))
    return (entry["spec"] == finding["spec"] and entry["rule"] == finding["rule"]
            and re.fullmatch(pattern, finding["location"]) is not None
            and ("detail" not in entry or str(entry["detail"]) == finding["detail"]))


def apply_allowlist(findings, entries):
    used = set()
    for finding in findings:
        finding["allowed"] = False
        for index, entry in enumerate(entries):
            if not entry.get("expired") and finding["severity"] == BREAKING and _matches(entry, finding):
                finding.update(allowed=True, reason=entry["reason"], expires=entry["expires"])
                used.add(index)
                break
    return [f"{'expired' if e.get('expired') else 'unused'} allowlist entry, remove it: {e['rule']} {e['location']}"
            for i, e in enumerate(entries) if i not in used]


# ---- git and report -------------------------------------------------------------------------------

def git(*args, root="."):
    return subprocess.run(["git", "-C", str(root), *args], capture_output=True, text=True, encoding="utf-8")


def resolve(ref, root="."):
    found = git("rev-parse", "--verify", "--quiet", f"{ref}^{{commit}}", root=root)
    if found.returncode:
        raise GateError(f"unknown git ref {ref!r} (shallow checkout?)")
    return found.stdout.strip()


def show(commit, path, root="."):
    """The file at a commit, or None when it does not exist there."""
    listed = git("ls-tree", "--name-only", commit, "--", path, root=root)
    if listed.returncode:
        raise GateError(listed.stderr.strip())
    if not listed.stdout.strip():
        return None
    blob = git("show", f"{commit}:{path}", root=root)
    if blob.returncode:
        raise GateError(blob.stderr.strip())
    return blob.stdout


def check(base, head, root=".", merge_base=False, today=None, specs=SPECS):
    base_commit, head_commit = resolve(base, root), resolve(head, root)
    if merge_base:
        found = git("merge-base", base_commit, head_commit, root=root)
        if found.returncode:
            raise GateError(f"no merge base of {base} and {head}")
        base_commit = found.stdout.strip()
    today = today or datetime.datetime.now(datetime.timezone.utc).date()
    entries, errors = load_allowlist(show(head_commit, ALLOWLIST, root), today)
    findings, notes = [], []
    for spec in specs:
        before, after = show(base_commit, spec, root), show(head_commit, spec, root)
        if after is None:
            if before is not None:
                findings.append({"spec": spec, "rule": "spec-removed", "severity": BREAKING,
                                 "location": spec, "detail": "removed"})
            continue
        try:
            new, duplicates = parse(after)
            errors += [f"{spec}: {message}" for message in duplicates + validate(new)]
            if before is not None:
                findings += compare(spec, parse(before)[0], new)
        except GateError as error:
            errors.append(f"{spec}: {error}")
    notes += apply_allowlist(findings, entries)
    failing = sum(f["severity"] == BREAKING and not f.get("allowed") for f in findings)
    return {"base": base_commit, "head": head_commit, "passed": not failing and not errors,
            "summary": {"breaking": failing, "allowed": sum(bool(f.get("allowed")) for f in findings),
                        "warnings": sum(f["severity"] == WARNING for f in findings), "errors": len(errors)},
            "errors": errors, "notes": notes, "findings": findings}


def render(report):
    lines = [f"API contract: {report['base'][:9]} -> {report['head'][:9]}"]
    lines += [f"ERROR    {e}" for e in report["errors"]]
    for f in sorted(report["findings"], key=lambda f: (f["severity"], f["spec"], f["rule"], f["location"])):
        tag = "ALLOWED" if f.get("allowed") else f["severity"].upper()
        lines.append(f"{tag:8} {f['spec'].split('/')[1]} [{f['rule']}] {f['location']}: {f['detail']}")
    lines += [f"NOTE     {n}" for n in report["notes"]]
    s = report["summary"]
    lines.append(f"{'PASS' if report['passed'] else 'FAIL'}: {s['breaking']} breaking, {s['allowed']} allowed, "
                 f"{s['warnings']} warnings, {s['errors']} errors")
    return "\n".join(lines)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--base", required=True, help="git ref with the released contract")
    parser.add_argument("--head", default="HEAD", help="git ref with the proposed contract")
    parser.add_argument("--merge-base", action="store_true", help="compare with the merge base of base and head")
    parser.add_argument("--json", help="write the report to this path")
    args = parser.parse_args(argv)
    try:
        report = check(args.base, args.head, merge_base=args.merge_base)
    except GateError as error:
        report = {"base": args.base, "head": args.head, "passed": False, "errors": [str(error)],
                  "notes": [], "findings": [],
                  "summary": {"breaking": 0, "allowed": 0, "warnings": 0, "errors": 1}}
    if args.json:
        with open(args.json, "w", encoding="utf-8") as handle:
            json.dump(report, handle, indent=2, ensure_ascii=False)
    print(render(report))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
