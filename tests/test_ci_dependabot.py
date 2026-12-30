import re
import unittest
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[1]


class DependabotTest(unittest.TestCase):
    def test_libraries_provided_by_keycloak_are_not_bumped_alone(self):
        policy = (ROOT / "platform/identity/tests/test_policy.py").read_text()
        block = re.search(r"runtime = \{.*?\}\}", policy, re.S)[0]
        provided = set(re.findall(r'"([\w.-]+:[\w.-]+)"\s*:', block))
        self.assertTrue(provided)
        updates = yaml.safe_load((ROOT / ".github/dependabot.yml").read_text())["updates"]
        entry = next(u for u in updates if u["directory"] == "/platform/identity/sms-otp")
        self.assertEqual(provided, {rule["dependency-name"] for rule in entry["ignore"]})


if __name__ == "__main__":
    unittest.main()
