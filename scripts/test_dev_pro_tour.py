import unittest
from unittest import mock

import dev_pro_tour as tour


class Walker:
    PRO_OPTIONAL_ERRORS = (RuntimeError,)

    def __init__(self, missing=()):
        self.missing, self.tapped, self.shots, self.keys = set(missing), [], [], 0

    def nodes(self, package):
        return [tour.PROFILE, tour.HOME]

    def labelled(self, tree, labels):
        return next((label for label in labels if label in tree), None)

    def adb(self, *args):
        self.keys += "KEYCODE_BACK" in args

    def _tap_tab(self, package, labels, ready, description, seconds):
        pass

    def _find_in_list(self, package, match, description):
        label = description.split("«")[1].rstrip("»")
        if label in self.missing:
            raise RuntimeError(description)
        return label

    def tap(self, node):
        self.tapped.append(node)

    def capture_png(self, path):
        self.shots.append(path)

    def redact_log_line(self, line):
        return line


class ProTourTest(unittest.TestCase):
    def setUp(self):
        patcher = mock.patch.object(tour.time, "sleep")
        patcher.start()
        self.addCleanup(patcher.stop)

    def test_a_failed_route_does_not_stop_the_others(self):
        walker = Walker(missing={"Компания"})
        done = tour.run(walker, "pkg", str)
        self.assertNotIn("company", done)
        self.assertIn("specialization", done)
        self.assertEqual(walker.shots, done)

    def test_no_route_taps_an_action_that_changes_data(self):
        tapped = {label for _, _, labels in tour.ROUTES for label in labels}
        for label in ("Принять заказ", "Отправить", "Сохранить", "Удалить", "Добавить период", "Выйти из аккаунта"):
            self.assertNotIn(label, tapped)
        self.assertEqual(tour.ROUTES[-1][0], "sign-out-confirm")

    def test_the_time_budget_ends_the_tour(self):
        self.assertEqual(tour.run(Walker(), "pkg", str, budget=-1), [])


if __name__ == "__main__":
    unittest.main()
