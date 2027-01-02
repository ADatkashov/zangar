import unittest
from pathlib import Path
from unittest.mock import patch

import dev_control_tour as tour


class ControlTourTest(unittest.TestCase):
    def test_a_label_is_a_whole_line_and_a_row_is_a_pattern(self):
        tree = [{"content-desc": "Orders today"}, {"content-desc": "DEV smoke\nOrders: 5 · Services: 1"}, {"text": "Orders"}]
        self.assertIs(tour.find(tree, "Orders"), tree[2])
        self.assertIs(tour.find(tree, tour.row(r"Orders: \d+")), tree[1])
        self.assertIsNone(tour.find(tree, "Payment"))

    def test_every_route_names_a_section_of_the_app_and_a_unique_screenshot(self):
        host = Path(__file__).with_name("dev-login-capture.py").read_text(encoding="utf-8")
        for route in tour.ROUTES:
            if route.section != "orders":
                self.assertIn(f'("{route.section}", ', host)
        names = [route.name for route in tour.ROUTES]
        self.assertEqual(len(names), len(set(names)))

    def test_home_starts_the_app_again_when_a_back_closed_it(self):
        calls = []

        class Host:
            CONTROL_MORE = {"More"}

            def __init__(self):
                self.trees = [[], [{"text": "Back"}, {"text": "More"}], [{"text": "More"}]]

            def nodes(self, _package):
                return self.trees.pop(0)

            def labelled(self, tree, labels):
                return next((node for node in tree if node["text"] in labels), None)

            def adb(self, *args):
                calls.append(args)

        instance = tour.Tour.__new__(tour.Tour)
        instance.h, instance.package = Host(), "app"
        with patch.object(tour.time, "sleep"):
            instance.home()
        self.assertIn("monkey", calls[0])
        self.assertIn("KEYCODE_BACK", calls[1])  # the card's own «More» chip is not the bottom bar


if __name__ == "__main__":
    unittest.main()
