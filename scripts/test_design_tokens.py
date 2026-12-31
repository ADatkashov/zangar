import copy
import tempfile
import pathlib
import unittest

import design_tokens as dt


class SnapshotTest(unittest.TestCase):
    def setUp(self):
        self.doc = dt.load()

    def test_snapshot_is_valid_and_generated_files_are_current(self):
        self.assertEqual(dt.validate(self.doc), [])
        self.assertEqual(dt.DART.read_text(encoding="utf-8"), dt.render_dart(self.doc))
        self.assertEqual(dt.LOCK.read_text(encoding="utf-8"), dt.render_lock(self.doc))

    def test_generation_is_deterministic(self):
        self.assertEqual(dt.render_dart(self.doc), dt.render_dart(copy.deepcopy(self.doc)))


class ValidationTest(unittest.TestCase):
    def setUp(self):
        self.doc = dt.load()

    def errors(self):
        return "\n".join(dt.validate(self.doc))

    def test_unknown_alias(self):
        self.doc["semantic"]["color"]["ink"]["light"] = "{primitive.color.nope.1}"
        self.assertIn("unknown token referenced", self.errors())

    def test_semantic_must_not_hold_raw_hex(self):
        self.doc["semantic"]["color"]["ink"]["light"] = "#000000"
        self.assertIn("must reference a primitive", self.errors())

    def test_semantic_colour_needs_both_modes(self):
        del self.doc["semantic"]["color"]["ink"]["dark"]
        self.assertIn("need both light and dark", self.errors())

    def test_overlay_theme_cannot_invent_colours(self):
        self.doc["theme"]["pro"]["color"]["sparkle"] = dict(self.doc["theme"]["pro"]["color"]["primary"])
        self.assertIn("unknown semantic colours", self.errors())

    def test_component_may_not_reference_primitives(self):
        self.doc["component"]["card"]["border"]["$value"] = "{primitive.color.white.0}"
        self.assertIn("semantic tokens only", self.errors())


class CompatibilityTest(unittest.TestCase):
    def setUp(self):
        self.old = dt.load()
        self.new = copy.deepcopy(self.old)

    def test_unchanged_is_compatible(self):
        self.assertEqual(dt.diff_errors(self.old, self.new), [])

    def test_removal_needs_deprecation_and_major_version(self):
        del self.new["component"]["sheet"]["radius"]
        errors = "\n".join(dt.diff_errors(self.old, self.new))
        self.assertIn("component.sheet.radius", errors)
        self.assertIn("major change", errors)
        self.new["deprecated"] = {"component.sheet.radius": {"replacement": "semantic.radius.sheet"}}
        self.new["version"] = "2.0.0"
        self.assertEqual(dt.diff_errors(self.old, self.new), [])

    def test_value_change_needs_patch_bump(self):
        self.new["primitive"]["space"]["4"]["$value"] = 5
        self.assertTrue(dt.diff_errors(self.old, self.new))
        major, minor, patch = (int(part) for part in self.old["version"].split("."))
        self.new["version"] = f"{major}.{minor}.{patch + 1}"
        self.assertEqual(dt.diff_errors(self.old, self.new), [])


class FigmaTest(unittest.TestCase):
    def test_payload_lists_every_token_with_dependencies_first(self):
        doc = dt.load()
        rows = dt.figma_payload(doc)["rows"]
        names = [row[0] for row in rows]
        synced = [n for n in dt.flatten(doc) if not n.startswith(dt.READ_FROM_FIGMA)]
        self.assertEqual(sorted(names), sorted(synced))
        self.assertLess(len(synced), len(dt.flatten(doc)))
        seen = set()
        for name, *values in rows:
            for value in values:
                if isinstance(value, str) and value[0] in "~@":
                    target = "primitive.color." + value[1:] if value[0] == "~" else value[1:]
                    self.assertIn(target, seen, name)
            seen.add(name)

    def test_compare_reports_drift(self):
        doc = dt.load()
        tokens = dt.flatten(doc)
        export = {
            name: {m: dt.resolve(tokens, leaf.get("$value", leaf.get(m)), m) for m in dt.MODES if leaf.get("$value", leaf.get(m)) is not None}
            for name, leaf in tokens.items()
        }
        self.assertEqual(dt.compare_export(doc, export), [])
        export["semantic.color.ink"]["light"] = "#000000"
        export["semantic.color.extra"] = {"light": "#000000"}
        report = "\n".join(dt.compare_export(doc, export))
        self.assertIn("changed: semantic.color.ink [light]", report)
        self.assertIn("only in Figma: semantic.color.extra", report)

    def test_snapshot_drift_is_a_warning(self):
        doc = dt.load()
        with tempfile.TemporaryDirectory() as tmp:
            path = pathlib.Path(tmp) / "export.json"
            self.assertEqual(dt.snapshot_warnings(doc, path), [])
            path.write_text('{"semantic.color.extra": {"light": "#000000"}}', encoding="utf-8")
            self.assertIn("::warning::Figma variables: only in Figma: semantic.color.extra", dt.snapshot_warnings(doc, path))


if __name__ == "__main__":
    unittest.main()
