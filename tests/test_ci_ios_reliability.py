"""Pull request runner recovery, gate diagnostics, bounded simulator boot and pinned toolchain."""
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

import yaml

from scripts.ios import green_main
from scripts.ios import runner_recovery as rr
from tests.test_ios_runner_recovery import REPO, FakeGitHub, job, recover, run

ROOT = Path(__file__).resolve().parents[1]
SHA = "a" * 40


def pr_run(attempt=1, conclusion="failure"):
    return run(attempt, conclusion, event="pull_request", head_branch="feature/x", head_sha=SHA)


class PullGitHub(FakeGitHub):
    def __init__(self, attempts, heads, **kwargs):
        super().__init__(attempts, **kwargs)
        self.heads, self.asked = list(heads), []

    def get(self, path):
        if path.startswith("pulls?"):
            self.asked.append(path)
            head = self.heads.pop(0) if len(self.heads) > 1 else self.heads[0]
            return [{"head": {"sha": head}}] if head else []
        return super().get(path)


class PullRequestRecoveryTest(unittest.TestCase):
    def test_unacquired_pr_jobs_are_rerun_and_no_gate_is_touched(self):
        github = PullGitHub([pr_run(), pr_run(2, "success")], [SHA])
        self.assertEqual(0, recover(github))
        self.assertEqual(["actions/runs/7/rerun-failed-jobs"], github.posts)
        self.assertIn("head=owner%3Afeature%2Fx", github.asked[0])

    def test_a_superseded_or_closed_pr_is_never_rerun(self):
        for heads in (["b" * 40], [None], [SHA, "b" * 40]):  # the last one moves during the pause
            github = PullGitHub([pr_run()], heads)
            self.assertEqual(0, recover(github))
            self.assertEqual([], github.posts, heads)

    def test_a_real_failure_on_a_pr_stays_red(self):
        github = PullGitHub([pr_run()], [SHA], jobs=[job(conclusion="failure", runner_id=4, steps=[{}])])
        recover(github)
        self.assertEqual([], github.posts)

    def test_forks_are_not_eligible(self):
        self.assertFalse(rr.eligible(dict(pr_run(), head_repository={"full_name": "fork/repo"}), REPO))

    def test_pause_grows_and_attempts_are_bounded(self):
        pauses = []
        github = FakeGitHub([run(n) for n in range(1, rr.MAX_ATTEMPTS + 1)])
        rr.recover(github, REPO, 7, sleep=pauses.append, now=lambda: 0)
        self.assertEqual([rr.BACKOFF * n for n in (1, 2, 3, 3, 3)], pauses)
        self.assertEqual(rr.MAX_ATTEMPTS - 1, len(github.posts))


class GateDiagnosisTest(unittest.TestCase):
    def why(self, jobs, conclusion="failure"):
        runs = [{"id": 5, "run_number": 1, "run_attempt": 1, "status": "completed", "conclusion": conclusion}]
        return green_main.diagnose(REPO, "ios.yml", SHA, fetch=lambda *a: runs, jobs_of=lambda *a: jobs)

    def test_infrastructure_and_build_failures_are_told_apart(self):
        self.assertIn("no runner was assigned", self.why([job()]))
        self.assertIn("failed: Build", self.why([job(conclusion="failure", runner_id=4, steps=[{}])]))
        self.assertIsNone(self.why([], "success"))

    def test_diagnosis_never_turns_a_red_gate_green(self):
        failed = [{"id": 5, "run_number": 1, "run_attempt": 1, "status": "completed", "conclusion": "failure",
                   "created_at": "x"}]
        ok, states = green_main.wait(REPO, SHA, ["a.yml"], ["ios.yml"], [], fetch=lambda *a: failed)
        self.assertFalse(ok)


class SimulatorBootTest(unittest.TestCase):
    def smoke(self, bootstatus):
        """Run sim_smoke.sh against a fake xcrun; it stops right after the boot on Linux."""
        with tempfile.TemporaryDirectory() as tmp:
            calls = Path(tmp, "calls")
            fake = Path(tmp, "xcrun")
            fake.write_text(f"""#!/usr/bin/env bash
echo "$2" >> {calls}
case "$2" in
  list) echo '{{"devices":{{"x.SimRuntime.iOS-26-5":[{{"name":"iPhone 17","udid":"U"}}]}}}}' ;;
  bootstatus) n=$(grep -c bootstatus {calls}); {bootstatus} ;;
esac
""")
            fake.chmod(0o755)
            env = {**os.environ, "PATH": f"{tmp}:{os.environ['PATH']}", "HOME": tmp,
                   "SIM_BOOT_TIMEOUT": "2", "SIM_BOOT_POLL": "1"}
            done = subprocess.run(["bash", str(ROOT / "scripts/ios/sim_smoke.sh"), "Runner.app", f"{tmp}/out"],
                                  env=env, capture_output=True, text=True, timeout=60)
            return calls.read_text().split(), done

    def test_healthy_boot_is_not_retried(self):
        calls, done = self.smoke("exit 0")
        self.assertEqual(1, calls.count("bootstatus"))
        self.assertNotIn("erase", calls)

    def test_hung_boot_is_retried_once_after_an_erase(self):
        calls, done = self.smoke("[ $n = 1 ] && exec sleep 30; exit 0")
        self.assertEqual(2, calls.count("bootstatus"))
        self.assertIn("erase", calls)

    def test_second_boot_failure_fails_the_job(self):
        calls, done = self.smoke("exit 1")
        self.assertEqual(2, calls.count("bootstatus"))
        self.assertEqual(1, done.returncode)
        self.assertNotIn("install", calls)
        self.assertIn("did not boot twice", done.stdout)


class ToolchainTest(unittest.TestCase):
    def test_xcode_is_pinned_for_every_ios_job(self):
        action = yaml.safe_load((ROOT / ".github/actions/ios-flutter-setup/action.yml").read_text())
        self.assertRegex(action["inputs"]["xcode-version"]["default"], r"^\d+\.\d+")
        for name in ("ios.yml", "ios-testflight-dev.yml", "ios-testflight-prod.yml"):
            self.assertIn("./.github/actions/ios-flutter-setup", (ROOT / ".github/workflows" / name).read_text())

    def test_flutter_version_is_the_same_everywhere(self):
        versions = {yaml.safe_load((ROOT / ".github/workflows" / name).read_text())["env"]["FLUTTER_VERSION"]
                    for name in ("ios.yml", "ios-testflight-dev.yml", "ios-testflight-prod.yml")}
        self.assertEqual(1, len(versions))


if __name__ == "__main__":
    unittest.main()
