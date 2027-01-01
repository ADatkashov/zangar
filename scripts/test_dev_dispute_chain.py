import unittest
from unittest.mock import patch
from xml.etree import ElementTree

import dev_dispute_chain as dispute
from test_dev_cross_app import Device, labelled, node


def field(label, y):
    return ElementTree.Element("node", {"class": "android.widget.EditText", "content-desc": label, "bounds": f"[0,{y}][100,{y + 50}]"})


def device_ui(device, typed):
    ui = device.ui()
    ui.update(
        enter=typed.append,
        hide_keyboard=lambda: None,
        CONTROL_MORE={"More"},
        _swipe_drawer_until=lambda package, match, description: node("Disputes & support"),
        _bounds_point=lambda bounds, fx, fy: (0, int(bounds.split(",")[1].split("]")[0]) if bounds else 0),
    )
    return ui


def form(amount):
    # The composer above the form must not receive the decision's text.
    fields = [field("composer", 100), field("explanation", 260)] + ([field("amount", 400)] if amount else [])
    return [*fields, node("Issue the decision", 500)]


def screens(action, amount):
    return [
        [node("More")],
        [node("№Z-100140 · price")],
        [node("№Z-100140")],
        [node(action)],
        *[form(amount)] * (3 if amount else 2),  # a tap on each field, then on the button
        [node("Confirm")],
        [node("DEV-UI-check")],
    ]


class DisputeChainTest(unittest.TestCase):
    def setUp(self):
        sleeper = patch.object(dispute.time, "sleep")
        sleeper.start()
        self.addCleanup(sleeper.stop)

    def run_step(self, step, action, amount):
        typed = []
        device = Device(*screens(action, amount))
        step(device_ui(device, typed), "app", "Z-100140", device.shots.append)
        self.assertEqual(device.shots, ["1-dispute", "2-decision", "3-confirm", "4-decided"])
        return typed, device.taps

    def test_client_opens_a_dispute_and_reads_the_thread(self):
        typed = []
        device = Device(
            [node("№ Z-100160")],
            [node("Связаться с мастером")],
            [node("Открыть спор\nНе согласны с суммой или работой")],
            [field("description", 100)],
            [node("Отправить спор")],
            [node("Открыть переписку")],
            [node("DEV-UI-check")],
        )
        ui = device_ui(device, typed)
        ui["containing"] = lambda tree, part: next((n for n in tree if part in n.get("content-desc", "")), None)
        dispute.client_dispute(ui, "app", "Z-100160", device.shots.append)
        self.assertEqual(device.shots, ["1-form", "2-opened", "3-thread"])
        self.assertEqual(typed, [dispute.EXPLANATION])

    def test_a_dispute_opened_earlier_is_only_read(self):
        typed = []
        device = Device(
            [node("№ Z-100160")],
            [node("Открыть переписку")],
            [node("DEV-UI-check")],
        )
        ui = device_ui(device, typed)
        ui["containing"] = lambda tree, part: next((n for n in tree if part in n.get("content-desc", "")), None)
        dispute.client_dispute(ui, "app", "Z-100160", device.shots.append)
        self.assertEqual(device.shots, ["2-opened", "3-thread"])
        self.assertEqual(typed, [])

    def test_complete_types_the_explanation_and_the_amount(self):
        typed, taps = self.run_step(dispute.control_dispute_complete, "Complete with an amount", True)
        self.assertEqual(typed, [dispute.EXPLANATION, dispute.AMOUNT])
        self.assertEqual([t for t in taps if t in ("composer", "explanation", "amount")], ["explanation", "amount"])
        self.assertEqual(taps[-2:], ["Issue the decision", "Confirm"])

    def test_cancel_types_no_amount(self):
        typed, taps = self.run_step(dispute.control_dispute_cancel, "Cancel the order", False)
        self.assertEqual(typed, [dispute.EXPLANATION])
        self.assertIn("Cancel the order", taps)
        self.assertIn("explanation", taps)
        self.assertNotIn("composer", taps)


if __name__ == "__main__":
    unittest.main()
