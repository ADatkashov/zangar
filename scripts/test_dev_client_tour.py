import unittest
from pathlib import Path
from unittest import mock

import dev_client_photo
import dev_client_tour


class FakeUi:
    """Every screen shows every label except those listed in [missing]."""

    def __init__(self, missing=()):
        self.missing, self.shots, self.keys, self.last = set(missing), [], [], ""

    def nodes(self, _package):
        return [{"text": "Z-100001", "content-desc": ""}]

    def enable_screen_lock(self):
        pass

    def label_dump(self, _package):
        pass

    def tightest(self, _tree, text):
        return None if text in self.missing else {"text": text}

    def containing(self, _tree, text):
        # The history screen is left once one of its entries was tapped.
        if text == "История заказа" and self.last in {row for row, _name, _title in dev_client_tour.COMPLETED_ENTRIES}:
            return None
        return self.tightest(_tree, text)

    def services_search_card(self, tree):
        return self.tightest(tree, "Что нужно сделать?")

    def labelled(self, _tree, labels):
        return {"text": next(iter(labels))}

    def tap(self, node):
        self.last = node.get("text", "")

    def adb(self, *args):
        self.keys.append(args)

    def wait_for(self, _package, match, description, _seconds):
        if match([]) is None:
            raise RuntimeError(f"Timed out waiting for {description}")

    def capture_png(self, output):
        self.shots.append(output.name)


@mock.patch.object(dev_client_tour.time, "sleep", lambda _s: None)
class ClientTourTest(unittest.TestCase):
    def test_profile_part_names_each_capture_after_its_screen(self):
        ui = FakeUi()
        dev_client_tour.run(ui, "pkg", Path("shots/client-home.png"), "profile")
        for part in ("settings", "account", "sessions", "support"):
            dev_client_tour.run(ui, "pkg", Path("shots/client-home.png"), part)
        for name in ("my-reviews", "edit-profile", "privacy", "profile-after-back", "language", "passkeys", "logout-dialog", "appeal-details", "add-address"):
            self.assertIn(f"client-{name}.png", ui.shots)

    def test_services_part_captures_hub_category_and_history(self):
        ui = FakeUi(missing={"Кран, розетка", "Изменить или отменить заказ"})
        dev_client_tour.run(ui, "pkg", Path("shots/client-home.png"), "services")
        self.assertEqual(ui.shots, ["client-services-hub.png", "client-category.png", "client-history.png"])

    def test_renamed_rows_are_found_under_either_label(self):
        ui = FakeUi(missing={"Способы оплаты", "Ожидает ответа", "Открыто"})
        dev_client_tour.run(ui, "pkg", Path("shots/client-home.png"), "profile")
        dev_client_tour.run(ui, "pkg", Path("shots/client-home.png"), "support")
        self.assertIn("client-payment-methods.png", ui.shots)
        self.assertIn("client-appeal-details.png", ui.shots)

    def test_home_is_captured_in_both_themes_until_the_list_ends(self):
        ui = FakeUi()
        dev_client_tour.run(ui, "pkg", Path("shots/client-home.png"), "home")
        self.assertEqual(ui.shots, ["client-home-light-1.png", "client-home-dark-1.png"])

    def test_a_missing_screen_is_skipped_and_the_tour_goes_on(self):
        ui = FakeUi(missing={"Избранное", "Оплатить заказ"})
        dev_client_tour.run(ui, "pkg", Path("shots/client-home.png"), "profile")
        self.assertNotIn("client-favorites.png", ui.shots)
        self.assertIn("client-payment-methods.png", ui.shots)
        ui = FakeUi(missing={"Оплатить заказ"})
        dev_client_tour.run(ui, "pkg", Path("shots/client-home.png"), "orders")
        self.assertNotIn("client-payment.png", ui.shots)
        self.assertIn("client-dispute-details.png", ui.shots)

    def test_the_tour_never_taps_a_submitting_control(self):
        source = Path(dev_client_tour.__file__).read_text()
        for label in ("Отправить", "Подтвердить", "Удалить", "Согласиться", "Сохранить"):
            self.assertNotIn(f'"{label}', source)

    def test_the_photo_check_reads_the_picker_and_makes_a_real_png(self):
        self.assertTrue(dev_client_photo.picture(8).startswith(b"\x89PNG"))
        grid = [{"content-desc": "Albums"}, {"content-desc": "Photo taken on Dec 25, 2026"}]
        self.assertEqual(dev_client_photo.thumbnail(grid), grid[1])
        self.assertIsNone(dev_client_photo.thumbnail(grid[:1]))


if __name__ == "__main__":
    unittest.main()
