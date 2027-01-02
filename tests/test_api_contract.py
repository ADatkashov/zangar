import copy
import datetime
import io
import json
import subprocess
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest import mock

import yaml

from scripts import api_contract as gate

HOME = "services/home-services/api/openapi.yaml"
BEAUTY = "services/beauty/api/openapi.yaml"
TODAY = datetime.date(2026, 1, 15)


def ref(name):
    return {"$ref": f"#/components/schemas/{name}"}


def body(schema):
    return {"content": {"application/json": {"schema": schema}}}


def document():
    return {
        "openapi": "3.1.0",
        "paths": {"/api/v1/orders/{id}": {
            "parameters": [{"in": "path", "name": "id", "required": True, "schema": {"type": "string"}}],
            "post": {
                "operationId": "change",
                "parameters": [{"in": "query", "name": "lang", "schema": {"type": "string"}}],
                "requestBody": {"required": True, **body(ref("Write"))},
                "responses": {"200": {"description": "ok", **body(ref("Order"))},
                              "404": {"description": "no"}},
            }}},
        "components": {"schemas": {
            "Write": {"type": "object", "required": ["kind"], "properties": {
                "kind": {"type": "string", "enum": ["a", "b"]}, "note": {"type": "string"}}},
            "Order": {"allOf": [ref("Base"), {"type": "object", "required": ["status"], "properties": {
                "status": {"type": "string", "enum": ["pending", "done"]},
                "review": {"oneOf": [ref("Review"), {"type": "null"}]},
                "children": {"type": "array", "items": ref("Order")}}}]},
            "Base": {"type": "object", "required": ["id"], "properties": {
                "id": {"type": "string"}, "count": {"type": "integer"}}},
            "Review": {"type": "object", "properties": {"stars": {"type": "integer"}}},
        }},
    }


def operation(doc):
    return doc["paths"]["/api/v1/orders/{id}"]["post"]


def schema(doc, name):
    return doc["components"]["schemas"][name]


def order(doc):
    return schema(doc, "Order")["allOf"][1]


def findings(change, spec=HOME, base=None):
    old = base or document()
    new = copy.deepcopy(old)
    change(new)
    return gate.compare(spec, old, new)


def breaking(change, **kwargs):
    return sorted({f["rule"] for f in findings(change, **kwargs) if f["severity"] == "breaking"})


