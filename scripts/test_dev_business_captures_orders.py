import runpy
import unittest
from pathlib import Path
from unittest.mock import patch
from xml.etree import ElementTree

import dev_business_captures_orders as orders

script = runpy.run_path(str(Path(__file__).with_name("dev-login-capture.py")))
UI = script["wait_for"].__globals__
L10N = Path(__file__).resolve().parents[1] / "apps/zangar_business/lib/ui/localization"

# Buttons that change data on DEV: the tour must never press one.
FORBIDDEN = {"Accept and assign", "Decline request", "Replace specialist", "Move", "Send", "Accept without a master"}
TABS = [("Today", "today"), ("Orders", "orders"), ("Business", "business")]
ROW = "Z-100001\n14:00\nFaucet"


def queue(target):
    pills = ["All 3", "New 1", "Waiting 1", "In progress 1", "Completed", "Cancelled"]
    return [(label, "orders/" + label.split(" ")[0]) for label in pills] + target


# Screen name -> its nodes as (description, the screen a tap opens or None).
APP = {
    "today": [],
    "orders": queue([]),
    "orders/New": queue([(ROW, "decision")]),
    "orders/Waiting": queue([(ROW, None), ("Assigned", "assigned")]),
    "orders/In": queue([(ROW, "working"), ("In progress", "working")]),
    "orders/Completed": queue([]),
    "orders/Cancelled": queue([(ROW, None), ("Cancelled", "cancelled")]),
    "decision": [("Accept", "accept-sheet"), ("Decline", "decline")],
    "accept-sheet": [("Accept and assign", "sent"), ("Accept without a master", "sent")],
    "decline": [("Specify the decline reason", None), ("Decline request", "sent")],
    "assigned": [("Change specialist", "picker"), ("Reschedule", "reschedule")],
    "picker": [("Replace specialist", "sent")],
    "reschedule": [("New date", None), ("Move", "sent")],
    "working": [("Complete order", "completion"), ("Extra tap\nWaiting for the customer\n5 000 ₸", "estimate")],
    "estimate": [("Estimate history", None)],
    "completion": [("Check the result", None), ("Photo report\nNo photos", "photos"), ("Complete order", "sent")],
    "photos": [("Before work", None)],
    "cancelled": [("№Z-100001", None)],
    "business": [("Disputes\n1 open", "disputes")],
    "disputes": [("№Z-100001 · Faucet\nOpen", "dispute")],
    "dispute": [("Dispute №Z-100001", None)],
}
TAB_ROOTS = ("today", "orders", "business")


class App:
    """A scripted Business app behind adb: taps follow APP, BACK returns, the tab bar shows on tab screens only."""

    def __init__(self, screens=APP):
        self.screens, self.stack, self.shots, self.tapped, self.clock = screens, ["today"], [], [], 0.0

    def items(self):
        current = self.stack[-1]
        tabs = TABS if current.split("/")[0] in TAB_ROOTS else []
        return self.screens[current] + tabs

    def nodes(self, package):
        return [
            ElementTree.Element("node", {"content-desc": label, "bounds": f"[0,{i * 100}][100,{i * 100 + 50}]"})
            for i, (label, _) in enumerate(self.items())
        ]

    def adb(self, *args, **kwargs):
        if args[:3] == ("shell", "input", "keyevent"):
            if len(self.stack) == 1:
                raise AssertionError("BACK on a tab would leave the app")
            self.stack.pop()
        elif args[:3] == ("shell", "input", "tap"):
            self.tap(int(args[4]) // 100)
        return b""

    def tap(self, index):
        label, target = self.items()[index]
        self.tapped.append((self.stack[-1], label))
        if (label, target) in TABS:
            self.stack = [target]
        elif target and target.startswith("orders/"):
            self.stack[-1] = target
        elif target:
            self.stack.append(target)

    def sleep(self, seconds):
        self.clock += seconds

    def run(self):
        patches = {
            "nodes": self.nodes,
            "adb": self.adb,
            "capture_png": lambda path: self.shots.append(path.name),
            "label_dump": lambda package: None,
            "dismiss_notification_permission": lambda: False,
        }
        with patch.dict(UI, patches), patch("time.sleep", self.sleep), patch("time.monotonic", lambda: self.clock):
            orders.capture(UI, "kz.zangar.business", lambda name: Path(name + ".png"))


class OrderCapturesTest(unittest.TestCase):
    def test_every_screen_is_captured_and_nothing_is_sent(self):
        app = App()
        app.run()
        self.assertEqual(app.shots, [name + ".png" for name, _ in orders.STEPS])
        pressed = {(screen, label) for screen, label in app.tapped if label in FORBIDDEN}
        self.assertEqual(pressed, set())
        self.assertNotIn("sent", app.stack)
        self.assertNotIn(("completion", "Complete order"), app.tapped)

    def test_a_missing_state_costs_only_its_own_screenshot(self):
        app = App({**APP, "orders/New": queue([])})
        app.run()
        failed = ["order-new", "order-accept-sheet", "order-decline-sheet"]
        expected = [name + ("-failure" if name in failed else "") + ".png" for name, _ in orders.STEPS]
        self.assertEqual(app.shots, expected)

    def test_a_filter_pill_is_not_mistaken_for_a_row_tag(self):
        tree = App({**APP, "today": queue([("In progress", None)])}).nodes("p")
        self.assertEqual(orders._filter_pill(tree, orders.FILTER_IN_WORK).get("content-desc"), "In progress 1")
        self.assertEqual(UI["labelled"](tree, orders.TAG_IN_PROGRESS).get("content-desc"), "In progress")

    def test_labels_are_the_apps_own_strings(self):
        source = "".join(path.read_text(encoding="utf-8") for path in L10N.glob("*.dart"))
        groups = [value for name, value in vars(orders).items() if name.isupper() and isinstance(value, set)]
        missing = sorted(label for group in groups for label in group if f"'{label}'" not in source)
        self.assertEqual(missing, [])


if __name__ == "__main__":
    unittest.main()
