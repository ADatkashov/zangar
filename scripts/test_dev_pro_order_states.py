import unittest

import dev_cross_app
import dev_pro_order_states as states


class ProOrderStatesTest(unittest.TestCase):
    def test_every_screen_has_its_own_name_and_a_valid_order_number(self):
        names = [name for name, _, _ in states.SCREENS]
        self.assertEqual(len(names), len(set(names)))
        for _, number, _ in states.SCREENS:
            self.assertEqual(dev_cross_app.order_number(number), number)

    def test_the_search_field_is_not_the_card(self):
        field = {"class": "android.widget.EditText", "text": "Z-100042"}
        card = {"class": "android.view.View", "content-desc": "Отменён\nЗаказ · №Z-100042"}
        self.assertIs(states.card("Z-100042")([field, card]), card)
        self.assertIsNone(states.card("Z-100042")([field]))

    def test_the_picker_add_button_is_found_by_its_count(self):
        add = {"class": "android.widget.Button", "text": "Add (1)"}
        self.assertIs(states.add_button([{"text": "Add photos"}, add]), add)


if __name__ == "__main__":
    unittest.main()
