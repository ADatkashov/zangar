import unittest
from unittest.mock import patch

import dev_offline


class OfflineStepTest(unittest.TestCase):
    def run_step(self, restart):
        calls, shots = [], []
        ui = {
            "adb": lambda *args: calls.append(args),
            "restart": restart,
            "capture_png": shots.append,
            "splash_output": "splash.png",
        }
        with patch.object(dev_offline.time, "sleep"):
            dev_offline.splash_and_offline(ui, "app", None, shots.append)
        return calls, shots

    def test_captures_splash_then_offline_and_restores_the_network(self):
        calls, shots = self.run_step(lambda package: None)
        self.assertEqual(shots, ["splash.png", "offline"])
        self.assertEqual(calls[-2:], [("shell", "svc", "wifi", "enable"), ("shell", "svc", "data", "enable")])

    def test_network_is_restored_when_the_app_does_not_start(self):
        calls = []

        def broken(package):
            raise RuntimeError("no start")

        ui = {"adb": lambda *args: calls.append(args), "restart": broken}
        with patch.object(dev_offline.time, "sleep"), self.assertRaisesRegex(RuntimeError, "no start"):
            dev_offline.splash_and_offline(ui, "app", None, None)
        self.assertEqual(calls[-1], ("shell", "svc", "data", "enable"))

    def test_one_step_per_app(self):
        self.assertEqual({step[0] for step in dev_offline.STEPS.values()}, {"client", "business", "pro"})


if __name__ == "__main__":
    unittest.main()
