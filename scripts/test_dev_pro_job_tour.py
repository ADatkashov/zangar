import unittest
from unittest import mock

import dev_pro_job_tour as tour


def node(text):
    return {"text": text}


TABS = [node("Профиль"), node("Сегодня")]


class Walker:
    """A fake app: one screen at a time, moved by taps and Back."""

    PRO_OPTIONAL_ERRORS = (RuntimeError,)
    SCREENS = {
        "orders": ["Все\n2", "В работе\n14:00\nЗамена", "Принят\n10:00\nЗамена"],
        "working": ["Заказ №Z-1", "Цена и доп. работы\nСогласовано", "Нажать вместо свайпа"],
        "accepted": ["Заказ №Z-2", "Нажать вместо свайпа"],
        "ask-complete": ["Работа выполнена?", "Работа выполнена"],
        "ask-depart": ["Выезжаю?", "Выезжаю", "Отмена"],
        "review": ["Завершение работы", "Завершить заказ"],
        "price": ["Цена и доп. работы", "Открыть смету"],
        "estimate": ["Согласована", "Состав сметы"],
    }
    TAPS = {
        ("orders", "В работе\n14:00\nЗамена"): "working",
        ("orders", "Принят\n10:00\nЗамена"): "accepted",
        ("working", "Нажать вместо свайпа"): "ask-complete",
        ("accepted", "Нажать вместо свайпа"): "ask-depart",
        ("ask-complete", "Работа выполнена"): "review",
        ("working", "Цена и доп. работы\nСогласовано"): "price",
        ("price", "Открыть смету"): "estimate",
    }

    def __init__(self):
        self.screen, self.tapped, self.shots = "orders", [], []

    def nodes(self, package):
        tabs = TABS if self.screen == "orders" else []
        return tabs + [node(text) for text in self.SCREENS[self.screen]]

    def labelled(self, tree, labels):
        return next((n for n in tree if n["text"] in labels), None)

    def adb(self, *args):
        if "KEYCODE_BACK" in args:
            self.screen = "orders"

    def _tap_tab(self, package, labels, ready, description, seconds):
        self.screen = "orders"

    def _find_in_list(self, package, match, description):
        found = match(self.nodes(package))
        if found is None:
            raise RuntimeError(description)
        return found

    def _swipe_until_found(self, package, match, description, attempts):
        return self._find_in_list(package, match, description)

    def wait_for(self, package, match, description, seconds):
        return self._find_in_list(package, match, description)

    def pro_job_screen(self, tree):
        return next((n for n in tree if n["text"].startswith("Заказ №")), None)

    def tap(self, found):
        self.tapped.append(found["text"])
        self.screen = self.TAPS.get((self.screen, found["text"]), self.screen)

    def capture_png(self, path):
        self.shots.append(path)

    def redact_log_line(self, line):
        return line


def route(name):
    return next(r for r in tour.ROUTES if r.name == name)


class ProJobTourTest(unittest.TestCase):
    def setUp(self):
        patcher = mock.patch.object(tour.time, "sleep")
        patcher.start()
        self.addCleanup(patcher.stop)

    def run_routes(self, *names):
        walker = Walker()
        done = tour.run(walker, "pkg", str, routes=[route(n) for n in names])
        return walker, done

    def test_the_completion_review_is_opened_and_the_order_is_not_completed(self):
        walker, done = self.run_routes("completion-review")
        self.assertIn("completion-review", done)
        self.assertNotIn("Завершить заказ", walker.tapped)

    def test_a_confirmation_is_only_photographed(self):
        walker, done = self.run_routes("confirm-depart")
        self.assertIn("confirm-depart", done)
        self.assertNotIn("Выезжаю", walker.tapped)

    def test_an_estimate_is_named_by_the_customer_answer(self):
        _, done = self.run_routes("job-working")
        self.assertIn("estimate-approved", done)

    def test_a_missing_status_does_not_stop_the_others(self):
        _, done = self.run_routes("job-new", "job-accepted", "job-cancelled")
        self.assertEqual([n for n in done if n.startswith("job-")], ["job-accepted"])

    def test_no_route_taps_an_action_that_changes_data(self):
        tapped = set()
        for r in tour.ROUTES:
            for step in r.steps:
                labels = step if isinstance(step, tuple) else (step,)
                tapped.update(label for label in labels if not label.endswith("?"))
        for label in ("Принять заказ", "Выезжаю", "Я на месте", "Начать работу", "Завершить заказ", "Отправить клиенту",
                      "Отправить на согласование", "Сохранить позицию", "Сохранить", "Отправить запрос", "Отправить",
                      "Отказаться от заказа", "Отозвать", "Отозвать смету", "Добавить этап", "Позвонить клиенту"):
            self.assertNotIn(label, tapped)
        # «Позвонить» is the client screen's button, which asks first; the dialog's own button is never pressed.
        self.assertEqual(route("call-confirm").steps, (tour.CARD, "Позвонить"))
        # «Работа выполнена» only opens the review, and only inside the dialog that was awaited before it.
        self.assertEqual(route("completion-review").steps[1:], ("Работа выполнена?", "Работа выполнена"))

    def test_the_map_is_last_and_the_time_budget_ends_the_tour(self):
        self.assertEqual(tour.ROUTES[-1].name, "job-map")
        self.assertEqual(tour.run(Walker(), "pkg", str, budget=-1), [])


if __name__ == "__main__":
    unittest.main()
