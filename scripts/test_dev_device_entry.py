import runpy
import unittest
from pathlib import Path
from unittest.mock import Mock, call, patch
from xml.etree.ElementTree import Element

capture = runpy.run_path(str(Path(__file__).with_name("dev-login-capture.py")))
check = capture["check_default_push_permission"]
verify = capture["verify_device_entry"]
prefix = b"android.permission.POST_NOTIFICATIONS: granted="


class DeviceEntryTest(unittest.TestCase):
    def test_tab_is_tapped_rather_than_a_header_with_the_same_text(self):
        header = Element("node", text="Сегодня", bounds="[40,700][300,760]")
        tab = Element("node", text="Сегодня", bounds="[0,2150][216,2270]")
        self.assertIs(tab, capture["lowest_labelled"]([header, tab], {"Сегодня"}))
        self.assertIsNone(capture["lowest_labelled"]([header], {"Заказы"}))

    def test_permission_state_must_be_present_and_unmodified(self):
        with patch.dict(check.__globals__, adb=Mock(return_value=prefix + b"false, flags=[ USER_SENSITIVE_WHEN_GRANTED ]")):
            check("app")
        for state in (b"", prefix + b"true, flags=[]", prefix + b"false, flags=[ USER_SET ]",
                      prefix + b"false, flags=[ USER_FIXED ]", prefix + b"false"):
            with patch.dict(check.__globals__, adb=Mock(return_value=state)):
                with self.assertRaises(RuntimeError):
                    check("app")

    def test_inbox_after_warm_and_cold_intents(self):
        for role in ("client", "business", "pro"):
            adb = Mock()
            shot = Mock()
            def wait(package, matches, description, seconds):
                if "route" in description:
                    title = Element("node", text="Notifications")
                    self.assertTrue(matches([title]))
                    self.assertFalse(matches([title, Element("node", {"class": "android.widget.EditText"})]))
                    self.assertFalse(matches([]))

            with patch.dict(verify.__globals__, adb=adb, wait_for=wait, capture_png=shot, check_default_push_permission=Mock()):
                verify(role, "app", Path("home.png"))
            launch = call("shell", "am", "start", "-W", "-a", "app.OPEN_INBOX", "-n", "app/.MainActivity")
            back = call("shell", "input", "keyevent", "KEYCODE_BACK")
            self.assertEqual(adb.call_args_list, [call("shell", "am", "force-stop", "app"), launch, back, launch, back])
            self.assertEqual(shot.call_count, 2)

    def test_control_reads_settings_without_inbox_or_permission_grant(self):
        settings = Mock()
        adb = Mock()
        with patch.dict(verify.__globals__, adb=adb, capture_notification_settings=settings,
                        check_default_push_permission=Mock()):
            verify("control", "app", Path("home.png"))
        settings.assert_called_once()
        adb.assert_not_called()

    def test_client_enters_preferences_through_settings_and_checks_the_switch_hint(self):
        entry = capture["capture_notification_settings"]
        steps = iter(["Настройки", "Уведомления", "Push-уведомления", "Получать уведомления на это устройство"])

        def find(package, predicate, description, **kwargs):
            if description == "notification settings screen":
                self.assertIsNone(predicate([Element("node", text="Push-уведомления")]))
            node = Element("node", text=next(steps))
            self.assertIs(predicate([node]), node)
            return node

        shots = Mock()
        with patch.dict(entry.__globals__, adb=Mock(), wait_for=find, _swipe_until_found=find,
                        capture_png=shots, tap=Mock(), _tap_tab=Mock(), time=Mock()):
            entry("client", "app", Path("client-home.png"))
        self.assertEqual(shots.call_count, 2)
        self.assertIsNone(next(steps, None))
