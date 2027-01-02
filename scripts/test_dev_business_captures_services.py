import contextlib
import pathlib
import re
import unittest
from unittest.mock import patch
from xml.etree import ElementTree

import dev_business_captures_services as services

HERE = pathlib.Path(__file__).parent


def node(label="", y=0, **attributes):
    return ElementTree.Element("node", {"content-desc": label, "bounds": f"[0,{y}][100,{y + 50}]", **attributes})


def field(y, text=""):
    return node(y=y, text=text, **{"class": "android.widget.EditText"})


def labelled(tree, labels):
    return next((n for n in tree if set(n.get("content-desc", "").splitlines()) & labels), None)


UI = {"labelled": labelled}


class MatcherTest(unittest.TestCase):
    def test_wizard_step_in_every_language(self):
        self.assertEqual(services.wizard_step([node("Step 2 of 5, Details")]), 2)
        self.assertEqual(services.wizard_step([node("Шаг 5 из 5, Проверка")]), 5)
        self.assertEqual(services.wizard_step([node("3-қадам, 5-тен, Баға")]), 3)
        self.assertIsNone(services.wizard_step([node("Services")]))

    def test_first_card_skips_what_is_above_the_search_field_and_the_next_button(self):
        tree = [node("Back", 0, clickable="true"), field(100), node("Next", 900, clickable="true"), node("Plumbing", 200, clickable="true")]
        self.assertEqual(services.first_card(UI, tree).get("content-desc"), "Plumbing")

    def test_first_card_works_without_a_search_field(self):
        tree = [node("Back", 0, clickable="true"), node("Next", 900, clickable="true"), node("Plumbing", 200, clickable="true")]
        self.assertEqual(services.first_card(UI, tree).get("content-desc"), "Plumbing")
        self.assertIsNone(services.first_card(UI, [node("Back", 0, clickable="true"), node("Next", 900, clickable="true")]))

    def test_field_under_its_caption(self):
        tree = [field(0), node("Description", 100), field(300), field(160)]
        self.assertEqual(services.field_under(UI, tree, {"Description"}).get("bounds"), "[0,160][100,210]")
        self.assertIsNone(services.field_under(UI, tree, {"Name"}))

    def test_service_row_prefers_the_fixture_offer(self):
        tree = [node("Tap\nfrom 1 000 ₸", clickable="true"), node("Tap · DEV\nfrom 2 000 ₸", clickable="true")]
        self.assertIn("· DEV", services.service_row(UI, tree).get("content-desc"))
        self.assertIsNone(services.service_row(UI, [node("Add a service", clickable="true")]))


class Device:
    """A fake emulator: BACK pops one screen of a stack whose bottom is the tab root."""

    def __init__(self, *stack):
        self.stack, self.backs, self.shots, self.taps = list(stack), 0, [], []

    def adb(self, *args):
        if args[-1] == "KEYCODE_BACK":
            self.backs += 1
            self.stack.pop()

    @contextlib.contextmanager
    def optional_step(self, package, step, failure_shot):
        with contextlib.suppress(RuntimeError):
            yield

    def ui(self):
        return {
            "labelled": labelled,
            "nodes": lambda package: self.stack[-1],
            "adb": self.adb,
            "BUSINESS_PROFILE": {"Business"},
            "_optional_step": self.optional_step,
            "capture_png": self.shots.append,
        }


class FlowTest(unittest.TestCase):
    def setUp(self):
        sleeper = patch.object(services.time, "sleep")
        sleeper.start()
        self.addCleanup(sleeper.stop)

    def test_back_stops_at_the_tab_bar(self):
        device = Device([node("Business")], [node("Services")], [node("Service")])
        services._to_tabs(device.ui(), "app")
        self.assertEqual(device.backs, 2)

    def test_a_failed_step_returns_to_the_tabs_and_the_next_one_still_runs(self):
        def fails(ui, package):
            device.stack.append([node("Service")])
            raise RuntimeError("no such screen")

        device = Device([node("Business")])
        with patch.object(services, "STEPS", (("broken", fails), ("fine", lambda ui, package: None))):
            services.capture(device.ui(), "app", str)
        self.assertEqual((device.backs, device.shots), (1, ["fine"]))

    def test_the_wizard_advances_only_by_next(self):
        screens = {step: [node(f"Step {step} of 5"), node("Next", 900)] for step in range(1, 5)}
        screens[5] = [node("Step 5 of 5"), node("Publish", 900)]
        current = [4]
        taps = []

        def tap(target):
            taps.append(target.get("content-desc"))
            current[0] += 1

        ui = {
            "labelled": labelled,
            "nodes": lambda package: screens[current[0]],
            "wait_for": lambda package, match, description, seconds=0: match(screens[current[0]]),
            "tap": tap,
            "adb": lambda *args: None,
        }
        services._reach_wizard_step(ui, "app", 5)
        self.assertEqual(taps, ["Next"])

    def test_nothing_that_writes_is_ever_a_target(self):
        source = (HERE / "dev_business_captures_services.py").read_text(encoding="utf-8")
        for label in ('"Publish"', '"Activate service"', '"Archive"', '"Move to archive"'):
            self.assertNotIn("{" + label, source)
        self.assertNotIn("Save changes", [label for labels in (services.NEXT, services.DEACTIVATE) for label in labels])

    def test_the_caller_namespace_provides_every_helper(self):
        source = (HERE / "dev_business_captures_services.py").read_text(encoding="utf-8")
        caller = (HERE / "dev-login-capture.py").read_text(encoding="utf-8")
        for name in set(re.findall(r'ui\["(\w+)"\]', source)):
            self.assertRegex(caller, rf"(?m)^(def {name}\(|{name} =)")


if __name__ == "__main__":
    unittest.main()
