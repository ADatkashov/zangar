import base64
import unittest

from scripts.required_ci_workflows import (
    GitHub, aggregate, evaluate, gate_main_commit, gate_pull_requests, load_workflows, path_matches,
    required_for_change, required_workflows, run_state)


def wf(pr):
    return {True: {"pull_request": pr, "workflow_dispatch": None}}


class GlobTest(unittest.TestCase):
    def test_double_star_crosses_directories(self):
        self.assertTrue(path_matches("apps/zangar_client/lib/a/b.dart", ["apps/zangar_client/**"]))

    def test_single_star_stays_in_segment(self):
        self.assertFalse(path_matches("scripts/a/b.py", ["scripts/*.py"]))
        self.assertTrue(path_matches("scripts/a.py", ["scripts/*.py"]))

    def test_prefix_is_not_a_substring_match(self):
        self.assertFalse(path_matches("apps/zangar_client_x/a", ["apps/zangar_client/**"]))

    def test_negation_is_ordered(self):
        pats = ["docs/**", "!docs/private/**"]
        self.assertTrue(path_matches("docs/a.md", pats))
        self.assertFalse(path_matches("docs/private/a.md", pats))


class RequiredTest(unittest.TestCase):
    W = {
        "client-app.yml": wf({"paths": ["apps/zangar_client/**", "packages/zangar_push/**"]}),
        "pro-app.yml": wf({"paths": ["apps/zangar_pro/**", "packages/zangar_push/**"]}),
        "always.yml": wf({}),
        "ignore.yml": wf({"paths-ignore": ["**.md"]}),
        "manual.yml": {True: {"workflow_dispatch": None}},
        "architecture.yml": wf({}),
    }

    def test_only_affected_plus_unfiltered(self):
        got = required_workflows(self.W, ["apps/zangar_client/lib/main.dart"])
        self.assertEqual(["always.yml", "architecture.yml", "client-app.yml", "ignore.yml"], got)

    def test_shared_package_requires_every_consumer(self):
        got = required_workflows(self.W, ["packages/zangar_push/lib/x.dart"])
        self.assertIn("client-app.yml", got)
        self.assertIn("pro-app.yml", got)

    def test_docs_only_skips_paths_ignore(self):
        self.assertEqual(["always.yml", "architecture.yml"], required_workflows(self.W, ["README.md"]))

    def test_architecture_is_required_like_any_other(self):
        self.assertIn("architecture.yml", required_workflows(self.W, ["README.md"]))

    def test_dispatch_only_is_never_required(self):
        self.assertNotIn("manual.yml", required_workflows(self.W, ["apps/zangar_client/a"]))

    def test_mobile_package_consumers(self):
        real = load_workflows()
        apps = {f"{role}-app.yml" for role in ("client", "business", "pro", "control")}
        self.assertEqual(apps, apps.intersection(required_workflows(real, ["packages/zangar_device/lib/x.dart"])))
        self.assertEqual({"client-app.yml", "pro-app.yml"},
                         apps.intersection(required_workflows(real, ["packages/zangar_calendar/ios/x.swift"])))

    def test_real_workflows_parse_and_client_depends_on_push(self):
        real = load_workflows()
        self.assertIn("client-app.yml", required_workflows(real, ["packages/zangar_push/pubspec.yaml"]))


SHA = "a" * 40


def run(name="a.yml", status="completed", conclusion="success", attempt=1, number=1, sha=SHA,
        event="pull_request", run_id=1):
    return {"id": run_id, "path": f".github/workflows/{name}", "status": status, "conclusion": conclusion,
            "run_attempt": attempt, "run_number": number, "head_sha": sha, "event": event,
            "created_at": "2026-01-01T00:00:00Z"}


def state_of(runs, required=("a.yml",), infrastructure=False):
    states = evaluate(list(required), runs, SHA, is_infrastructure=lambda r: infrastructure)
    return states["a.yml"][0], aggregate(states)[0]


