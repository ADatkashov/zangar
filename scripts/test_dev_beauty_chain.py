import unittest
from unittest.mock import patch
from xml.etree import ElementTree

import dev_beauty_chain as beauty
from test_dev_cross_app import Device, node


def field():
    return ElementTree.Element("node", {"class": "android.widget.EditText", "content-desc": "Client name", "bounds": "[0,0][100,50]"})


class BeautyChainTest(unittest.TestCase):
    def setUp(self):
        sleeper = patch.object(beauty.time, "sleep")
        sleeper.start()
        self.addCleanup(sleeper.stop)
        self.typed = []

    def ui(self, device):
        return {**device.ui(), "enter": self.typed.append, "hide_keyboard": lambda: None,
                "editable": lambda tree: next((n for n in tree if n.get("class") == "android.widget.EditText"), None)}

    def test_salon_books_a_walk_in_and_reads_its_number(self):
        device = Device(
            [node("Beauty")],
            [node("Add a visit")],
            [node("[DEV demo] Haircut · 5 000")],
            [node("Any available")],
            [node("[DEV demo] Ерлан")],
            [node("19:15")],
            [field()],
            [node("Save the visit")],
            [node("Bookings", 900), node("BK-100007\\nAssigned\\nQA1 · 19:15")],
        )
        beauty.salon_walk_in(self.ui(device), "app", None, device.shots.append, client="QA1")
        self.assertEqual((self.typed, device.shots), (["QA1"], ["1-walk-in", "2-booked"]))

    def test_specialist_accepts_starts_and_completes_the_visit(self):
        device = Device(
            [node("Красота")],
            [node("#BK-100007")],
            [node("Принять запись")],
            [node("Начать услугу")],
            [node("Завершить услугу")],
            [node("Завершить услугу?"), node("Завершить услугу", 900)],
            [node("Визит завершён.")],
        )
        beauty.specialist_performs(self.ui(device), "app", "BK-100007", device.shots.append)
        self.assertEqual(device.taps, ["Красота", "#BK-100007", "Принять запись", "Начать услугу", "Завершить услугу",
                                       "Завершить услугу"])

    def test_salon_finds_the_completed_visit(self):
        device = Device([node("Beauty")], [node("Closed")], [node("BK-100007\\nCompleted")])
        beauty.salon_result(self.ui(device), "app", "BK-100007", device.shots.append)
        self.assertEqual(device.shots, ["completed"])


if __name__ == "__main__":
    unittest.main()
