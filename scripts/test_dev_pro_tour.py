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

    def wait_for(self, package, match, description, seconds):
        return self._find_in_list(package, match, description)

    def capture_png(self, path):
        self.shots.append(path)

    def redact_log_line(self, line):
        return line


class ProTourTest(unittest.TestCase):
    def setUp(self):
        # print is silenced: a fake «skipped» line in the CI log reads like a real capture failure.
        for patcher in (mock.patch.object(tour.time, "sleep"), mock.patch("builtins.print")):
            patcher.start()
            self.addCleanup(patcher.stop)

    def test_a_failed_route_does_not_stop_the_others(self):
        walker = Walker(missing={"Компания"})
        done = tour.run(walker, "pkg", str)
        self.assertNotIn("company", done)
        self.assertIn("specialization", done)
        self.assertEqual(walker.shots, done)

    def test_no_route_taps_an_action_that_changes_data(self):
        tapped = {step for _, _, steps in tour.ROUTES for step in steps}
        for label in ("Принять заказ", "Отправить", "Сохранить", "Удалить", "Добавить период", "Стать доступным",
                      "Отметить прочитанными", "Выйти из аккаунта"):
            self.assertNotIn(label, tapped)
        # «Выйти» only opens the confirmation (which has a button of the same name): nothing is tapped after it.
        signing_out = [steps for _, _, steps in tour.ROUTES if "Выйти" in steps]
        self.assertEqual(signing_out, [("Настройки", "Выйти")])

    def test_the_availability_switch_is_never_the_target(self):
        switch = {"content-desc": "На линии", "checkable": "true"}
        word = {"content-desc": "На линии", "checkable": "false"}
        merged = {"content-desc": "На линии\nДоступен для новых заказов"}
        self.assertIs(tour.availability_word([switch, merged, word]), word)
        self.assertIsNone(tour.availability_word([switch, merged]))

    def test_data_rows_are_found_by_their_own_line(self):
        review = {"content-desc": "Оценка 5 из 5\nзангар\nБез комментария"}
        others = [{"content-desc": "Оценка 4,9 из 5"}, {"content-desc": "Оценка 5 из 5, отзывов: 3"}]
        self.assertIs(tour.REVIEW_ROW([*others, review]), review)
        dispute = {"content-desc": "№Z-1 · Замена\nОткрыт · Качество работы"}
        self.assertIs(tour.DISPUTE_ROW([{"content-desc": "Открыт спор"}, dispute]), dispute)
        request = {"content-desc": "Вопрос\nЕсть ответ · 2 янв"}
        self.assertIs(tour.SUPPORT_ROW([dispute, request]), request)

    def test_the_time_budget_ends_the_tour(self):
        self.assertEqual(tour.run(Walker(), "pkg", str, budget=-1), [])


if __name__ == "__main__":
    unittest.main()
