import unittest

import dev_beauty_client
import dev_client_tour


class FakeTour:
    def __init__(self):
        self.opened, self.shots, self.tapped = [], [], []
        self.h, self.package = FakeScreen(self.tapped), "kz.zangar.client"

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


class FakeScreen:
    def __init__(self, tapped):
        self.tapped = tapped

    def nodes(self, package):
        return [{"content-desc": "[DEV demo] Salon"}, {"content-desc": "[DEV demo] Haircut\n60 min\n5 000 ₸"}]

    def tap(self, node):
        self.tapped.append(node["content-desc"])


class BeautyTourTest(unittest.TestCase):
    def test_the_tour_reaches_the_free_times_and_never_books(self):
        tour = FakeTour()
        dev_beauty_client.beauty(tour)
        self.assertEqual(["beauty-catalog", "beauty-salon", "beauty-service", "beauty-times"], tour.shots)
        self.assertNotIn("Записаться", tour.opened)
        self.assertEqual(["[DEV demo] Haircut\n60 min\n5 000 ₸"], tour.tapped)

    def test_the_tour_is_offered_by_the_client_sweep(self):
        self.assertIs(dev_beauty_client.beauty, dev_client_tour.PARTS["beauty"])


if __name__ == "__main__":
    unittest.main()
