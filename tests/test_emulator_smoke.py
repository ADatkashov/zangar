"""scripts/emulator-smoke.sh against a fake adb: a dropped transport is retried, a real failure is not."""
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "emulator-smoke.sh"

FAKE_ADB = """#!/usr/bin/env bash
echo "$*" >> "$FAKE/calls"
if [[ "$*" == $FAIL_ON && $(cat "$FAKE/failed" 2>/dev/null | wc -l) -lt $FAIL_TIMES ]]; then
  echo x >> "$FAKE/failed"; echo "$FAIL_WITH" >&2; exit 1
fi
echo ok
"""


class EmulatorSmokeTest(unittest.TestCase):
    def run_smoke(self, fail_on, times, message="error: closed"):
        with tempfile.TemporaryDirectory() as d:
            for name, body in (("adb", FAKE_ADB), ("sleep", "#!/bin/sh\n")):
                tool = Path(d, name)
                tool.write_text(body)
                tool.chmod(0o755)
            env = dict(os.environ, PATH=f"{d}:{os.environ['PATH']}", FAKE=d, FAIL_ON=fail_on, FAIL_TIMES=str(times), FAIL_WITH=message)
            done = subprocess.run(["bash", str(SCRIPT), "app.apk", f"{d}/shots", "kz.test"], env=env, capture_output=True, text=True, timeout=60)
            return done, Path(d, "calls").read_text().splitlines()

    def count(self, calls, prefix):
        return sum(c.startswith(prefix) for c in calls)

    def test_a_dropped_transport_is_retried(self):
        done, calls = self.run_smoke("exec-out screencap*", 1)
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertEqual(self.count(calls, "exec-out screencap"), 5)

    def test_it_gives_up_after_three_attempts(self):
        done, calls = self.run_smoke("install*", 9)
        self.assertNotEqual(done.returncode, 0)
        self.assertEqual(self.count(calls, "install"), 3)

    def test_a_real_failure_is_not_retried(self):
        done, calls = self.run_smoke("install*", 9, "INSTALL_FAILED_INSUFFICIENT_STORAGE")
        self.assertNotEqual(done.returncode, 0)
        self.assertEqual(self.count(calls, "install"), 1)

    def test_the_theme_is_switched_under_the_running_app(self):
        done, calls = self.run_smoke("nothing", 0)
        self.assertEqual(done.returncode, 0, done.stderr)
        stop = calls.index("shell am force-stop kz.test")
        after_dark_start = calls[[i for i, c in enumerate(calls) if c.startswith("shell monkey")][-1]:]
        self.assertGreater(len(calls) - len(after_dark_start), stop)
        self.assertEqual([c.split()[-1] for c in after_dark_start if "uimode night" in c], ["no", "yes", "no"])

    def test_a_failure_leaves_emulator_evidence(self):
        done, _ = self.run_smoke("install*", 9)
        self.assertIn("emulator processes", done.stdout)

    def test_a_dead_app_still_fails(self):
        done, calls = self.run_smoke("shell pidof*", 9, "")
        self.assertNotEqual(done.returncode, 0)
        self.assertIn("not running", done.stdout)
        self.assertEqual(self.count(calls, "shell pidof"), 1)


if __name__ == "__main__":
    unittest.main()
