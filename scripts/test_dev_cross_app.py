import pathlib
import re
import unittest
from unittest.mock import patch
from xml.etree import ElementTree

import dev_cross_app as chain


def node(label, y=0):
    return ElementTree.Element("node", {"content-desc": label, "bounds": f"[0,{y}][100,{y + 50}]"})


def labelled(tree, labels):
    return next((n for n in tree if set(n.get("content-desc", "").splitlines()) & labels), None)


class Device:
    """A scripted app: every tap moves to the next screen."""

    def __init__(self, *screens):
        self.screens, self.taps, self.shots, self.swipes = list(screens), [], [], 0

    def tap(self, target):
        self.taps.append(target.get("content-desc"))
        if len(self.screens) > 1:
            self.screens.pop(0)

    def adb(self, *args):
        self.swipes += 1
        if len(self.screens) > 1:
            self.screens.pop(0)

    def wait_for(self, package, predicate, description, seconds=None):
        found = predicate(self.screens[0])
        if found is None:
            raise RuntimeError(f"Timed out waiting for {description}")
        return found

    def ui(self):
        return {
            "nodes": lambda package: self.screens[0],
            "labelled": labelled,
            "containing": lambda tree, part: next((n for n in tree if part in n.get("content-desc", "")), None),
            "wait_for": self.wait_for,
            "tap": self.tap,
            "tap_at": lambda target, fx, fy: self.tap(target),
            "adb": self.adb,
            "_tap_tab": lambda *args: None,
            "_bounds_point": lambda bounds, fx, fy: (0, int(bounds.split("[")[1].split(",")[1].split("]")[0])),
            "BUSINESS_ORDERS_TAB": {"Orders"},
            "BUSINESS_ORDER_TITLES": ("Order №",),
        }


class CrossAppChainTest(unittest.TestCase):
    def setUp(self):
        sleeper = patch.object(chain.time, "sleep")
        sleeper.start()
        self.addCleanup(sleeper.stop)

    def test_order_number_is_required(self):
        self.assertEqual(chain.order_number("Z-100123"), "Z-100123")
        for bad in ("", None, "Z-1", "Z-100123; reboot"):
            with self.assertRaises(RuntimeError):
                chain.order_number(bad)

    def test_business_confirms_and_assigns_the_order(self):
        device = Device(
            [node("№ Z-100123")],
            [node("Order №Z-100123"), node("Confirm", 900)],
            [node("Accept order", 900)],
            [node("Assign executor", 900)],
            [node("Ерлан Омаров", 300)],
            [node("Assign specialist", 10), node("Assign specialist", 900)],
            [node("Replace specialist", 900)],
        )
        chain.business_dispatch(device.ui(), "app", "Z-100123", device.shots.append)
        self.assertEqual(device.taps, ["№ Z-100123", "Confirm", "Accept order", "Assign executor", "Ерлан Омаров", "Assign specialist"])
        self.assertEqual(device.shots[-1], "4-assigned")

    def test_business_accepts_a_new_order_and_assigns_it_from_the_queue(self):
        device = Device(
            [node("№ Z-100123")],
            [node("№Z-100123"), node("Accept", 900)],
            [node("№ Z-100123")],
            [node("Order №Z-100123"), node("Assign specialist", 900)],
            [node("Ерлан Омаров", 300)],
            [node("Assign specialist", 10), node("Assign specialist", 900)],
            [node("Replace specialist", 900)],
        )
        chain.business_dispatch(device.ui(), "app", "Z-100123", device.shots.append)
        self.assertEqual(device.taps, ["№ Z-100123", "Accept", "№ Z-100123", "Assign specialist", "Ерлан Омаров", "Assign specialist"])
        self.assertEqual(device.shots, ["1-order", "2-accepted", "3-picker", "4-assigned"])

    def test_an_assigned_order_is_not_assigned_again(self):
        device = Device([node("№ Z-100123")], [node("Order №Z-100123"), node("Replace specialist", 900)])
        chain.business_dispatch(device.ui(), "app", "Z-100123", device.shots.append)
        self.assertEqual(device.taps, ["№ Z-100123"])

    def test_client_finds_the_completed_order_below_the_fold(self):
        device = Device([node("Выполненные")], [node("№ Z-000001")], [node("№ Z-100123\nВыполнен")])
        chain.client_result(device.ui(), "app", "Z-100123", device.shots.append)
        self.assertEqual((device.swipes, device.shots), (1, ["completed"]))

    def test_business_cancels_a_new_order_after_accepting_it(self):
        device = Device(
            [node("№ Z-100123")],
            [node("№Z-100123"), node("Accept", 900)],
            [node("№ Z-100123")],
            [node("Order №Z-100123"), node("Cancel order", 900)],
            [node("Cancel this order?"), node("Cancel order", 900)],
            [node("Cancelled order")],
        )
        chain.business_cancel(device.ui(), "app", "Z-100123", device.shots.append)
        self.assertEqual(device.taps, ["№ Z-100123", "Accept", "№ Z-100123", "Cancel order", "Cancel order"])
        self.assertEqual(device.shots, ["1-before-cancel", "2-question", "3-cancelled"])

    def test_client_lists_the_cancelled_order(self):
        device = Device([node("Отменённые")], [node("№ Z-100123\nОтменён")])
        chain.client_cancelled(device.ui(), "app", "Z-100123", device.shots.append)
        self.assertEqual((device.taps, device.shots), (["Отменённые"], ["cancelled"]))

    def test_a_missing_order_fails_the_step(self):
        device = Device([node("№ Z-000001")])
        with self.assertRaisesRegex(RuntimeError, "the order"):
            chain.find_scrolling(device.ui(), "app", "Z-100123", "the order", swipes=2)


class ClientTabLabelTest(unittest.TestCase):
    def test_the_order_tabs_are_named_as_the_client_app_names_them(self):
        root = pathlib.Path(__file__).parent.parent / "apps/zangar_client/lib/orders"
        strings = "".join(path.read_text(encoding="utf-8") for path in root.rglob("*.dart"))
        for key, labels in (("orTabDone", chain.CLIENT_DONE_TAB), ("orTabCancelled", chain.CLIENT_CANCELLED_TAB)):
            russian = re.search(rf"'{key}': '([^']*)'", strings).group(1)  # the Russian table comes first
            self.assertIn(russian, labels, key)


if __name__ == "__main__":
    unittest.main()