class StateModelTest(unittest.TestCase):
    def test_every_state_and_resulting_status(self):
        self.assertEqual(("SUCCESS", "success"), state_of([run()]))
        self.assertEqual(("MISSING", "pending"), state_of([]))
        self.assertEqual(("QUEUED", "pending"), state_of([run(status="queued", conclusion=None)]))
        self.assertEqual(("QUEUED", "pending"), state_of([run(conclusion="action_required")]))
        self.assertEqual(("IN_PROGRESS", "pending"), state_of([run(status="in_progress", conclusion=None)]))
        self.assertEqual(("FAILURE", "failure"), state_of([run(conclusion="failure")]))
        self.assertEqual(("SKIPPED", "failure"), state_of([run(conclusion="skipped")]))
        self.assertEqual(("CANCELLED", "error"), state_of([run(conclusion="cancelled")]))
        self.assertEqual(("TIMED_OUT", "error"), state_of([run(conclusion="timed_out")]))
        self.assertEqual(("FAILURE", "failure"), state_of([run(conclusion="stale")]))

    def test_infrastructure_failure_still_blocks(self):
        self.assertEqual(("INFRASTRUCTURE_FAILURE", "error"),
                         state_of([run(conclusion="failure")], infrastructure=True))

    def test_successful_rerun_replaces_the_failed_attempt(self):
        self.assertEqual("success", state_of([run(conclusion="failure"), run(attempt=2)])[1])
        self.assertEqual("failure", state_of([run(), run(conclusion="failure", attempt=2)])[1])

    def test_newer_run_wins_over_older_rerun(self):
        runs = [run(number=1, attempt=5), run(number=2, conclusion="failure", run_id=2)]
        self.assertEqual("failure", state_of(runs)[1])

    def test_other_sha_and_other_event_are_ignored(self):
        self.assertEqual("MISSING", state_of([run(sha="b" * 40)])[0])
        self.assertEqual("MISSING", state_of([run(event="workflow_dispatch")])[0])
        self.assertEqual("MISSING", state_of([run(event="push")])[0])

    def test_a_code_failure_outranks_waiting_and_infrastructure(self):
        states = {"a.yml": ("FAILURE", None), "b.yml": ("TIMED_OUT", None), "c.yml": ("QUEUED", None)}
        self.assertEqual("failure", aggregate(states)[0])
        self.assertLessEqual(len(aggregate(states)[1]), 140)

    def test_unknown_conclusion_never_succeeds(self):
        self.assertEqual("FAILURE", run_state(run(conclusion="something_new")))


def entry(filename, status="modified", **more):
    return {"filename": filename, "status": status, **more}


class RequiredForChangeTest(unittest.TestCase):
    TRUSTED = {"client.yml": wf({"paths": ["apps/client/**"]}), "old.yml": wf({"paths": ["apps/client/**"]})}

    def test_change_cannot_drop_a_check_by_narrowing_its_filter(self):
        proposed = {"client.yml": wf({"paths": ["nothing/**"]})}
        self.assertIn("client.yml", required_for_change(self.TRUSTED, proposed, [entry("apps/client/a")]))

    def test_new_workflow_in_the_change_is_required(self):
        proposed = {"new.yml": wf({"paths": ["apps/client/**"]})}
        self.assertIn("new.yml", required_for_change(self.TRUSTED, proposed, [entry("apps/client/a")]))

    def test_deleted_workflow_is_not_required(self):
        files = [entry("apps/client/a"), entry(".github/workflows/old.yml", "removed")]
        self.assertEqual(["client.yml"], required_for_change(self.TRUSTED, {}, files))

    def test_rename_out_of_a_path_still_requires(self):
        files = [entry("elsewhere/a", "renamed", previous_filename="apps/client/a")]
        self.assertIn("client.yml", required_for_change(self.TRUSTED, {}, files))

    def test_truncated_file_list_requires_everything(self):
        self.assertEqual(["client.yml", "old.yml"],
                         required_for_change(self.TRUSTED, {}, [entry("README.md")], truncated=True))


