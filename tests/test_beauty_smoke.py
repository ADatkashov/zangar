"""beauty-smoke.sh waits for a cold Feature Flags service, and still fails when Beauty stays off."""
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FAKE_CURL = r'''#!/usr/bin/env bash
url=${!#}
case "$url" in
  */actuator/health/readiness) echo '{"status":"UP"}' ;;
  */api/v1/public/status)
    n=$(($(cat "$STATE" 2>/dev/null || echo 0) + 1)); echo "$n" >"$STATE"
    if [ "$n" -gt "$OFF_ANSWERS" ]; then echo '{"enabled":true}'; else echo '{"enabled":false}'; fi ;;
  */api/v1/public/*) printf 200 ;;
  */api/v1/*) printf 401 ;;
  *) printf 404 ;;
esac
'''


class BeautySmokeTest(unittest.TestCase):
    def run_smoke(self, off_answers):
        with tempfile.TemporaryDirectory() as tmp:
            curl = Path(tmp, "curl")
            curl.write_text(FAKE_CURL)
            curl.chmod(0o755)
            env = {**os.environ, "PATH": f"{tmp}:{os.environ['PATH']}", "STATE": f"{tmp}/n",
                   "OFF_ANSWERS": str(off_answers), "DIRECTION_ATTEMPTS": "3", "DIRECTION_PAUSE": "0"}
            return subprocess.run(["bash", str(ROOT / "infrastructure/scripts/beauty-smoke.sh"), "http://beauty"],
                                  env=env, capture_output=True, text=True, timeout=30)

    def test_waits_for_the_switch_to_answer(self):
        result = self.run_smoke(off_answers=2)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("direction enabled", result.stdout)

    def test_a_switch_that_stays_off_still_fails(self):
        result = self.run_smoke(off_answers=99)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Beauty direction is off", result.stderr)


if __name__ == "__main__":
    unittest.main()
