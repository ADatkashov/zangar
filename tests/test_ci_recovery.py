import datetime as dt
import re
import subprocess
import unittest
from pathlib import Path

import yaml

from scripts.ci import metrics_github, recovery

REPO = "o/r"
NOW = dt.datetime(2026, 12, 29, 12, tzinfo=dt.timezone.utc)
NOT_ACQUIRED = "The job was not acquired by Runner of type hosted even after multiple attempts"


def run(**over):
    data = {"id": 1, "path": ".github/workflows/client-app.yml", "event": "pull_request", "status": "completed",
            "conclusion": "failure", "run_attempt": 1, "head_sha": "abc", "head_branch": "feature",
            "head_repository": {"full_name": REPO}, "created_at": "2026-12-29T11:00:00Z"}
    data.update(over)
    return data


def job(name="DEV APK", conclusion="cancelled", steps=(), job_id=10):
    return {"id": job_id, "name": name, "conclusion": conclusion, "steps": list(steps)}


class FakeGitHub:
    def __init__(self, first, jobs=None, recent=(), log="", notes=(NOT_ACQUIRED,), post_error=False):
        self.run, self.jobs = dict(first), jobs or [job()]
        self.recent, self.log, self.notes = list(recent), log, list(notes)
        self.post_error = post_error
        self.posts = []

    def get(self, path):
        if path == "actions/runs/1":
            return dict(self.run)
        if path.startswith("actions/runs/1/jobs"):
            return {"jobs": self.jobs}
        if path.startswith("check-runs/"):
            return [{"message": m} for m in self.notes]
        if path.startswith("actions/workflows/"):
            return {"workflow_runs": [dict(self.run)]}
        if path.startswith("actions/runs?"):
            return {"workflow_runs": self.recent}
        raise AssertionError(path)

    def text(self, path):
        return self.log

    def post(self, path):
        if self.post_error:
            raise metrics_github.ApiError("HTTP 502")
        self.posts.append(path)
        if path == "actions/runs/1/rerun-failed-jobs":
            self.run.update(run_attempt=self.run["run_attempt"] + 1, status="queued", conclusion=None)


def recover(github, **kw):
    sleeps = []
    audit = recovery.recover(github, REPO, 1, sleep=sleeps.append, now=NOW, **kw)
    return audit, sleeps


class RecoveryTest(unittest.TestCase):
    def test_runner_not_acquired_is_rerun_once_without_waiting_for_the_result(self):
        github = FakeGitHub(run())
        audit, sleeps = recover(github)
        self.assertEqual(("rerun", [120]), (audit["action"], sleeps))
        self.assertEqual(["actions/runs/1/rerun-failed-jobs"], github.posts)

    def test_backoff_doubles_and_attempts_are_bounded(self):
        _, sleeps = recover(FakeGitHub(run(run_attempt=2)))
        self.assertEqual([240], sleeps)
        github = FakeGitHub(run(run_attempt=3))
        audit, _ = recover(github)
        self.assertEqual([], github.posts)
        self.assertIn("attempt limit", audit["reason"])

    def test_ios_belongs_to_the_ios_recovery(self):
        for event in ("push", "pull_request"):
            github = FakeGitHub(run(path=".github/workflows/ios.yml", event=event))
            audit, _ = recover(github)
            self.assertEqual([], github.posts)
            self.assertIn("ios-runner-recovery", audit["reason"])
        self.assertNotIn("iOS build", load("ci-recovery.yml")["on"]["workflow_run"]["workflows"])

    def test_real_test_failure_is_never_rerun(self):
        github = FakeGitHub(run(path=".github/workflows/home-services.yml"),
                            jobs=[job("home-services", "failure", [{"name": "tests", "conclusion": "failure"}])],
                            log="12 tests completed, 1 failed", notes=[])
        audit, _ = recover(github)
        self.assertEqual([], github.posts)
        self.assertIn("TEST", audit["reason"])

    def test_one_non_transient_job_blocks_the_whole_run(self):
        github = FakeGitHub(run(), jobs=[job(job_id=10), job("plan", "failure", [{"name": "x", "conclusion": "failure"}], 11)])
        recover(github)
        self.assertEqual([], github.posts)

    def test_cancelled_workflow_is_respected(self):
        github = FakeGitHub(run(conclusion="cancelled"))
        audit, _ = recover(github)
        self.assertEqual([], github.posts)
        self.assertIn("cancellations are respected", audit["reason"])

    def test_scope(self):
        for over in (dict(path=".github/workflows/home-services-deploy.yml"), dict(event="workflow_dispatch"),
                     dict(head_repository={"full_name": "fork/r"}), dict(event="push", head_branch="main"),
                     dict(path=".github/workflows/identity-image.yml", event="push"),
                     dict(path=".github/workflows/ios.yml", event="push", head_branch="other")):
            github = FakeGitHub(run(**over))
            audit, _ = recover(github)
            self.assertEqual(([], "none"), (github.posts, audit["action"]), over)
        self.assertIsNone(recovery.scope_refusal(run(event="push", head_branch="other"), REPO))

    def test_daily_budget_and_circuit_breaker(self):
        spent = [run(id=100 + i, run_attempt=2, conclusion="success") for i in range(recovery.DAILY_BUDGET)]
        audit, _ = recover(FakeGitHub(run(), recent=spent))
        self.assertIn("budget", audit["reason"])
        dead = [run(id=100 + i, run_attempt=2) for i in range(recovery.BREAKER_FAILURES)]
        audit, _ = recover(FakeGitHub(run(), recent=dead))
        self.assertIn("circuit open", audit["reason"])

    def test_someone_else_rerunning_during_backoff_is_not_duplicated(self):
        github = FakeGitHub(run())
        audit = recovery.recover(github, REPO, 1, sleep=lambda s: github.run.update(run_attempt=2), now=NOW)
        self.assertEqual([], github.posts)
        self.assertIn("already re-run", audit["reason"])

    def test_failed_rerun_request_is_not_repeated(self):
        audit, _ = recover(FakeGitHub(run(), post_error=True))
        self.assertEqual("failed", audit["action"])

    def test_dry_run_changes_nothing(self):
        github = FakeGitHub(run())
        audit, sleeps = recover(github, dry_run=True)
        self.assertEqual(("would-rerun", [], []), (audit["action"], github.posts, sleeps))


