"""Detection and limits of the iOS runner-capacity recovery (no network)."""
import unittest

from scripts.ios import green_main, runner_recovery as rr

REPO = "owner/repo"
SHA = "a" * 40
NOTE = {"message": "The job was not acquired by Runner of type hosted even after multiple attempts"}


def run(attempt=1, conclusion="failure", status="completed", **extra):
    return {"id": 7, "path": rr.WORKFLOW, "event": "push", "head_branch": "main", "head_sha": SHA,
            "head_repository": {"full_name": REPO}, "run_attempt": attempt, "conclusion": conclusion,
            "status": status, **extra}


def job(job_id=1, conclusion="cancelled", runner_id=0, steps=(), name="Build and launch (control)"):
    return {"id": job_id, "conclusion": conclusion, "runner_id": runner_id, "steps": list(steps), "name": name}


def gate_run(run_id=50, title=f"iOS TestFlight DEV Control app {SHA}", **extra):
    return {"id": run_id, "display_title": title, "status": "completed", "conclusion": "failure",
            "run_attempt": 1, **extra}


class FakeGitHub:
    """attempts: the ios.yml run as it looks after 0, 1, 2... re-run requests."""

    def __init__(self, attempts, jobs=(job(),), notes=(NOTE,), gates=(), gate_jobs=()):
        self.attempts, self.jobs, self.notes = attempts, list(jobs), list(notes)
        self.gates, self.gate_jobs = list(gates), list(gate_jobs)
        self.posts = []

    def get(self, path):
        if path == "actions/runs/7":
            return self.attempts[min(sum(p == "actions/runs/7/rerun-failed-jobs" for p in self.posts),
                                     len(self.attempts) - 1)]
        if path.startswith("actions/runs/7/jobs"):
            return {"jobs": self.jobs}
        if path.startswith("check-runs/"):
            return self.notes
        if path.startswith(f"actions/workflows/{rr.GATE_WORKFLOW}/runs"):
            return {"workflow_runs": self.gates}
        return {"jobs": self.gate_jobs}

    def post(self, path):
        self.posts.append(path)


def recover(github):
    clock = [0]

    def sleep(seconds):
        clock[0] += seconds

    return rr.recover(github, REPO, 7, sleep=sleep, now=lambda: clock[0])


class DetectionTest(unittest.TestCase):
    def lost(self, jobs, notes=(NOTE,)):
        return rr.lost_to_capacity(jobs, lambda _: list(notes))

    def test_unacquired_jobs_beside_passed_ones(self):
        self.assertTrue(self.lost([job(), job(2, "success", 42, [{}]), job(3, "skipped")]))

    def test_anything_that_ran_or_was_merely_cancelled_is_not_capacity(self):
        self.assertFalse(self.lost([]))
        self.assertFalse(self.lost([job(2, "success", 42, [{}])]))
        self.assertFalse(self.lost([job(conclusion="failure", runner_id=42, steps=[{}])]))
        self.assertFalse(self.lost([job(steps=[{}])]))
        self.assertFalse(self.lost([job(runner_id=42)]))
        self.assertFalse(self.lost([job(conclusion="timed_out")]))
        self.assertFalse(self.lost([job()], notes=[]))
        self.assertFalse(self.lost([job()], notes=[{"message": "The operation was canceled."}]))

    def test_one_real_failure_blocks_the_whole_run(self):
        self.assertFalse(self.lost([job(), job(2, "failure", 42, [{}])]))

    def test_only_own_main_push_runs_of_ios_yml(self):
        self.assertTrue(rr.eligible(run(), REPO))
        for change in ({"event": "workflow_dispatch"}, {"head_branch": "feature"}, {"path": ".github/workflows/x.yml"},
                       {"head_repository": {"full_name": "fork/repo"}}, {"head_repository": None}):
            self.assertFalse(rr.eligible(run(**change), REPO), change)


class RecoveryTest(unittest.TestCase):
    def test_rerun_then_reopen_the_rejected_gate(self):
        github = FakeGitHub([run(), run(2, "success")], gates=[gate_run()], gate_jobs=[
            job(9, "failure", 5, [{}], rr.GATE_JOB), job(10, "skipped")])
        self.assertEqual(0, recover(github))
        self.assertEqual(["actions/runs/7/rerun-failed-jobs", "actions/runs/50/rerun-failed-jobs"], github.posts)

    def test_reruns_are_bounded(self):
        github = FakeGitHub([run(n) for n in range(1, rr.MAX_ATTEMPTS + 1)], gates=[gate_run()])
        self.assertEqual(0, recover(github))
        self.assertEqual(["actions/runs/7/rerun-failed-jobs"] * (rr.MAX_ATTEMPTS - 1), github.posts)

    def test_build_failure_is_left_red(self):
        github = FakeGitHub([run()], jobs=[job(conclusion="failure", runner_id=42, steps=[{}])])
        self.assertEqual(0, recover(github))
        self.assertEqual([], github.posts)

    def test_cancelled_run_is_left_alone(self):
        github = FakeGitHub([run(conclusion="cancelled")])
        recover(github)
        self.assertEqual([], github.posts)

    def test_rerun_that_never_finishes_reports_an_error(self):
        github = FakeGitHub([run(), run(2, None, "queued")])
        self.assertEqual(1, recover(github))
        self.assertEqual(1, len(github.posts))

    def test_manual_green_rerun_reopens_only_this_commits_gate_only_rejections(self):
        gates = [gate_run(50), gate_run(51, title="iOS TestFlight DEV Pro app " + "b" * 40),
                 gate_run(52, conclusion="success"), gate_run(53, run_attempt=rr.MAX_ATTEMPTS)]
        github = FakeGitHub([run(2, "success")], gates=gates, gate_jobs=[job(9, "failure", 5, [{}], rr.GATE_JOB)])
        recover(github)
        self.assertEqual(["actions/runs/50/rerun-failed-jobs"], github.posts)

    def test_a_failed_publish_is_never_rerun(self):
        github = FakeGitHub([run(2, "success")], gates=[gate_run()],
                            gate_jobs=[job(9, "failure", 5, [{}], "TestFlight DEV (control)")])
        recover(github)
        self.assertEqual([], github.posts)

    def test_gate_reads_a_green_rerun_as_success(self):
        self.assertEqual("success", green_main.state([{"run_number": 41, **run(2, "success")}]))


if __name__ == "__main__":
    unittest.main()
