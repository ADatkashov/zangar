import unittest

import dev_beauty_client
import dev_client_tour


class FakeTour:
    def __init__(self):
        self.opened, self.shots = [], []

    def tab(self, label):
        self.opened.append(label)

    def open(self, text):
        self.opened.append(text)

    def expect(self, text, name, gone=None):
        self.shots.append(name)

    def back(self):
        pass

    def step(self, name, action):
        action()


class BeautyTourTest(unittest.TestCase):
    def test_the_tour_reaches_the_free_times_and_never_books(self):
        tour = FakeTour()
        dev_beauty_client.beauty(tour)
        self.assertEqual(["beauty-catalog", "beauty-salon", "beauty-service", "beauty-times"], tour.shots)
        self.assertNotIn("Записаться", tour.opened)

    def test_the_tour_is_offered_by_the_client_sweep(self):
        self.assertIs(dev_beauty_client.beauty, dev_client_tour.PARTS["beauty"])


if __name__ == "__main__":
    unittest.main()