class CompareTest(unittest.TestCase):
    def test_unchanged_recursive_document_is_clean(self):
        self.assertEqual([], findings(lambda d: None))

    def test_compatible_additions_are_clean(self):
        def change(d):
            schema(d, "Write")["properties"]["extra"] = {"type": "string"}
            schema(d, "Write")["properties"]["kind"]["enum"].append("c")
            schema(d, "Base")["properties"]["added"] = {"type": "string"}
            operation(d)["responses"]["201"] = {"description": "created"}
            operation(d)["parameters"].append({"in": "query", "name": "page", "schema": {"type": "integer"}})
            d["paths"]["/api/v1/new"] = {"get": {"responses": {"200": {"description": "ok"}}}}
        self.assertEqual([], findings(change))

    def test_removed_path_and_operation(self):
        self.assertEqual(["path-removed"], breaking(lambda d: d["paths"].clear()))

        def only_method(d):
            item = d["paths"]["/api/v1/orders/{id}"]
            item["get"] = item.pop("post")
        self.assertEqual(["operation-removed"], breaking(only_method))

    def test_renaming_a_path_parameter_is_not_a_removal(self):
        def change(d):
            item = d["paths"].pop("/api/v1/orders/{id}")
            item["parameters"][0]["name"] = "orderId"
            d["paths"]["/api/v1/orders/{orderId}"] = item
        self.assertEqual([], findings(change))

    def test_removed_success_status_and_content_type(self):
        self.assertEqual(["response-status-removed"], breaking(lambda d: operation(d)["responses"].pop("200")))
        self.assertEqual([], findings(lambda d: operation(d)["responses"].pop("404")))

        def media(d):
            content = operation(d)["responses"]["200"]["content"]
            content["text/plain"] = content.pop("application/json")
        self.assertEqual(["response-content-type-removed"], breaking(media))

    def test_new_required_request_parameter_field_and_body(self):
        def parameter(d):
            operation(d)["parameters"].append(
                {"in": "header", "name": "Key", "required": True, "schema": {"type": "string"}})
        self.assertEqual(["request-required-parameter-added"], breaking(parameter))
        self.assertEqual(["request-required-parameter-added"],
                         breaking(lambda d: operation(d)["parameters"][0].update(required=True)))
        self.assertEqual(["request-required-field-added"],
                         breaking(lambda d: schema(d, "Write")["required"].append("note")))
        optional = document()
        del operation(optional)["requestBody"]["required"]
        self.assertEqual(["request-body-required"],
                         breaking(lambda d: operation(d)["requestBody"].update(required=True), base=optional))

    def test_request_type_change_and_removed_enum_value(self):
        note = lambda d, value: schema(d, "Write")["properties"].update(note=value)  # noqa: E731
        self.assertEqual(["request-type-changed"], breaking(lambda d: note(d, {"type": "integer"})))
        self.assertEqual(["request-enum-value-removed"],
                         breaking(lambda d: schema(d, "Write")["properties"]["kind"]["enum"].remove("b")))

    def test_request_integer_may_widen_to_number_but_not_back(self):
        base = document()
        schema(base, "Write")["properties"]["note"] = {"type": "integer"}
        widen = lambda d: schema(d, "Write")["properties"]["note"].update(type="number")  # noqa: E731
        self.assertEqual([], findings(widen, base=base))
        narrow = copy.deepcopy(base)
        widen(narrow)
        self.assertEqual(["request-type-changed"], [f["rule"] for f in gate.compare(HOME, narrow, base)])

    def test_response_property_removed_retyped_or_optional(self):
        self.assertEqual(["response-property-removed"],
                         breaking(lambda d: schema(d, "Base")["properties"].pop("count")))
        self.assertEqual(["response-type-changed"],
                         breaking(lambda d: schema(d, "Base")["properties"]["count"].update(type="string")))
        self.assertEqual(["response-type-changed"],
                         breaking(lambda d: schema(d, "Base")["properties"]["id"].update(type=["string", "null"])))
        self.assertEqual(["response-property-no-longer-required"],
                         breaking(lambda d: schema(d, "Base")["required"].remove("id")))

    def test_change_behind_oneof_null_and_ref_is_found(self):
        self.assertEqual(["response-property-removed"],
                         breaking(lambda d: schema(d, "Review")["properties"].pop("stars")))

    def test_added_oneof_variant_and_inlined_ref(self):
        base = document()
        base["components"]["schemas"]["Other"] = {"type": "object"}
        order(base)["properties"]["review"] = {"oneOf": [ref("Review"), ref("Other")]}

        def add(d):
            d["components"]["schemas"]["Third"] = {"type": "object"}
            order(d)["properties"]["review"]["oneOf"].append(ref("Third"))
        self.assertEqual(["response-variant-added"], breaking(add, base=base))

        def inline(d):
            schema(d, "Write")["properties"]["note"] = {"allOf": [{"type": "string"}]}
        self.assertEqual([], findings(inline))

    def test_response_enum_severity_follows_the_client_parsers(self):
        add = lambda d: order(d)["properties"]["status"]["enum"].append("paused")  # noqa: E731
        self.assertEqual(["response-enum-value-added"], breaking(add))
        self.assertEqual(["warning"], [f["severity"] for f in findings(add, spec=BEAUTY)])
        base = document()
        base["paths"] = {"/api/v1/control/orders/{id}": base["paths"]["/api/v1/orders/{id}"]}
        self.assertEqual(["warning"], [f["severity"] for f in findings(add, base=base)])

    def test_anonymous_access_removed(self):
        base = document()
        operation(base)["security"] = [{"bearer": []}, {}]
        self.assertEqual(["authentication-now-required"],
                         breaking(lambda d: operation(d).update(security=[{"bearer": []}]), base=base))


