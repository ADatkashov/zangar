import datetime as dt
import unittest

import dev_pro_time_off


class TargetDayTests(unittest.TestCase):
    def test_next_month_of_the_same_year_is_titled_without_the_year(self):
        self.assertEqual(dev_pro_time_off.target(dt.datetime(2027, 1, 31)), ("15 февраля 2027", "15 февраля"))

    def test_december_rolls_into_the_next_year(self):
        self.assertEqual(dev_pro_time_off.target(dt.datetime(2027, 12, 1)), ("15 января 2028", "15 января 2028"))


if __name__ == "__main__":
    unittest.main()
