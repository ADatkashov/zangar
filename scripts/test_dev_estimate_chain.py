import unittest
from unittest.mock import patch
from xml.etree import ElementTree

import dev_estimate_chain as estimate
from test_dev_cross_app import Device, labelled, node


def field(label):
    return ElementTree.Element("node", {"class": "android.widget.EditText", "content-desc": label})


def device_ui(device, typed):
    ui = device.ui()
    ui.update(
        enter=typed.append,
        hide_keyboard=lambda: None,
        pro_slide=lambda package, target: device.tap(target),
        pro_primary_action=lambda tree: labelled(tree, {"Я на месте"}),
        PRO_SLIDE_ALTERNATIVE={"Нажать вместо свайпа"},
        PRO_ACCEPT_LABEL={"Принять заказ"},
        PRO_CONFIRM_LABELS={"Подтвердить прибытие"},
    )
    return ui


class EstimateChainTest(unittest.TestCase):
    def setUp(self):
        sleeper = patch.object(estimate.time, "sleep")
        sleeper.start()
        self.addCleanup(sleeper.stop)

    def test_pro_arrives_and_sends_the_amount(self):
        arrive = [node("Заказ Z-100129"), node("Я на месте"), node("Нажать вместо свайпа")]
        device = Device(
            [node("№ Z-100129")],
            arrive,
            [node("Предложить цену")],
        )
        screens = [
            [node("Добавить позицию")],
            [field("title"), field("price")],
            [field("title"), field("price")],
            [node("Сохранить позицию")],
            [node("Отправить клиенту на согласование")],
            [node("Отправить клиенту на согласование")],
            [node("Заказ Z-100129"), node("Ожидание согласования")],
        ]
        typed = []
        device.screens += screens
        ui = device_ui(device, typed)
        ui["_bounds_point"] = lambda *args: (0, 0)
        estimate.pro_estimate(ui, "app", "Z-100129", device.shots.append)
        self.assertEqual(typed, [estimate.LINE_TITLE, estimate.AMOUNT])
        self.assertEqual(device.shots[-1], "4-waiting")

    def test_client_approves_the_amount(self):
        device = Device(
            [node("№ Z-100129")],
            [node("Согласовать смету")],
            [node("Подтвердить смету")],
            [node("Согласовано")],
        )
        estimate.client_approve(device_ui(device, []), "app", "Z-100129", device.shots.append)
        self.assertEqual(device.taps, ["№ Z-100129", "Согласовать смету", "Подтвердить смету"])

    def test_an_order_without_an_estimate_fails_the_client_step(self):
        device = Device([node("№ Z-100129")], [node("Заказ Z-100129")])
        with self.assertRaisesRegex(RuntimeError, "estimate of the order"):
            estimate.client_approve(device_ui(device, []), "app", "Z-100129", device.shots.append)


if __name__ == "__main__":
    unittest.main()