class ReviewRegressionTest(unittest.TestCase):
    def secured(self, *requirements):
        doc = document()
        operation(doc)["security"] = list(requirements)
        return doc

    def test_tightened_security_is_breaking_and_an_added_alternative_is_not(self):
        base = self.secured({"bearer": ["read"]})
        for tighter in ([{"bearer": ["read"], "key": []}], [{"bearer": ["read", "admin"]}], [{"key": []}]):
            self.assertEqual(["authentication-requirement-tightened"],
                             breaking(lambda d: operation(d).update(security=tighter), base=base), tighter)
        for looser in ([{"bearer": ["read"]}, {"key": []}], [{"bearer": []}], []):
            self.assertEqual([], breaking(lambda d: operation(d).update(security=looser), base=base), looser)

    def test_a_redefined_security_scheme_is_not_enough(self):
        base = self.secured({"bearer": []})
        base.setdefault("components", {})["securitySchemes"] = {"bearer": {"type": "http", "scheme": "bearer"}}
        scheme = lambda d: d["components"]["securitySchemes"]["bearer"]
        self.assertEqual(["authentication-requirement-tightened"],
                         breaking(lambda d: scheme(d).update(scheme="basic"), base=base))
        self.assertEqual([], findings(lambda d: scheme(d).update(description="JWT"), base=base))

    def test_api_key_names_keep_their_case_outside_headers(self):
        for place, expected in (("query", ["authentication-requirement-tightened"]),
                                ("cookie", ["authentication-requirement-tightened"]), ("header", [])):
            base = self.secured({"key": []})
            base.setdefault("components", {})["securitySchemes"] = {
                "key": {"type": "apiKey", "in": place, "name": "apiKey"}}
            renamed = lambda d: d["components"]["securitySchemes"]["key"].update(name="apikey")
            self.assertEqual(expected, breaking(renamed, base=base), place)

    def test_merge_keys_are_read(self):
        doc, duplicates = gate.load("a: &a {x: 1}\nb: {<<: *a, y: 2}\n")
        self.assertEqual({"x": 1, "y": 2}, doc["b"])
        self.assertEqual([], duplicates)

    def union_of(self, *variants):
        doc = document()
        schema(doc, "Base")["properties"]["value"] = {"oneOf": list(variants)}
        return doc

    def test_reordered_unnamed_variants_and_lost_or_gained_null(self):
        text = {"type": "string"}
        number = {"type": "integer"}
        swapped = lambda d: schema(d, "Base")["properties"]["value"]["oneOf"].reverse()
        self.assertEqual([], findings(swapped, base=self.union_of(text, number)))
        untyped = self.union_of({"const": "a"}, {"const": "b"})
        nulled = lambda d: schema(d, "Base")["properties"]["value"]["oneOf"].append({"type": "null"})
        self.assertEqual(["response-type-changed"], breaking(nulled, base=untyped))

    def test_reordered_variants_of_one_type_with_compatible_edits(self):
        card = {"type": "object", "properties": {"pan": {"type": "string"}}}
        cash = {"type": "object", "properties": {"amount": {"type": "integer"}}}

        def change(d):
            variants = schema(d, "Base")["properties"]["value"]["oneOf"]
            variants.reverse()
            for variant in variants:
                variant["description"] = "documented"
            variants[0]["properties"]["note"] = {"type": "string"}
        self.assertEqual([], findings(change, base=self.union_of(card, cash)))

    def test_properties_named_like_documentation_tell_variants_apart(self):
        first = {"type": "object", "properties": {"title": {"type": "string"}}}
        second = {"type": "object", "properties": {"description": {"type": "integer"}}}

        def change(d):
            schema(d, "Base")["properties"]["value"]["oneOf"].reverse()
        self.assertEqual([], findings(change, base=self.union_of(first, second)))

    def test_null_in_enums_and_unconstrained_schemas(self):
        def value(declared):
            doc = document()
            schema(doc, "Base")["properties"]["value"] = declared
            return doc

        def to(declared):
            return lambda d: schema(d, "Base")["properties"].update(value=declared)
        self.assertEqual(["response-enum-value-added"], breaking(to({"enum": ["a", None]}), base=value({"enum": ["a"]})))
        narrowed = to({"oneOf": [{"type": "string"}, {"type": "integer"}, {"type": "null"}]})
        self.assertEqual([], [f for f in breaking(narrowed, base=value({})) if f == "response-type-changed"])

    def test_array_items_on_one_side_only(self):
        doc = document()
        schema(doc, "Base")["properties"]["value"] = {"type": "array", "items": {"type": "string"}}
        any_item = lambda d: schema(d, "Base")["properties"]["value"].pop("items")
        self.assertIn("response-type-changed", breaking(any_item, base=doc))

    def test_property_added_over_a_map_value_schema(self):
        doc = document()
        schema(doc, "Base")["properties"]["value"] = {"type": "object", "additionalProperties": {"type": "integer"}}
        named = lambda d: schema(d, "Base")["properties"]["value"].update(properties={"x": {"type": "string"}})
        self.assertIn("response-type-changed", breaking(named, base=doc))

    def test_value_schema_on_one_side_only(self):
        base = document()
        schema(base, "Write")["properties"]["map"] = {"type": "object"}
        restrict = lambda d: schema(d, "Write")["properties"]["map"].update(additionalProperties={"type": "string"})
        self.assertEqual(["request-type-changed"], breaking(restrict, base=base))
        base = document()
        schema(base, "Base")["properties"]["map"] = {"type": "object", "additionalProperties": {"type": "string"}}
        widen = lambda d: schema(d, "Base")["properties"]["map"].pop("additionalProperties")
        self.assertEqual(["response-type-changed"], breaking(widen, base=base))

    def test_allowlist_detail_limits_an_entry_to_one_value(self):
        entry = {"spec": "s", "rule": "r", "location": "l", "reason": "x", "expires": "2027-01-01", "detail": '"a"'}
        found = [{"spec": "s", "rule": "r", "location": "l", "detail": d, "severity": "breaking"}
                 for d in ('"a"', '"b"')]
        gate.apply_allowlist(found, [entry])
        self.assertEqual([True, False], [f["allowed"] for f in found])


