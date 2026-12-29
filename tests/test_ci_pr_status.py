"""PR report and release readiness: real git merges in a temporary repository, fake GitHub. No network."""
import os
import re
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from scripts.ci import pr_status as ps

REPO = "owner/repo"
ENV = {"GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_NOSYSTEM": "1", "GIT_AUTHOR_NAME": "t",
       "GIT_AUTHOR_EMAIL": "t@invalid", "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@invalid"}


class Repo:
    """main has a.txt and NEXT_TASK.md; branches are created from any ref."""

    def __init__(self, directory):
        self.path = Path(directory)
        self.git("init", "-q", "-b", "main")
        self.commit({"a.txt": "base\n", "NEXT_TASK.md": "base\n"})

    def git(self, *args):
        return subprocess.run(["git", "-C", str(self.path), *args], capture_output=True, text=True,
                              check=True).stdout.strip()

    def commit(self, files):
        for name, text in files.items():
            (self.path / name).write_text(text)
        self.git("add", "-A")
        self.git("commit", "-qm", "change")
        return self.git("rev-parse", "HEAD")

    def branch(self, name, files, start="main"):
        self.git("checkout", "-qb", name, start)
        sha = self.commit(files)
        self.git("checkout", "-q", "main")
        return sha


def pr(number, sha, ref, base="main", draft=False, fork=False):
    return {"number": number, "title": f"PR {number}", "draft": draft, "base": {"ref": base},
            "head": {"sha": sha, "ref": ref, "repo": {"full_name": "evil/fork" if fork else REPO}}}


def check(name, sha, conclusion="success", status="completed", ident=1, suite=1):
    return {"name": name, "head_sha": sha, "status": status, "conclusion": conclusion, "id": ident,
            "check_suite": {"id": suite}}


class GitHub:
    def __init__(self, main, prs, checks=None, threads=None, owner="User", app_conclusion="success",
                 artifacts=True, push_conclusion="success"):
        self.main, self.prs, self.checks, self.threads = main, prs, checks or {}, threads or {}
        self.owner, self.app_conclusion = owner, app_conclusion
        self.artifacts, self.push_conclusion = artifacts, push_conclusion
        self.paths = []

    def __call__(self, path, key=None):
        self.paths.append(path)
        route = path.split("?")[0].removeprefix(f"repos/{REPO}").strip("/")
        if route == "":
            return {"owner": {"type": self.owner}, "private": False}
        if route == "pulls":
            return self.prs
        if route == "commits/main":
            return {"sha": self.main}
        if route.endswith("/statuses"):
            return []
        if route.endswith("/check-runs"):
            return self.checks.get(route.split("/")[1], [])
        if route.endswith("/review_threads"):
            answer = self.threads.get(int(route.split("/")[1]), [])
            if isinstance(answer, Exception):
                raise answer
            return answer
        if route == "rules/branches/main":
            return []
        if route.endswith("/artifacts"):
            app = {"1": "client", "2": "business", "3": "pro", "4": "control"}[route.split("/")[2]]
            return [{"name": f"zangar-{app}-dev-apk", "expired": not self.artifacts}]
        if route.endswith("/runs"):
            workflow = route.split("/")[2]
            apps = [f"{a}-app.yml" for a in ps.APPS]
            conclusion = self.app_conclusion if workflow in apps else self.push_conclusion
            run_id = apps.index(workflow) + 1 if workflow in apps else 9
            return [{"id": run_id, "head_sha": self.main, "event": "push", "status": "completed",
                     "conclusion": conclusion, "run_number": 1, "run_attempt": 1, "created_at": "2026-01-01"}]
        raise AssertionError(path)


WORKFLOWS = {"architecture.yml": {True: {"push": None}}, "secret-scan.yml": {True: {"push": None}},
             "other.yml": {True: {"push": None}}, "manual.yml": {True: {"workflow_dispatch": None}}}


