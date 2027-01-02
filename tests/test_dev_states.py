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
        sys.modules.pop("dev_states", None)
        return importlib.import_module("dev_states")


class StatesTest(unittest.TestCase):
    def test_clean_keeps_accepted_jobs_finished_jobs_and_todays_new_one(self):
        module = load()
        jobs = [{"id": s, "status": s} for s in ("assigned", "accepted", "en_route", "arrived", "in_progress", "completed", "cancelled")]
        jobs.append({"id": "new", "status": "assigned"})
        closing = module.to_close(jobs, "[pro-demo:new:today]", {"new": "[pro-demo:new:today] x"})
        self.assertEqual(["assigned", "en_route", "arrived", "in_progress"], [j["id"] for j in closing])

    def test_the_numbers_are_synthetic(self):
        module = load()
        self.assertTrue(all(phone.startswith("+7701999") for _, phone in (module.INVITED, module.DEACTIVATED)))


if __name__ == "__main__":
    unittest.main()