class ValidateTest(unittest.TestCase):
    def test_valid(self):
        self.assertEqual([], gate.validate(document()))

    def test_unresolved_ref(self):
        doc = document()
        order(doc)["properties"]["review"] = ref("Gone")
        self.assertIn("unresolved $ref", gate.validate(doc)[0])

    def test_undeclared_path_parameter_and_duplicate_operation_id(self):
        doc = document()
        doc["paths"]["/api/v1/x/{xId}"] = {"get": {"operationId": "change", "responses": {"200": {}}}}
        errors = "\n".join(gate.validate(doc))
        self.assertIn("{xId} is not declared", errors)
        self.assertIn("duplicate operationId change", errors)

    def test_duplicate_yaml_key_is_reported(self):
        _, duplicates = gate.parse("paths: {}\ncomponents:\n  A: 1\n  A: 2\n")
        self.assertEqual(1, len(duplicates))


class AllowlistTest(unittest.TestCase):
    ENTRY = {"spec": HOME, "rule": "response-enum-value-added", "location": "POST /api/v1/orders/* *.status",
             "reason": "apps of every release ignore it", "expires": "2026-01-15"}

    def load(self, *entries):
        return gate.load_allowlist(yaml.safe_dump({"entries": list(entries)}), TODAY)

    def test_accepts_only_the_matching_finding(self):
        entries, errors = self.load(self.ENTRY)
        found = findings(lambda d: (order(d)["properties"]["status"]["enum"].append("paused"),
                                    schema(d, "Base")["properties"].pop("count")))
        self.assertEqual([], errors)
        self.assertEqual([], gate.apply_allowlist(found, entries))
        self.assertEqual({"response-enum-value-added": True, "response-property-removed": False},
                         {f["rule"]: f["allowed"] for f in found})

    def test_expired_entry_allows_nothing(self):
        entries, errors = self.load({**self.ENTRY, "expires": "2026-01-14"})
        found = findings(lambda d: order(d)["properties"]["status"]["enum"].append("paused"))
        notes = gate.apply_allowlist(found, entries)
        self.assertEqual(([], False), (errors, found[0]["allowed"]))
        self.assertIn("expired allowlist entry", notes[0])

    def test_incomplete_and_bad_date_fail(self):
        for change in ({"reason": " "}, {"expires": "soon"}):
            entries, errors = self.load({**self.ENTRY, **change})
            self.assertEqual(([], 1), (entries, len(errors)), change)

    def test_missing_file_allows_nothing(self):
        self.assertEqual(([], []), gate.load_allowlist(None, TODAY))


class GitTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.git("init", "-q", "-b", "main")
        self.git("config", "user.email", "ci@example.invalid")
        self.git("config", "user.name", "ci")
        self.git("config", "commit.gpgsign", "false")
        self.write(HOME, yaml.safe_dump(document()))
        self.base = self.commit()

    def git(self, *args):
        return subprocess.run(["git", "-C", str(self.root), *args], check=True,
                              capture_output=True, text=True).stdout.strip()

    def write(self, path, text):
        target = self.root / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(text, encoding="utf-8")

    def commit(self):
        self.git("add", "-A")
        self.git("commit", "-q", "--allow-empty", "-m", "x")
        return self.git("rev-parse", "HEAD")

    def check(self, **kwargs):
        return gate.check(self.base, "HEAD", root=self.root, today=TODAY, **kwargs)

    def break_contract(self):
        doc = document()
        schema(doc, "Base")["properties"].pop("count")
        self.write(HOME, yaml.safe_dump(doc))
        self.commit()

    def test_break_fails_until_allowlisted_and_again_after_expiry(self):
        self.break_contract()
        self.assertFalse(self.check()["passed"])
        entry = {"spec": HOME, "rule": "response-property-removed", "location": "*", "reason": "unused field",
                 "expires": "2026-02-01"}
        self.write(gate.ALLOWLIST, yaml.safe_dump({"entries": [entry]}))
        self.commit()
        report = self.check()
        self.assertTrue(report["passed"])
        self.assertGreater(report["summary"]["allowed"], 0)
        late = gate.check(self.base, "HEAD", root=self.root, today=datetime.date(2026, 2, 2))
        self.assertFalse(late["passed"])

    def test_deleted_spec_is_breaking(self):
        (self.root / HOME).unlink()
        self.commit()
        self.assertEqual(["spec-removed"], [f["rule"] for f in self.check()["findings"]])

    def test_merge_base_ignores_what_the_base_branch_added_later(self):
        self.git("checkout", "-q", "-b", "feature")
        head = self.commit()
        self.git("checkout", "-q", "main")
        doc = document()
        doc["paths"]["/api/v1/later"] = {"get": {"responses": {"200": {}}}}
        self.write(HOME, yaml.safe_dump(doc))
        main = self.commit()
        self.assertTrue(gate.check(main, head, root=self.root, merge_base=True)["passed"])
        self.assertFalse(gate.check(main, head, root=self.root)["passed"])

    def test_unknown_ref_fails_closed(self):
        with self.assertRaises(gate.GateError):
            gate.check("0" * 40, "HEAD", root=self.root)

    def test_main_writes_the_json_report_and_exit_code(self):
        self.break_contract()
        output = self.root / "report.json"
        real = gate.check
        with mock.patch.object(gate, "check", lambda b, h, **kw: real(b, h, root=self.root, **kw)), \
                redirect_stdout(io.StringIO()) as text:
            self.assertEqual(1, gate.main(["--base", self.base, "--json", str(output)]))
        self.assertIn("response-property-removed", text.getvalue())
        self.assertFalse(json.loads(output.read_text(encoding="utf-8"))["passed"])


if __name__ == "__main__":
    unittest.main()
