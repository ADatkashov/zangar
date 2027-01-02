import json
import unittest
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[1]


class ConcurrencyTest(unittest.TestCase):
    def test_a_later_main_commit_never_replaces_the_run_of_an_earlier_one(self):
        for path in sorted((ROOT / ".github/workflows").glob("*.yml")):
            workflow = yaml.safe_load(path.read_text())
            triggers = workflow.get(True) or {}
            group = (workflow.get("concurrency") or {}).get("group")
            if group and isinstance(triggers, dict) and "push" in triggers and "pull_request" in triggers:
                self.assertRegex(group, r"github\.(run_id|sha)", path.name)


class RulesetTest(unittest.TestCase):
    def test_main_ruleset_requires_checks_from_actions_without_bypass(self):
        ruleset = json.loads((ROOT / ".github/rulesets/main.json").read_text())
        rules = {rule["type"]: rule.get("parameters", {}) for rule in ruleset["rules"]}
        self.assertEqual([], ruleset["bypass_actors"])
        self.assertLessEqual({"deletion", "non_fast_forward", "pull_request", "required_status_checks"}, set(rules))
        checks = rules["required_status_checks"]["required_status_checks"]
        self.assertIn("ci-gate", {check["context"] for check in checks})
        self.assertEqual({15368}, {check.get("integration_id") for check in checks})


if __name__ == "__main__":
    unittest.main()
