import importlib
import sys
import types
import unittest
from pathlib import Path
from unittest import mock

OPS = Path(__file__).resolve().parents[1] / "services" / "home-services" / "ops"


def load():
    stubs = {name: types.ModuleType(name) for name in ("dev_device_fixtures", "dev_smoke", "dev_specialist_link")}
    with mock.patch.dict(sys.modules, stubs), mock.patch.object(sys, "path", [str(OPS), *sys.path]):
        sys.modules.pop("dev_client_data", None)
        return importlib.import_module("dev_client_data")


class ClientDataTest(unittest.TestCase):
    def test_only_a_completed_fixture_order_that_can_still_be_paid_is_reused(self):
        module = load()
        rows = [
            {"id": "open", "status": "in_progress", "note": "[orders-demo:working]"},
            {"id": "real", "status": "completed", "note": "no marker"},
            {"id": "paid", "status": "completed", "note": "[orders-demo:completed_reviewed]"},
            {"id": "unpaid", "status": "completed", "note": "[orders-demo:payment_ready]"},
        ]
        found = module.payable_order(rows, lambda job: {"payable": job != "paid"})
        self.assertEqual("unpaid", found["id"])
        self.assertIsNone(module.payable_order(rows[:3], lambda job: {"payable": job != "paid"}))

    def test_payment_methods_are_only_added_never_switched_off(self):
        module = load()
        cash = {"kind": "cash", "enabled": True, "instructions": None}
        added = module.with_methods([cash, {"kind": "kaspi_qr", "enabled": False, "instructions": None}])
        self.assertIn(cash, added)
        self.assertEqual(["card_pos", "cash", "kaspi_qr"], sorted(m["kind"] for m in added if m["enabled"]))
        self.assertIsNone(module.with_methods(added))


if __name__ == "__main__":
    unittest.main()
