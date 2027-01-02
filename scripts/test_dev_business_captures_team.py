import contextlib
import pathlib
import unittest
from unittest.mock import patch
from xml.etree import ElementTree

import dev_business_captures_team as team

LIB = pathlib.Path(__file__).resolve().parents[1] / "apps" / "zangar_business" / "lib" / "ui"


def node(label):
    return ElementTree.Element("node", {"content-desc": label})


def labelled(tree, labels):
    return next((n for n in tree if set(n.get("content-desc", "").splitlines()) & labels), None)


class Device:
    """A scripted app: the tab root, and a screen behind every control that may be opened."""

    ROOT = ["Business", "Name or specialty", "Inactive", "Ерлан Омаров\nPlumber\nAvailable", "Add employee", "Company members"]
    PROFILE = ["Specialist", "Edit profile", "Specialist orders", "Reviews", "Connect to ZANGAR Pro", "Deactivate"]
    OPENS = {
        "Add employee": ["New specialist"],
        "Ерлан Омаров\nPlumber\nAvailable": PROFILE,
        "Edit profile": ["Save changes"],
        "Specialist orders": ["All", "15:00\nPlumbing\nToday\nAssigned"],
        "Reviews": ["No reviews yet"],
        "Connect to ZANGAR Pro": ["Refresh status"],
        "Deactivate": ["Deactivate this specialist?"],
        "Company members": ["Ерлан\nSpecialist\nJoined 01.02.2027 · ID 1a2b3c4d"],
    }

    def __init__(self, root=None, opens=None):
        self.opens = {**self.OPENS, **(opens or {})}
        self.stack = [root or self.ROOT]
        self.taps, self.shots, self.failed = [], [], []

    def nodes(self, package):
        return [node(label) for label in self.stack[-1]]

    def tap(self, target):
        label = target.get("content-desc")
        self.taps.append(label)
        self.stack.append(self.opens[label])

    def adb(self, *args):
        if args[-1] == "KEYCODE_BACK" and len(self.stack) > 1:
            self.stack.pop()

    def find(self, package, match, description, seconds=None):
        found = match(self.nodes(package))
        if found is None:
            raise RuntimeError(f"Timed out waiting for {description}")
        return found

    @contextlib.contextmanager
    def optional_step(self, package, name, failure_shot):
        try:
            yield
        except RuntimeError:
            self.failed.append(name)
            del self.stack[1:]

    def ui(self):
        return {
            "nodes": self.nodes,
            "labelled": labelled,
            "containing": lambda tree, part: next((n for n in tree if part in n.get("content-desc", "")), None),
            "wait_for": self.find,
            "_find_in_list": self.find,
            "_tap_tab": lambda package, labels, ready, description: self.find(package, ready, description),
            "tap": self.tap,
            "adb": self.adb,
            "capture_png": self.shots.append,
            "_optional_step": self.optional_step,
            "BUSINESS_PROFILE": {"Business"},
        }


class TeamCapturesTest(unittest.TestCase):
    def setUp(self):
        sleeper = patch.object(team.time, "sleep")
        sleeper.start()
        self.addCleanup(sleeper.stop)

    def run_capture(self, device):
        with patch("builtins.print"):
            team.capture(device.ui(), "pkg", lambda name: name)
        return device

    def test_captures_what_the_dev_team_can_show(self):
        device = self.run_capture(Device())
        self.assertEqual(
            device.shots,
            ["employee-add", "employee-edit", "employee-orders", "employee-reviews", "employee-pro-link",
             "employee-deactivate", "company-members"],
        )
        self.assertEqual(device.failed, [])
        self.assertEqual(len(device.stack), 1)

    def test_never_presses_a_control_that_changes_data(self):
        device = self.run_capture(Device())
        self.assertFalse(set(device.taps) & (team.SAVE_BUTTON | team.INVITE_READY))
        self.assertEqual(device.taps.count("Deactivate"), 1)  # opens the sheet; the sheet is left with BACK
        self.assertEqual(device.taps.count("Add employee"), 1)

    def test_captures_the_activation_and_invitation_states_when_present(self):
        inactive, invited = "Old\nPlumber\nInactive", "New\nInvitation sent"
        device = self.run_capture(Device(
            root=Device.ROOT + [inactive, invited],
            opens={
                inactive: ["Specialist", "Activate specialist"],
                "Activate specialist": ["Activate this specialist?"],
                invited: ["Specialist", "Invitation\nInvitation sent"],
                "Invitation\nInvitation sent": ["Send again"],
            },
        ))
        self.assertIn("employee-activate", device.shots)
        self.assertIn("employee-invite-pending", device.shots)
        self.assertNotIn("employee-invite-expired", device.shots)
        self.assertNotIn("Send again", device.taps)
        self.assertNotIn("Inactive", device.taps)  # the filter chip is not a specialist

    def test_a_failed_step_does_not_stop_the_next_ones(self):
        device = self.run_capture(Device(opens={"Specialist orders": []}))
        self.assertEqual(device.failed, ["employee-orders"])
        self.assertIn("company-members", device.shots)

    def test_the_filter_chip_is_not_a_loaded_list(self):
        self.assertIsNone(team._loaded(Device().ui(), [node("All")], team.ORDERS_EMPTY, team.ORDER_ROW))
        self.assertIsNone(team._loaded(Device().ui(), [node("0 reviews")], team.REVIEWS_EMPTY, team.REVIEW_ROW))

    def test_a_review_row_is_a_loaded_list(self):
        for label in ("5 из 5 · Сантехника\nХорошо", "5-тен 4 · Сантехника", "3 of 5 · Plumbing"):
            self.assertIsNotNone(team._loaded(Device().ui(), [node(label)], team.REVIEWS_EMPTY, team.REVIEW_ROW), label)

    def test_labels_match_the_app_localization(self):
        sources = "".join(path.read_text(encoding="utf-8") for path in LIB.rglob("*.dart"))
        for name, labels in vars(team).items():
            if name.isupper() and isinstance(labels, set):
                for label in labels:
                    self.assertIn(f"'{label}'", sources, name)


if __name__ == "__main__":
    unittest.main()