class ApiUnavailableTest(unittest.TestCase):
    def client(self, results):
        calls = iter(results)
        def fake(cmd, capture_output):
            code, out = next(calls)
            return subprocess.CompletedProcess(cmd, code, out if not code else b"", out if code else b"")
        sleeps = []
        return metrics_github.GitHub(REPO, run=fake, sleep=sleeps.append), sleeps

    def test_temporary_outage_is_retried_with_exponential_backoff(self):
        github, sleeps = self.client([(1, b"HTTP 502"), (1, b"HTTP 503"), (0, b'{"a": 1}')])
        self.assertEqual({"a": 1}, github.get("x"))
        self.assertEqual([5, 10], sleeps)

    def test_outage_gives_up_and_post_is_single_attempt(self):
        github, _ = self.client([(1, b"HTTP 502")] * 4)
        with self.assertRaises(metrics_github.ApiError):
            github.get("x")
        github, sleeps = self.client([(1, b"HTTP 502")])
        with self.assertRaises(metrics_github.ApiError):
            github.post("x")
        self.assertEqual([], sleeps)

    def test_permanent_error_is_not_retried(self):
        github, sleeps = self.client([(1, b"HTTP 404")])
        with self.assertRaises(metrics_github.ApiError):
            github.get("x")
        self.assertEqual([], sleeps)


def load(name):
    data = yaml.safe_load((Path(".github/workflows") / name).read_text())
    data["on"] = data.get("on", data.get(True))
    return data


class WorkflowSafetyTest(unittest.TestCase):
    def test_trigger_list_matches_the_allow_list(self):
        listed = load("ci-recovery.yml")["on"]["workflow_run"]["workflows"]
        self.assertEqual(sorted(load(f)["name"] for f in recovery.ALLOWED), sorted(listed))
        self.assertNotIn("CI recovery", listed)

    def test_allow_list_has_no_environment_or_unguarded_publisher(self):
        for name in recovery.ALLOWED:
            jobs = load(name)["jobs"]
            self.assertFalse([k for k, v in jobs.items() if v.get("environment")], name)
            writes = [k for k, v in jobs.items() if "write" in str(v.get("permissions", ""))]
            if writes:
                self.assertIn(name, recovery.PUBLISHING)

    def test_recovery_runs_only_trusted_code_with_minimal_permissions(self):
        text = Path(".github/workflows/ci-recovery.yml").read_text()
        self.assertNotIn("head_sha", text)
        self.assertNotIn("secrets.", text)
        self.assertIsNone(re.search(r"^\s+ref:", text, re.M))
        workflow = load("ci-recovery.yml")
        self.assertEqual({"contents": "read"}, workflow["permissions"])
        self.assertEqual({"contents": "read", "checks": "read", "actions": "write"},
                         workflow["jobs"]["recover"]["permissions"])
        self.assertNotIn("write", str(load("ci-metrics.yml")))


if __name__ == "__main__":
    unittest.main()