class FakeGitHub(GitHub):
    def __init__(self, runs, files, jobs=(), statuses=()):
        super().__init__("o/r", sleep=lambda s: None)
        self.data = {"runs": runs, "files": files, "jobs": list(jobs), "statuses": list(statuses)}
        self.posted = []

    def call(self, path, method="GET", fields=None, attempts=4):
        if method == "POST":
            self.posted.append(fields)
            return {}
        if path.endswith("/statuses"):
            return self.data["statuses"]
        if path.endswith("/files"):
            return self.data["files"]
        if path == "actions/runs":
            return {"workflow_runs": self.data["runs"]}
        if path.endswith("/jobs"):
            return {"jobs": self.data["jobs"]}
        if path.startswith("contents/"):
            return {"content": base64.b64encode(b"on: pull_request").decode()}
        if path.startswith("commits/"):
            return {"files": self.data["files"]}
        raise AssertionError(path)


class GateTest(unittest.TestCase):
    TRUSTED = {"a.yml": wf({"paths": ["src/**"]})}
    PULL = {"number": 1, "head": {"sha": SHA}, "changed_files": 1}

    def gate(self, github):
        return gate_pull_requests(github, [self.PULL], self.TRUSTED, "url", out=lambda text: None)

    def test_green_then_status_is_not_reposted(self):
        github = FakeGitHub([run()], [entry("src/a")])
        self.assertEqual("success", self.gate(github))
        self.assertEqual("ci-gate", github.posted[0]["context"])
        again = FakeGitHub([run()], [entry("src/a")],
                           statuses=[{"context": "ci-gate", "state": "success",
                                      "description": github.posted[0]["description"]}])
        self.gate(again)
        self.assertEqual([], again.posted)

    def test_job_that_never_got_a_runner_is_infrastructure(self):
        github = FakeGitHub([run(conclusion="failure")], [entry("src/a")],
                            jobs=[{"conclusion": "cancelled", "steps": []}])
        self.assertEqual("error", self.gate(github))

    def test_job_that_ran_and_failed_is_a_code_failure(self):
        github = FakeGitHub([run(conclusion="failure")], [entry("src/a")],
                            jobs=[{"conclusion": "failure", "steps": [{"name": "test"}]},
                                  {"conclusion": "cancelled", "steps": []}])
        self.assertEqual("failure", self.gate(github))

    def test_old_polling_job_alone_does_not_fail_the_new_gate(self):
        trusted = {"architecture.yml": wf({})}
        for jobs, expected in (([{"name": "ci-gate", "conclusion": "failure", "steps": [{}]}], "success"),
                               ([{"name": "ci-gate", "conclusion": "failure", "steps": [{}]},
                                 {"name": "registry", "conclusion": "failure", "steps": [{}]}], "failure")):
            github = FakeGitHub([run("architecture.yml", conclusion="failure")], [entry("x")], jobs=jobs)
            self.assertEqual(expected, gate_pull_requests(github, [self.PULL], trusted, "u", out=lambda t: None))

    def test_a_change_to_the_old_gate_workflow_gets_no_pass_for_a_job_named_ci_gate(self):
        trusted = {"architecture.yml": wf({})}
        github = FakeGitHub([run("architecture.yml", conclusion="failure")],
                            [entry(".github/workflows/architecture.yml")],
                            jobs=[{"name": "ci-gate", "conclusion": "failure", "steps": [{}]}])
        self.assertEqual("failure", gate_pull_requests(github, [self.PULL], trusted, "u", out=lambda t: None))

    def test_main_gate_judges_every_push_run_started_for_the_commit(self):
        trusted = {"a.yml": {True: {"push": {"branches": ["main"], "paths": ["src/**"]}}}}
        github = FakeGitHub([{**run(event="push", conclusion="failure"), "head_branch": "main"}], [entry("docs/x.md")],
                            jobs=[{"name": "t", "conclusion": "failure", "steps": [{}]}])
        self.assertEqual("failure", gate_main_commit(github, SHA, trusted, "url", out=lambda t: None))

    def test_a_renamed_workflow_is_not_required_under_its_old_name(self):
        renamed = entry(".github/workflows/b.yml", "renamed", previous_filename=".github/workflows/a.yml")
        trusted = {"a.yml": wf({"paths": [".github/workflows/a.yml"]})}
        self.assertNotIn("a.yml", required_for_change(trusted, {}, [renamed]))

    def test_an_unreadable_workflow_fails_its_change_and_nothing_else(self):
        class Broken(FakeGitHub):
            def call(self, path, *args, **kwargs):
                if path.startswith("contents/"):
                    return {"content": base64.b64encode(b"a: [").decode()}
                return super().call(path, *args, **kwargs)

        self.assertEqual("failure", self.gate(Broken([], [entry(".github/workflows/x.yml")])))

    def test_unaffected_change_passes_without_runs(self):
        self.assertEqual("success", self.gate(FakeGitHub([], [entry("README.md")])))

    def test_affected_without_a_run_stays_pending(self):
        self.assertEqual("pending", self.gate(FakeGitHub([], [entry("src/a")])))

    def test_main_commit_uses_push_runs_and_its_own_context(self):
        trusted = {"a.yml": {True: {"push": {"branches": ["main"], "paths": ["src/**"]}}}}
        github = FakeGitHub([run(event="push")], [entry("src/a")])
        self.assertEqual("success", gate_main_commit(github, SHA, trusted, "url", out=lambda t: None))
        self.assertEqual("main-gate", github.posted[0]["context"])