class PrStatusTest(unittest.TestCase):
    def setUp(self):
        patcher = mock.patch.dict(os.environ, ENV)
        patcher.start()
        self.addCleanup(patcher.stop)
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.repo = Repo(directory.name)
        self.git = ps.Git(directory.name)
        self.required = ps.required_checks()

    def green(self, sha):
        return [check(name, sha, ident=i) for i, name in enumerate(self.required, 1)]

    def collect(self, hub):
        return ps.collect(REPO, self.git, get=hub, fetch=False, workflows=WORKFLOWS)

    def test_required_checks_come_from_the_ruleset(self):
        self.assertIn("ci-gate", self.required)
        with self.assertRaises(ps.Unknown):
            ps.required_checks("does-not-exist.json")

    def test_conflicts_overlaps_order_and_handoff_only_conflicts(self):
        one = self.repo.branch("one", {"a.txt": "one\n", "NEXT_TASK.md": "one\n"})
        two = self.repo.branch("two", {"b.txt": "two\n", "NEXT_TASK.md": "two\n"})
        three = self.repo.branch("three", {"a.txt": "three\n"})
        hub = GitHub(self.repo.git("rev-parse", "main"), [pr(1, one, "one"), pr(2, two, "two"), pr(3, three, "three")],
                     checks={s: self.green(s) for s in (one, two, three)})
        report = self.collect(hub)
        pairs = {tuple(p["prs"]): p["conflicts"] for p in report["pairs"]}
        self.assertEqual({(1, 2): ["NEXT_TASK.md"], (1, 3): ["a.txt"]}, pairs)
        self.assertEqual([2, 3, 1], sorted(report["merge_order"] + list(report["blocked"]), key=[2, 3, 1].index))
        self.assertIn(1, report["blocked"])  # a real conflict is never ordered past
        self.assertEqual([2, 3], report["merge_order"])
        self.assertTrue(all(e["ready"] for e in report["prs"]))
        self.assertIn("does not enforce", ps.render(report))

    def test_handoff_only_conflict_is_ordered_with_a_note(self):
        one = self.repo.branch("one", {"NEXT_TASK.md": "one\n"})
        two = self.repo.branch("two", {"NEXT_TASK.md": "two\n"})
        report = self.collect(GitHub(self.repo.git("rev-parse", "main"), [pr(1, one, "one"), pr(2, two, "two")]))
        self.assertEqual([1, 2], report["merge_order"])
        self.assertIn("NEXT_TASK.md", report["merge_notes"][2])

    def test_stacked_pr_merges_after_its_base(self):
        base = self.repo.branch("base", {"b.txt": "1\n"})
        top = self.repo.branch("top", {"c.txt": "2\n"}, start="base")
        hub = GitHub(self.repo.git("rev-parse", "main"), [pr(1, top, "top", base="base"), pr(2, base, "base")])
        report = self.collect(hub)
        self.assertEqual([2, 1], report["merge_order"])
        self.assertEqual([2], report["prs"][0]["depends_on"])

    def test_readiness_fails_on_behind_stale_failing_threads_fork_and_unreadable_threads(self):
        head = self.repo.branch("one", {"b.txt": "1\n"})
        self.repo.commit({"c.txt": "newer main\n"})
        main = self.repo.git("rev-parse", "main")
        runs = self.green(head) + [check("unit", head, "cancelled", ident=20),
                                   check("old", "0" * 40, ident=21), check("slow", head, None, "queued", ident=22)]
        threads = {1: [{"resolved": False, "path": "b.txt"}, {"resolved": True, "path": "x"}],
                   2: ps.Unknown("no thread endpoint")}
        other = self.repo.branch("two", {"d.txt": "1\n"})
        report = self.collect(GitHub(main, [pr(1, head, "one"), pr(2, other, "two", fork=True)],
                                     checks={head: runs, other: self.green(other)}, threads=threads))
        first, second = report["prs"]
        self.assertEqual((1, ["unit"], ["old"], ["slow"], 1),
                         (first["behind"], first["failing"], first["stale"], first["pending"],
                          first["unresolved_count"]))
        self.assertFalse(first["ready"])
        self.assertFalse(second["ready"])
        self.assertTrue(second["fork"])
        self.assertTrue(second["errors"])

    def test_rerun_replaces_an_attempt_but_not_another_workflows_same_name(self):
        runs = [check("DEV APK", "s", "failure", ident=1, suite=1), check("DEV APK", "s", ident=2, suite=1),
                check("DEV APK", "s", "failure", ident=3, suite=2)]
        self.assertEqual(["DEV APK"], ps.judge_checks(runs, "s", [])["failing"])
        self.assertEqual([], ps.judge_checks(runs[:2], "s", [])["failing"])

    def test_commit_status_counts_and_supersedes_a_check_run_of_the_same_name(self):
        legacy = [check("ci-gate", "s", "failure")]
        newest_first = [{"id": 2, "context": "ci-gate", "state": "success"},
                        {"id": 1, "context": "ci-gate", "state": "failure"}]
        judged = ps.judge_checks(ps.with_statuses(legacy, newest_first, "s"), "s", ["ci-gate"])
        self.assertEqual(([], [], []), (judged["failing"], judged["pending"], judged["missing_required"]))
        waiting = ps.with_statuses([], [{"id": 3, "context": "ci-gate", "state": "pending"}], "s")
        self.assertEqual(["ci-gate"], ps.judge_checks(waiting, "s", [])["pending"])
        errored = ps.with_statuses([], [{"id": 4, "context": "ci-gate", "state": "error"}], "s")
        self.assertEqual(["ci-gate"], ps.judge_checks(errored, "s", [])["failing"])

    def test_release_requires_zero_prs_green_main_and_apks_of_that_commit(self):
        sha = self.repo.git("rev-parse", "main")
        ready = ps.readiness(GitHub(sha, []), REPO, sha, 0, WORKFLOWS)
        self.assertTrue(ready["ready"], ready)
        self.assertFalse(ps.readiness(GitHub(sha, []), REPO, sha, 1, WORKFLOWS)["ready"])
        red = ps.readiness(GitHub(sha, [], push_conclusion="failure"), REPO, sha, 0, WORKFLOWS)
        self.assertIn("main is not green at this commit", red["blockers"])
        for hub in (GitHub(sha, [], artifacts=False), GitHub(sha, [], app_conclusion="failure")):
            self.assertFalse(ps.readiness(hub, REPO, sha, 0, WORKFLOWS)["ready"])

    def test_apks_of_an_older_commit_do_not_count(self):
        sha = self.repo.git("rev-parse", "main")
        report = ps.readiness(GitHub("f" * 40, []), REPO, sha, 0, WORKFLOWS)
        self.assertFalse(report["ready"])

    def test_merge_queue_depends_on_an_organization_owner(self):
        self.assertFalse(ps.merge_queue(GitHub("x", [], owner="User"), REPO)["available"])
        self.assertTrue(ps.merge_queue(GitHub("x", [], owner="Organization"), REPO)["available"])

    def test_github_is_only_read_and_git_never_writes_a_ref(self):
        source = Path(ps.__file__).read_text()
        self.assertEqual(1, source.count('"gh"'))
        self.assertIn('["gh", "api", "-X", "GET"', source)
        used = set(re.findall(r'(?:self|git)\.run\("([\w-]+)"', source))
        self.assertLessEqual(used, {"merge-tree", "commit-tree", "rev-list", "diff", "merge-base", "fetch"})


if __name__ == "__main__":
    unittest.main()
