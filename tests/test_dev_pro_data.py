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
        sys.modules.pop("dev_pro_data", None)
        return importlib.import_module("dev_pro_data")


class ProDataTest(unittest.TestCase):
    def test_a_closed_order_is_never_reused(self):
        module = load()
        row = {"note": module.ESTIMATE_MARK, "status": "completed"}
        self.assertIsNone(module.open_order([row], module.ESTIMATE_MARK))
        self.assertEqual("arrived", module.open_order([row, {**row, "status": "arrived"}], module.ESTIMATE_MARK)["status"])

    def test_the_extra_numbers_are_synthetic(self):
        self.assertTrue(all(phone.startswith("+7701999") for _, phone in load().ACCOUNTS.values()))


if __name__ == "__main__":
    unittest.main()
