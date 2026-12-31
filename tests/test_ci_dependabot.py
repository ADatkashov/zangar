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

    def test_every_java_service_and_library_is_watched(self):
        updates = yaml.safe_load((ROOT / ".github/dependabot.yml").read_text())["updates"]
        for ecosystem, name in (("gradle", "build.gradle"), ("docker", "Dockerfile")):
            watched = {u["directory"].strip("/") for u in updates if u["package-ecosystem"] == ecosystem}
            present = {p.parent.relative_to(ROOT).as_posix()
                       for root in ("services", "platform") for p in (ROOT / root).rglob(name)}
            self.assertEqual(set(), present - watched, f"{ecosystem}: add these to .github/dependabot.yml")


if __name__ == "__main__":
    unittest.main()
