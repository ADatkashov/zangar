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

    def write(self, path, text):
        (self.root / path).parent.mkdir(parents=True, exist_ok=True)
        (self.root / path).write_text(text, encoding="utf-8")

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

    def test_figma_links_are_well_formed_and_unique(self):
        def link(key="k", node="1:2", url="https://www.figma.com/design/k?node-id=1-2"):
            return {"fileKey": key, "nodeId": node, "url": url}

        self.assertEqual("", self.errors(record(figma=link())))
        self.assertIn("malformed", self.errors(record(figma=link(node="1-2"))))
        self.assertIn("malformed", self.errors(record(figma=link(url="https://example.com"))))
        self.assertIn("malformed", self.errors(record(figma=link(key=None))))
        self.assertIn("already used", self.errors(record(figma=link()), record(id="CL-HS-002", figma=link())))

    def test_endpoints_must_exist_in_a_spec(self):
        self.write(registry.design_apis.SPECS["beauty"],
                   "openapi: 3.0.3\npaths:\n  /api/v1/a/{itemId}:\n    get:\n      summary: x\n")
        self.assertEqual("", self.errors(record(apis=["GET /api/v1/a/{id}"])))
        self.assertIn("no OpenAPI", self.errors(record(apis=["POST /api/v1/a/{id}"])))
        self.assertIn("VERB /path", self.errors(record(apis=["/api/v1/a"])))
        warnings = []
        self.assertEqual([], registry.validate({"screens": [record(apis=["GET /api/v1/b"])]}, self.root, warnings))
        self.assertIn("no OpenAPI", warnings[0])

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


class ApiMappingTest(unittest.TestCase):
    """The screen -> endpoint derivation on a miniature app."""

    FILES = {
        registry.design_apis.SPECS["home-services"]: "paths:\n"
            "  /api/v1/items:\n    get:\n    post:\n"
            "  /api/v1/items/{id}:\n    delete:\n"
            "  /api/v1/jobs/{id}/start:\n    post:\n"
            "  /api/v1/other:\n    get:\n",
        "apps/zangar_client/lib/items_api.dart": """
abstract interface class ItemsApi { Future<void> list(); Future<void> remove(String id); Future<void> add(); }
class HttpItemsApi implements ItemsApi {
  static const _base = '/api/v1/items';
  Future<void> list() => _get(_u(_base));
  Future<void> remove(String id) => _json(() => http.Request('DELETE', _u('$_base/$id')));
  Future<void> add() async { final uri = _u('/api/v1/items'); await _post(uri); }
  Future<void> other() => _get(_u('/api/v1/other'));
  Future<void> unknown() => _get(_u('/api/v1/not-in-spec'));
}
""",
        "apps/zangar_client/lib/items_controller.dart": """
class ItemsController {
  ItemsController(this._api);
  final ItemsApi _api;
  Future<void> load() => _api.list();
}
""",
        "apps/zangar_client/lib/items_screen.dart": """
class ItemsScreen extends StatefulWidget { final ItemsApi api; }
class _ItemsScreenState extends State<ItemsScreen> {
  late final _items = ItemsController(widget.api);
  void init() { _items.load(); }  // widget.api.other() in a comment does not count
  void tap(String id) => run(widget.api.remove, id);
}
""",
    }

    def test_calls_are_followed_through_types(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            for name, text in self.FILES.items():
                (root / name).parent.mkdir(parents=True, exist_ok=True)
                (root / name).write_text(text)
            screen = record(flutter=["apps/zangar_client/lib/items_screen.dart"])
            expected = ["GET /api/v1/items", "DELETE /api/v1/items/{id}"]
            self.assertEqual({"CL-HS-001": expected}, registry.design_apis.derive([screen], root))
            data = {"screens": [screen]}
            registry.api_mapping(data, root, fill=True)
            self.assertEqual(expected, screen["apis"])
            screen["apis"] = ["GET /api/v1/other"]
            report = "\n".join(registry.api_mapping(data, root, fill=True))
            self.assertIn("recorded only ['GET /api/v1/other']", report)
            self.assertEqual(["GET /api/v1/other"], screen["apis"])


if __name__ == "__main__":
    unittest.main()
