import unittest

import dev_pro_finish as finish


class FinishCaptureTest(unittest.TestCase):
    def test_fields_are_the_text_fields_in_order(self):
        tree = [{"class": "android.view.View"}, {"class": "android.widget.EditText", "text": "a"},
                {"class": "android.widget.EditText", "text": "b"}]
        self.assertEqual([node["text"] for node in finish.fields(tree)], ["a", "b"])

    def test_the_step_belongs_to_the_specialist(self):
        self.assertEqual(finish.STEPS["pro-finish"][0], "pro")


if __name__ == "__main__":
    unittest.main()
