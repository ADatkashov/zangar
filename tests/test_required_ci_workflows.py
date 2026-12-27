import unittest

from scripts.required_ci_workflows import (
    judge, load_workflows, path_matches, required_workflows, wait)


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
        self.assertEqual(["always.yml", "client-app.yml", "ignore.yml"], got)

    def test_shared_package_requires_every_consumer(self):
        got = required_workflows(self.W, ["packages/zangar_push/lib/x.dart"])
        self.assertIn("client-app.yml", got)
        self.assertIn("pro-app.yml", got)

    def test_docs_only_skips_paths_ignore(self):
        self.assertEqual(["always.yml"], required_workflows(self.W, ["README.md"]))

    def test_dispatch_only_and_self_are_never_required(self):
        got = required_workflows(self.W, ["apps/zangar_client/a"])
        self.assertNotIn("manual.yml", got)
        self.assertNotIn("architecture.yml", got)

    def test_mobile_package_consumers(self):
        real = load_workflows()
        apps = {f"{role}-app.yml" for role in ("client", "business", "pro", "control")}
        self.assertEqual(apps, apps.intersection(required_workflows(real, ["packages/zangar_device/lib/x.dart"])))
        self.assertEqual({"client-app.yml", "pro-app.yml"},
                         apps.intersection(required_workflows(real, ["packages/zangar_calendar/ios/x.swift"])))

    def test_real_workflows_parse_and_client_depends_on_push(self):
        real = load_workflows()
        self.assertIn("client-app.yml", required_workflows(real, ["packages/zangar_push/pubspec.yaml"]))


def run(status="completed", conclusion="success", attempt=1, created="2026-01-01T00:00:00Z"):
    return {"status": status, "conclusion": conclusion, "run_attempt": attempt, "created_at": created}


class JudgeTest(unittest.TestCase):
    def test_states(self):
        self.assertEqual("missing", judge([])[0])
        self.assertEqual("pending", judge([run("in_progress", None)])[0])
        self.assertEqual("failed", judge([run(conclusion="cancelled")])[0])
        self.assertEqual("failed", judge([run(conclusion="skipped")])[0])
        self.assertEqual("success", judge([run()])[0])

    def test_rerun_supersedes_failed_attempt(self):
        self.assertEqual("success", judge([run(conclusion="failure"), run(attempt=2)])[0])
        self.assertEqual("failed", judge([run(), run(conclusion="failure", attempt=2)])[0])


class WaitTest(unittest.TestCase):
    def test_waits_then_passes(self):
        seq = [[], [run("in_progress", None)], [run()]]
        calls = iter(seq)
        ok, _ = wait("o/r", "sha", ["a.yml"], 100, 1,
                     fetch=lambda *a: next(calls), sleep=lambda s: None, now=lambda: 0)
        self.assertTrue(ok)

    def test_failure_returns_immediately(self):
        ok, st = wait("o/r", "sha", ["a.yml", "b.yml"], 100, 1,
                      fetch=lambda r, w, s: [run(conclusion="failure")] if w == "a.yml" else [],
                      sleep=lambda s: self.fail("must not sleep"), now=lambda: 0)
        self.assertFalse(ok)
        self.assertEqual("failed", st["a.yml"][0])

    def test_missing_at_deadline_fails_closed(self):
        t = iter(range(0, 1000, 60))
        ok, st = wait("o/r", "sha", ["a.yml"], 100, 1,
                      fetch=lambda *a: [], sleep=lambda s: None, now=lambda: next(t))
        self.assertFalse(ok)
        self.assertEqual("missing", st["a.yml"][0])


if __name__ == "__main__":
    unittest.main()
