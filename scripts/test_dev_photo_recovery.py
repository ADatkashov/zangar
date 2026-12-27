import unittest
from unittest.mock import Mock, call, patch

import dev_client_photo as photo

CLIENT = "kz.zangar.zangar_client"
HEADER = b" PID NAME\n"
RUNNING = HEADER + b" 123 kz.zangar.zangar_client\n"


class RecoveryTest(unittest.TestCase):
    def test_kills_only_client_and_waits_for_its_exit(self):
        helper = Mock()
        helper.adb.side_effect = [RUNNING, b"", HEADER + b" 987 picker\n"]
        self.assertEqual(photo._interrupt(helper, CLIENT), "123")
        self.assertEqual(helper.adb.call_args_list[1], call("shell", "am", "kill", "--user", "current", CLIENT))

    def test_never_targets_another_package(self):
        helper = Mock()
        with self.assertRaises(ValueError):
            photo._interrupt(helper, "picker")
        helper.adb.assert_not_called()

    @patch.object(photo.time, "sleep")
    def test_surviving_process_is_not_a_pass(self, sleep):
        helper = Mock()
        helper.adb.return_value = RUNNING
        with self.assertRaisesRegex(RuntimeError, "kept"):
            photo._interrupt(helper, CLIENT)

    def test_no_recovery_credit_for_an_unchanged_pid(self):
        helper, tour = Mock(), Mock()
        helper.adb.return_value = RUNNING
        with patch.object(photo, "_pick", return_value="123"), self.assertRaisesRegex(RuntimeError, "no new"):
            photo._recover(helper, CLIENT, tour)
        tour.open.assert_not_called()

    def test_prompt_is_cancelled_without_confirmation(self):
        helper, tour = Mock(), Mock()
        helper.adb.return_value = RUNNING
        helper.containing.return_value = None
        with patch.object(photo, "_pick", return_value="456"):
            photo._recover(helper, CLIENT, tour)
        self.assertEqual(tour.open.call_args_list, [
            call("Изменить фото"), call("Выбрать из галереи"), call("Изменить фото"),
        ])
        self.assertEqual(tour.back.call_count, 2)
