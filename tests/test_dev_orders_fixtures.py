import importlib
import sys
import types
import unittest
from pathlib import Path
from unittest import mock

OPS = Path(__file__).resolve().parents[1] / "services" / "home-services" / "ops"


def load():
    stubs = {name: types.ModuleType(name) for name in ("dev_device_fixtures", "dev_smoke")}
    with mock.patch.dict(sys.modules, stubs), mock.patch.object(sys, "path", [str(OPS), *sys.path]):
        sys.modules.pop("dev_orders_fixtures", None)
        return importlib.import_module("dev_orders_fixtures")


class ReusableOrdersTest(unittest.TestCase):
    def row(self, key, status):
        return {"id": f"{key}-{status}", "note": f"[orders-demo:{key}] test", "status": status}

    def test_an_open_key_never_reuses_a_closed_order(self):
        module = load()
        for status in ("completed", "cancelled", "declined"):
            self.assertEqual({}, module.reusable([self.row("working", status)]))
        found = module.reusable([self.row("working", "in_progress"), self.row("working", "completed")])
        self.assertEqual("working-in_progress", found["working"]["id"])

    def test_a_closed_key_keeps_its_order(self):
        module = load()
        found = module.reusable([self.row("completed_reviewed", "completed"), self.row("cancelled", "cancelled")])
        self.assertEqual({"completed_reviewed", "cancelled"}, set(found))


if __name__ == "__main__":
    unittest.main()
