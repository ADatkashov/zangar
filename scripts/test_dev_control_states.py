import unittest
from pathlib import Path

import dev_control_states
import dev_control_tour

ROOT = Path(__file__).resolve().parents[1]
CONFIRMING = {"Save", "Block", "Confirm", "Approve", "Reject", "Delete", "Deactivate", "Issue the decision", "Publish"}


class ControlStatesTest(unittest.TestCase):
    def test_the_step_is_offered_by_the_workflow_for_control_only(self):
        workflow = (ROOT / ".github/workflows/dev-app-login-capture.yml").read_text(encoding="utf-8")
        options = next(line for line in workflow.splitlines() if "options: [none, business-dispatch" in line)
        self.assertIn("control-states", options)
        self.assertEqual(dev_control_states.STEPS["control-states"][0], "control")

    def test_no_route_presses_a_confirming_button(self):
        for route in dev_control_states.ROUTES + dev_control_states.WIDE_ROUTES:
            self.assertFalse(CONFIRMING & {step for step in route.steps + route.tabs if isinstance(step, str)}, route.name)

    def test_routes_are_new_and_uniquely_named(self):
        names = [route.name for route in dev_control_states.ROUTES + dev_control_states.WIDE_ROUTES]
        self.assertEqual(len(names), len(set(names)))
        self.assertFalse(set(names) & {route.name for route in dev_control_tour.ROUTES})


if __name__ == "__main__":
    unittest.main()
