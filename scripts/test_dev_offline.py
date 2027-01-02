import pathlib
import unittest
from unittest.mock import patch

import dev_offline


class OfflineStepTest(unittest.TestCase):
    def run_step(self, adb_calls, captured, shots):
        ui = {
            "adb": lambda *args: adb_calls.append(args),
            "capture_png": lambda path: captured.append(path.name),
            "splash_output": pathlib.Path("splash.png"),
        }
        with patch.object(dev_offline.time, "sleep"):
            dev_offline.splash_and_offline(ui, "app", None, shots.append)

    def test_captures_splash_frames_then_offline_and_restores_the_network(self):
        calls, captured, shots = [], [], []
        self.run_step(calls, captured, shots)
        self.assertEqual(captured, [f"splash-{frame}.png" for frame in range(1, 7)] + ["splash-launcher.png"])
        self.assertEqual(shots, ["offline"])
        record = next(i for i, call in enumerate(calls) if "screenrecord" in call[-1])
        self.assertLess(record, next(i for i, call in enumerate(calls) if "start" in call))
        self.assertIn(("pull", "/sdcard/zangar-splash.mp4", "splash.mp4"), calls)
        self.assertIn("--activity-clear-task", next(call for call in calls if "start" in call))
        self.assertEqual(calls[-2:], [("shell", "svc", "wifi", "enable"), ("shell", "svc", "data", "enable")])

    def test_network_is_restored_when_the_app_does_not_start(self):
        calls = []

        def adb(*args):
            calls.append(args)
            if "start" in args:
                raise RuntimeError("no start")

        with patch.object(dev_offline.time, "sleep"), self.assertRaisesRegex(RuntimeError, "no start"):
            dev_offline.splash_and_offline({"adb": adb}, "app", None, None)
        self.assertEqual(calls[-1], ("shell", "svc", "data", "enable"))

    def test_one_step_per_app(self):
        self.assertEqual({step[0] for step in dev_offline.STEPS.values()}, {"client", "business", "pro"})


if __name__ == "__main__":
    unittest.main()
