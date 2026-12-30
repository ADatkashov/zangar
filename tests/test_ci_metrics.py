import datetime as dt
import json
import subprocess
import unittest

from scripts.ci import metrics, metrics_github

NOW = dt.datetime(2026, 12, 29, 12, tzinfo=dt.timezone.utc)


def run(run_id, conclusion="success", attempt=1, path="client-app.yml", branch="main", event="push", hour=1,
        status="completed", sha="s"):
    stamp = f"2026-12-28T{hour:02d}:00:00Z"
    return {"id": run_id, "name": path, "path": f".github/workflows/{path}", "event": event, "status": status,
            "conclusion": conclusion, "run_attempt": attempt, "head_sha": sha, "head_branch": branch,
            "created_at": stamp, "run_started_at": stamp, "updated_at": f"2026-12-28T{hour:02d}:10:00Z"}


def job(job_id, minutes, conclusion="success", label="ubuntu-latest", name="test", steps=True):
    return {"id": job_id, "name": name, "conclusion": conclusion, "run_attempt": 1, "labels": [label],
            "runner_name": "r", "created_at": "2026-12-28T01:00:00Z", "started_at": "2026-12-28T01:00:30Z",
            "completed_at": f"2026-12-28T01:{minutes:02d}:30Z",
            "steps": [{"name": "tests", "conclusion": conclusion}] if steps else []}


class MetricsTest(unittest.TestCase):
    def test_runner_minutes_are_weighted_by_the_stratum_population(self):
        runs = [run(i) for i in range(10)] + [run(20, "failure")]
        jobs = {0: [job(1, 2)], 1: [job(2, 4)], 20: [job(3, 10, "failure")]}
        total, unsampled = metrics.runner_minutes(runs, jobs)
        self.assertEqual(40, round(total["client-app.yml"]["linux"]))  # 10 x mean(2,4) + 1 x 10
        self.assertEqual(0, unsampled)

    def test_jobs_listed_again_by_a_rerun_count_once(self):
        again = dict(job(2, 5), run_attempt=2)
        self.assertEqual(1, len(metrics.executed_jobs([job(1, 5), again])))

    def test_rates_mttr_percentiles_and_readiness(self):
        runs = [run(1, "failure", hour=1), run(2, hour=3), run(3, attempt=2, hour=4),
                run(4, None, hour=5, status="queued"), run(5, "failure", path="beauty.yml", branch="x",
                                                           event="pull_request", sha="head")]
        result = metrics.compute(runs, {}, NOW, pulls=[{"number": 7, "head_sha": "head", "draft": False}],
                                 merged=[{"created_at": "2026-12-28T00:00:00Z", "merged_at": "2026-12-28T02:00:00Z"}])
        totals = result["totals"]
        self.assertEqual((0.5, 0.2), (totals["failure_rate"], totals["retry_rate"]))
        self.assertEqual(2.0, totals["mttr_hours_main"]["p50"])
        self.assertEqual(2.0, totals["pr_merge_hours"]["p50"])
        self.assertEqual([{"pull": 7, "draft": False, "failing": ["beauty.yml"]}], result["pr_blockers"])
        self.assertEqual([4], [h["run_id"] for h in result["hung_runs"]])
        self.assertEqual([], result["release_readiness"]["red_on_main"])
        self.assertEqual(1, result["schema_version"])
        json.dumps(result)
        self.assertIn("MTTR", metrics.markdown(result))
        self.assertEqual(2, metrics.percentile([1, 2, 3, 4], 0.5))

    def test_failure_classes_and_cancelled_workflows(self):
        runs = [run(1, "failure")]
        jobs = {1: [job(1, 1, "failure"), job(2, 1, "failure", steps=False, name="ios"),
                    job(3, 1, "cancelled", steps=False, name="other")]}
        note = "The job was not acquired by Runner of type hosted even after multiple attempts"
        result = metrics.classify_failures(runs, jobs, {1: "Some tests failed."}, {2: [note], 3: []})
        self.assertEqual({"TEST": 1, "RUNNER_CAPACITY": 1, "CANCELLED": 1}, result["by_class"])
        self.assertEqual(0.5, result["infrastructure_share"])

    def test_cache_hit_rate(self):
        logs = {1: "Cache restored successfully\nCache not found for input keys: x"}
        self.assertEqual(0.5, metrics.cache_hit_rate(logs)["hit_rate"])

    def test_sampling_takes_failures_first_within_budget(self):
        runs = [run(i, hour=i) for i in range(1, 6)] + [run(9, "failure")]
        self.assertEqual([9, 5], metrics_github.sample_runs(runs, 2))

    def test_unavailable_job_details_are_skipped_not_invented(self):
        class Broken:
            def get(self, path):
                raise metrics_github.ApiError("HTTP 503")
        self.assertEqual({}, metrics_github.fetch_jobs(Broken(), [1]))


class ComparisonTest(unittest.TestCase):
    def test_first_attempt_recovery_and_cancel_rates_against_the_baseline(self):
        runs = [run(1), run(2, attempt=2), run(3, "failure", attempt=2), run(4, "cancelled")]
        report = metrics.compute(runs, {}, metrics.parse("2026-12-31T00:00:00Z"))
        totals = report["totals"]
        self.assertEqual((0.333, 0.5, 0.25), tuple(round(totals[k], 3) for k in (
            "first_attempt_success_rate", "recovery_success_rate", "cancelled_rate")))
        baseline = json.loads(metrics.BASELINE.read_text())
        self.assertLessEqual(set(baseline["values"]), set(metrics.comparable(report)))
        text = metrics.comparison(report, baseline)
        self.assertIn("| recovery_success_rate | not measured | 0.5 |", text)
        self.assertIn("| mttr_p50_hours | 0.6 |", text)


class LogVisibilityTest(unittest.TestCase):
    def test_a_log_that_cannot_be_read_is_reported(self):
        class Denied:
            log_errors = []

            def text(self, path):
                raise metrics_github.ApiError(f"GET {path}: HTTP 403")

        self.assertEqual({}, metrics_github.fetch_logs(Denied(), [7]))
        self.assertEqual(["HTTP 403"], Denied.log_errors)
        warning = metrics.log_warning({"log_error": "HTTP 403", "logs_requested": 1})
        self.assertIn("HTTP 403", warning)
        self.assertEqual("", metrics.log_warning({"log_error": None, "logs_requested": 1}))


    def test_logs_with_terminal_escapes_are_read_on_a_newer_gh(self):
        commands = []

        def newer_gh(command, capture_output):
            commands.append(command)
            if "--allow-escape-sequences" not in command:
                return subprocess.CompletedProcess(command, 1, b"", b"pass --allow-escape-sequences to output it")
            return subprocess.CompletedProcess(command, 0, b"log", b"")

        self.assertEqual("log", metrics_github.GitHub("o/r", run=newer_gh).text("actions/jobs/7/logs"))
        self.assertEqual(2, len(commands))


if __name__ == "__main__":
    unittest.main()