class Result:
    def __init__(self, code, out="", err=""):
        self.returncode, self.stdout, self.stderr = code, out, err


class ApiTest(unittest.TestCase):
    def client(self, results):
        calls, pauses = iter(results), []
        return GitHub("o/r", sleep=pauses.append, run=lambda *a, **k: next(calls)), pauses

    def test_temporary_outage_is_retried_with_backoff(self):
        github, pauses = self.client([Result(1, err="HTTP 502"), Result(1, err="timeout"), Result(0, "{}")])
        self.assertEqual({}, github.call("x"))
        self.assertEqual([2, 4], pauses)

    def test_lasting_outage_raises_instead_of_passing(self):
        github, pauses = self.client([Result(1, err="HTTP 503")] * 4)
        with self.assertRaises(RuntimeError):
            github.call("x")
        self.assertEqual(3, len(pauses))

    def test_permanent_error_is_not_retried(self):
        github, pauses = self.client([Result(1, err="HTTP 404")])
        with self.assertRaises(RuntimeError):
            github.call("x")
        self.assertEqual([], pauses)


class GateWorkflowTest(unittest.TestCase):
    def setUp(self):
        self.workflows = load_workflows()
        self.gate = self.workflows["ci-gate.yml"]

    def test_every_pull_request_workflow_wakes_the_gate(self):
        watched = set(self.gate[True]["workflow_run"]["workflows"])
        names = [w["name"] for w in self.workflows.values()]
        self.assertEqual(len(names), len(set(names)), "workflow names must be unique")
        for file, workflow in self.workflows.items():
            on = workflow.get(True, workflow.get("on"))
            if isinstance(on, dict) and "pull_request" in on:
                self.assertIn(workflow["name"], watched, f"add {file} to ci-gate.yml workflow_run")

    def test_gate_never_checks_out_pull_request_code(self):
        job = self.gate["jobs"]["evaluate"]
        checkout = [s for s in job["steps"] if s.get("uses", "").startswith("actions/checkout@")]
        self.assertEqual(["${{ github.event.repository.default_branch }}"],
                         [s["with"]["ref"] for s in checkout])
        self.assertFalse(checkout[0]["with"]["persist-credentials"])
        read_only = {"contents": "read", "actions": "read", "pull-requests": "read"}
        self.assertEqual(read_only, self.gate["permissions"])
        self.assertEqual({**read_only, "statuses": "write"}, job["permissions"])


if __name__ == "__main__":
    unittest.main()
