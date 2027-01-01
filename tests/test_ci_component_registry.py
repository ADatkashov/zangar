"""The component registry names symbols in app code, so it is checked on every pull request, not only on design paths."""
import unittest
from pathlib import Path

import yaml

WORKFLOW = Path(__file__).resolve().parents[1] / ".github/workflows/architecture.yml"


class ComponentRegistryGateTest(unittest.TestCase):
    def test_every_pull_request_checks_the_component_registry(self):
        workflow = yaml.safe_load(WORKFLOW.read_text())
        trigger = workflow[True]["pull_request"]
        self.assertNotIn("paths", trigger or {})
        job = workflow["jobs"]["registry"]
        self.assertNotIn("if", job)
        steps = [s for s in job["steps"] if "design_components.py validate" in s.get("run", "")]
        self.assertEqual(1, len(steps))
        self.assertNotIn("if", steps[0])
        self.assertNotIn("continue-on-error", steps[0])


if __name__ == "__main__":
    unittest.main()
