"""Planted-secret tests for the secret scan. Secrets are generated at run time, never written into the repository."""
import importlib.util
import io
import os
import secrets
import shutil
import string
import subprocess
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("secret_scan", ROOT / "scripts/ci/secret_scan.py")
secret_scan = importlib.util.module_from_spec(spec)
spec.loader.exec_module(secret_scan)
GITLEAKS = os.environ.get("GITLEAKS_BIN") or shutil.which("gitleaks")


def fake_token():
    alphabet = string.ascii_letters + string.digits
    return "gh" + "p_" + "".join(secrets.choice(alphabet) for _ in range(36))


class Repo:
    def __init__(self, path):
        self.path = Path(path)
        self.git("init", "-q", "-b", "main")
        for key, value in (("user.email", "t@example.com"), ("user.name", "t"), ("commit.gpgsign", "false")):
            self.git("config", key, value)
        self.base = self.commit("readme", "hello\n")

    def git(self, *args, check=True):
        return subprocess.run(["git", "-C", str(self.path), *args], capture_output=True, text=True,
                              check=check).stdout.strip()

    def commit(self, name, content):
        (self.path / name).write_text(content)
        self.git("add", "-A")
        self.git("commit", "-qm", name)
        return self.git("rev-parse", "HEAD")


class RepoTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.repo = Repo(tmp.name)

    def run_scan(self, mode, base=None, head=None, gitleaks=GITLEAKS, repo=None):
        args = ["--mode", mode, "--repo", str(repo or self.repo.path), "--gitleaks", gitleaks or "gitleaks"]
        args += (["--base", base] if base is not None else []) + (["--head", head] if head else [])
        out = io.StringIO()
        with redirect_stdout(out), redirect_stderr(out):
            code = secret_scan.main(args)
        return code, out.getvalue()


class FailClosedTest(RepoTest):
    def test_a_range_that_cannot_be_computed_is_a_failure(self):
        for base in (None, "", "0" * 40, "main", "a" * 40):
            code, out = self.run_scan("pr", base, self.repo.base, gitleaks="/bin/true")
            self.assertEqual(2, code, f"{base!r}: {out}")

    def test_shallow_clone_is_a_failure(self):
        self.repo.commit("second", "x\n")
        with tempfile.TemporaryDirectory() as tmp:
            subprocess.run(["git", "clone", "-q", "--depth", "1", f"file://{self.repo.path}", tmp], check=True)
            code, out = self.run_scan("main", repo=tmp, gitleaks="/bin/true")
        self.assertEqual(2, code, out)
        self.assertIn("shallow", out)

    def test_a_scanner_that_dies_or_logs_an_error_is_a_failure(self):
        fake = self.repo.path.parent / f"{self.repo.path.name}-fake"
        self.addCleanup(lambda: fake.unlink(missing_ok=True))
        for body in ("exit 1", "echo '1:00PM ERR failed to scan Git repository' >&2; exit 0"):
            fake.write_text(f"#!/bin/sh\n{body}\n")
            fake.chmod(0o755)
            code, out = self.run_scan("main", gitleaks=str(fake))
            self.assertEqual(2, code, out)


@unittest.skipUnless(GITLEAKS, "gitleaks not installed (the Secret Scan job runs these with GITLEAKS_BIN)")
class PlantedSecretTest(RepoTest):
    def leak(self, name="config.txt"):
        token = fake_token()
        return token, self.repo.commit(name, f'token = "{token}"\n')

    def branch(self, name, start="main"):
        self.repo.git("checkout", "-q", "-b", name, start)

    def assert_blocked(self, result, token):
        code, out = result
        self.assertEqual(1, code, out)
        self.assertIn("github-pat", out)
        self.assertNotIn(token, out)

    def test_secret_in_a_pull_request_blocks_even_after_it_is_removed(self):
        self.branch("feature")
        token, _ = self.leak()
        head = self.repo.commit("config.txt", "removed\n")
        self.assert_blocked(self.run_scan("pr", self.repo.base, head), token)

    def test_unrelated_branch_does_not_block_a_pull_request_but_fails_the_audit(self):
        self.branch("leaky")
        token, _ = self.leak()
        self.branch("feature")
        head = self.repo.commit("code", "ok\n")
        self.assertEqual(0, self.run_scan("pr", self.repo.base, head)[0])
        self.assertEqual(0, self.run_scan("main", head=self.repo.base)[0])
        self.assert_blocked(self.run_scan("audit"), token)

    def test_secret_in_main_history_fails_main(self):
        token, _ = self.leak()
        head = self.repo.commit("config.txt", "removed\n")
        self.assert_blocked(self.run_scan("main", head=head), token)

    def test_secret_already_in_the_tree_blocks(self):
        token, base = self.leak()
        self.branch("feature")
        head = self.repo.commit("code", "ok\n")
        self.assert_blocked(self.run_scan("pr", base, head), token)

    def test_secret_typed_into_a_merge_resolution_blocks(self):
        self.branch("feature")
        self.repo.commit("readme", "feature\n")
        self.repo.git("checkout", "-q", "main")
        base = self.repo.commit("readme", "main\n")
        self.repo.git("checkout", "-q", "feature")
        self.repo.git("merge", "-q", "main", check=False)
        token, _ = self.leak("readme")
        head = self.repo.commit("readme", "resolved\n")  # gone from the tree, only the merge commit has it
        self.assert_blocked(self.run_scan("pr", base, head), token)

    def test_export_ignore_and_diff_attributes_do_not_hide_a_file(self):
        self.branch("feature")
        self.repo.commit(".gitattributes", "config.txt export-ignore -diff\n")
        token, head = self.leak()
        self.assert_blocked(self.run_scan("pr", self.repo.base, head), token)


if __name__ == "__main__":
    unittest.main()
