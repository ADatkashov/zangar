import unittest
from unittest.mock import patch

import dev_dispute_chain as dispute
from test_dev_cross_app import Device, labelled, node
from test_dev_estimate_chain import field


def device_ui(device, typed):
    ui = device.ui()
    ui.update(
        enter=typed.append,
        hide_keyboard=lambda: None,
        CONTROL_MORE={"More"},
        _swipe_drawer_until=lambda package, match, description: node("Disputes & support"),
        _bounds_point=lambda *args: (0, 0),
    )
    return ui


def screens(action, typed_fields):
    return [
        [node("More")],
        [node("№Z-100140 · price")],
        [node("№Z-100140")],
        [node(action)],
        *[[field("explanation"), field("amount")]] * typed_fields,
        [node("Issue the decision")],
        [node("Confirm")],
        [node("DEV-UI-check")],
    ]


class DisputeChainTest(unittest.TestCase):
    def setUp(self):
        sleeper = patch.object(dispute.time, "sleep")
        sleeper.start()
        self.addCleanup(sleeper.stop)

    def run_step(self, step, action, fields):
        typed = []
        device = Device(*screens(action, fields))
        step(device_ui(device, typed), "app", "Z-100140", device.shots.append)
        self.assertEqual(device.shots, ["1-dispute", "2-decision", "3-confirm", "4-decided"])
        return typed, device.taps

    def test_complete_types_the_explanation_and_the_amount(self):
        typed, taps = self.run_step(dispute.control_dispute_complete, "Complete with an amount", 2)
        self.assertEqual(typed, [dispute.EXPLANATION, dispute.AMOUNT])
        self.assertEqual(taps[-2:], ["Issue the decision", "Confirm"])

    def test_cancel_types_no_amount(self):
        typed, taps = self.run_step(dispute.control_dispute_cancel, "Cancel the order", 1)
        self.assertEqual(typed, [dispute.EXPLANATION])
        self.assertIn("Cancel the order", taps)


if __name__ == "__main__":
    unittest.main()
