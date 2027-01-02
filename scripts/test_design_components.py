import json
import pathlib
import tempfile
import unittest

import design_components as dc


class ComponentChecksTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = pathlib.Path(tmp.name)
        self.write(f"{dc.PACKAGE_LIB}/src/card.dart", "class ZCard {}\nconst c = Color(0xFF000000);\n")
        self.write(dc.BASELINE, json.dumps({"color": 1, "textStyle": 0, "radius": 0}))

    def write(self, path, text):
        (self.root / path).parent.mkdir(parents=True, exist_ok=True)
        (self.root / path).write_text(text, encoding="utf-8")

    def test_registry_symbols_must_exist(self):
        ref = {"file": f"{dc.PACKAGE_LIB}/src/card.dart", "symbol": "ZCard"}
        self.assertEqual(dc.registry_errors({"components": [{"name": "Card", "dart": [ref]}]}, self.root), [])
        ref["symbol"] = "ZNope"
        self.assertTrue(dc.registry_errors({"components": [{"name": "Card", "dart": [ref]}]}, self.root))

    def test_a_mention_is_not_a_declaration(self):
        source = "// ZGone was here\nfinal x = ZUsed();\nThemeData zTheme() => t;\nconst zGap = 4;\n"
        self.assertTrue(dc.declares(source, "zTheme"))
        self.assertTrue(dc.declares(source, "zGap"))
        self.assertFalse(dc.declares(source, "ZUsed"))
        self.assertFalse(dc.declares(source, "ZGone"))

    def test_figma_nodes_are_well_formed_and_unique(self):
        entries = [{"name": "A", "figmaNodeId": "1:2"}, {"name": "B", "figmaNodeId": "1:2"},
                   {"name": "C", "figmaNodeId": "x"}]
        errors = " ".join(dc.registry_errors({"components": entries}, self.root))
        self.assertIn("already used by A", errors)
        self.assertIn("malformed figmaNodeId", errors)

    def test_app_may_not_redeclare_a_shared_widget(self):
        self.assertEqual(dc.duplicate_errors(self.root), [])
        self.write("apps/x/lib/card.dart", "final class ZCard {}\n")
        self.assertIn("redeclares shared ZCard", dc.duplicate_errors(self.root)[0])

    def test_hardcoded_styles_in_the_design_package_cannot_grow(self):
        self.assertEqual(dc.ratchet_errors(self.root), [])
        self.write(f"{dc.PACKAGE_LIB}/src/more.dart", "const d = Color(0xFF111111);\n")
        self.assertIn("color literals grew", dc.ratchet_errors(self.root)[0])
        self.write(f"{dc.PACKAGE_LIB}/src/more.dart", "")
        self.write(f"{dc.PACKAGE_LIB}/src/{dc.GENERATED}", "const d = Color(0xFF111111);\n")
        self.assertEqual(dc.ratchet_errors(self.root), [])



class DriftTest(unittest.TestCase):
    def test_growth_in_an_app_is_reported_and_a_level_count_is_not(self):
        with tempfile.TemporaryDirectory() as directory:
            root = pathlib.Path(directory)
            (root / "apps/zangar_x/lib").mkdir(parents=True)
            (root / "apps/zangar_x/lib/a.dart").write_text("final c = Color(0xFF000000);", encoding="utf-8")
            (root / "docs/design-system/registry").mkdir(parents=True)
            baseline = root / dc.APP_BASELINE
            baseline.write_text('{"zangar_x": {"color": 1}}', encoding="utf-8")
            self.assertEqual(dc.drift_warnings(root), [])
            baseline.write_text('{"zangar_x": {"color": 0}}', encoding="utf-8")
            self.assertIn("grew from 0 to 1", dc.drift_warnings(root)[0])


if __name__ == "__main__":
    unittest.main()
