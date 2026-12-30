import contextlib
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import design_registry as registry


def record(**changes):
    base = {
        "id": "CL-HS-001", "app": "client", "direction": "home-services", "title": "Home",
        "references": ["ref.png"], "figma": {"fileKey": None, "nodeId": None, "url": None},
        "flutter": ["screen.dart"], "apis": [], "lightDark": "light", "localization": ["ru"], "tests": [],
        "lastChecked": None, "dsVersion": "1.0.0", "status": "BACKEND_INTEGRATED", "blockers": [],
    }
    base.update(changes)
    return base


class RegistryTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        for name in ("ref.png", "screen.dart", "cmp.png"):
            (self.root / name).write_text("x")

    def errors(self, *records):
        return " ".join(registry.validate({"screens": list(records)}, self.root))

    def test_valid_record(self):
        self.assertEqual("", self.errors(record()))

    def test_duplicate_id(self):
        self.assertIn("duplicate id", self.errors(record(), record()))

    def test_enums(self):
        for field in ("app", "direction", "status", "lightDark"):
            self.assertIn("invalid " + field, self.errors(record(**{field: "nope"})), field)
        self.assertIn("invalid localization", self.errors(record(localization=["de"])))

    def test_missing_paths(self):
        for field in ("references", "flutter", "tests"):
            self.assertIn("does not exist", self.errors(record(**{field: ["gone"]})), field)
        self.assertIn("does not exist", self.errors(record(references=["../ref.png"])))

    def test_verified_requires_evidence(self):
        for status in ("VISUALLY_VERIFIED", "DEV_VERIFIED"):
            self.assertIn("requires evidence", self.errors(record(status=status)))
            self.assertEqual("", self.errors(record(status=status, evidence=["cmp.png"])))
            self.assertEqual("", self.errors(record(status=status, evidence=["run 123"])))
            self.assertIn("neither", self.errors(record(status=status, evidence=["gone.png"])))

    def test_implemented_requires_flutter(self):
        self.assertIn("requires flutter", self.errors(record(status="FLUTTER_IMPLEMENTED", flutter=[])))
        self.assertEqual("", self.errors(record(status="REFERENCE_IMPORTED", flutter=[])))

    def test_figma_status_requires_frame(self):
        self.assertIn("requires figma", self.errors(record(status="FIGMA_READY")))

    def test_render_check_detects_stale_document(self):
        path = self.root / registry.REGISTRY
        path.parent.mkdir(parents=True)
        path.write_text(json.dumps({"screens": [record()]}))
        args = ["render", "--root", str(self.root)]
        with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(1, registry.main(args + ["--check"]))
            self.assertEqual(0, registry.main(args))
            self.assertEqual(0, registry.main(args + ["--check"]))
            path.write_text(json.dumps({"screens": [record(title="Changed")]}))
            self.assertEqual(1, registry.main(args + ["--check"]))

    def test_repository_registry_is_valid_and_rendered(self):
        data = json.loads((registry.ROOT / registry.REGISTRY).read_text(encoding="utf-8"))
        self.assertEqual([], registry.validate(data))
        self.assertEqual(registry.render(data), (registry.ROOT / registry.DOC).read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()
