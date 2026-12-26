"""The shared DEV endpoints are written once (.github/dev.env); every remaining copy must equal it."""
import pathlib
import re
import subprocess
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
WORKFLOWS = ROOT / ".github" / "workflows"
URL = re.compile(r"https://zangar-(?:identity-dev|dev-home-services)\.onrender\.com[\w/-]*")
# DEV-only tools that refuse to run anywhere else keep their own literal on purpose.
PINS = ("services/home-services/ops/dev_device_fixtures.py", "services/home-services/ops/dev_orders_fixtures.py",
        "services/home-services/ops/dev_specialist_link.py", "scripts/control/web_identity.py")


def values():
    lines = (ROOT / ".github" / "dev.env").read_text().splitlines()
    return dict(line.split("=", 1) for line in lines if line and not line.startswith("#"))


def load(overrides):
    out = subprocess.run(["bash", str(ROOT / ".github" / "dev-endpoints.sh")], check=True, capture_output=True,
                         text=True, env={"PATH": "/usr/bin:/bin", **overrides}).stdout
    return dict(line.split("=", 1) for line in out.splitlines())


class DevEndpointsTest(unittest.TestCase):
    def test_issuer_belongs_to_the_identity_origin(self):
        self.assertEqual(values()["IDENTITY_ORIGIN"] + "/realms/zangar-dev", values()["IDENTITY_ISSUER"])

    def test_repository_variables_override_the_file(self):
        self.assertEqual(values(), load({}))
        self.assertEqual(values(), load({"HOME_SERVICES_URL": ""}))
        self.assertEqual("https://other.example", load({"HOME_SERVICES_URL": "https://other.example"})["HOME_SERVICES_URL"])

    def test_no_workflow_repeats_a_url(self):
        for path in WORKFLOWS.glob("*.yml"):
            # The iOS workflows still carry fallbacks; the next test keeps them equal.
            if not path.name.startswith("ios"):
                self.assertEqual([], URL.findall(path.read_text()), path.name)

    def test_remaining_copies_equal_the_file(self):
        known = set(values().values())
        copies = [WORKFLOWS / "ios.yml", WORKFLOWS / "ios-testflight-dev.yml", *(ROOT / p for p in PINS)]
        for path in copies:
            found = URL.findall(path.read_text())
            self.assertTrue(found, path.name)
            self.assertEqual(set(), {u.rstrip("/") for u in found} - known, path.name)


if __name__ == "__main__":
    unittest.main()
