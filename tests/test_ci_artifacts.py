import importlib.util
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "scripts/ci/artifacts.py"
spec = importlib.util.spec_from_file_location("artifacts", SCRIPT)
artifacts = importlib.util.module_from_spec(spec)
spec.loader.exec_module(artifacts)

COMMIT = "1" * 40


class ArtifactTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.dir = Path(tmp.name)  # not a git checkout, as in a download job
        self.apk = self.dir / "app.apk"
        self.apk.write_bytes(b"apk bytes")
        self.manifest = self.dir / "release-manifest.json"

    def create(self, output=None, files=None, commit=COMMIT, environment="dev", env=None, source=None):
        return artifacts.create(output or self.manifest, files or [self.apk], "client", "1.0.0+7", environment,
                                commit, None, source or self.dir,
                                {"GITHUB_RUN_ID": "42", "SOURCE_DATE_EPOCH": "0"} if env is None else env)

    def refused(self, text, call, *args, **kwargs):
        with self.assertRaisesRegex(artifacts.ArtifactError, text):
            call(*args, **kwargs)

    def test_round_trip(self):
        manifest = self.create()
        self.assertEqual(("client", COMMIT, "42", "1970-01-01T00:00:00Z"),
                         (manifest["component"], manifest["commit"], manifest["run_id"], manifest["built_at"]))
        artifacts.verify([self.manifest], commit=COMMIT, component="client", environment="dev", exact=True)

    def test_gitlab_variables(self):
        manifest = self.create(commit=None, env={"CI_COMMIT_SHA": COMMIT, "CI_PIPELINE_ID": "9"})
        self.assertEqual((COMMIT, "9"), (manifest["commit"], manifest["run_id"]))

    def test_corrupted_truncated_or_missing_files_are_refused(self):
        self.create()
        for content in (b"apk bytez", b"apk"):
            self.apk.write_bytes(content)
            self.refused("corrupted", artifacts.verify, [self.manifest])
        self.apk.unlink()
        self.refused("missing", artifacts.verify, [self.manifest])

    def test_mixed_commits_and_wrong_expectations_are_refused(self):
        self.create()
        other = self.dir / "other.json"
        ipa = self.dir / "app.ipa"
        ipa.write_bytes(b"ipa")
        self.create(output=other, files=[ipa], commit="2" * 40)
        self.refused("mixed commits", artifacts.verify, [self.manifest, other])
        self.refused("expected", artifacts.verify, [self.manifest], commit="2" * 40)
        self.refused("expected", artifacts.verify, [self.manifest], environment="prod")

    def test_commit_must_be_the_checked_out_source(self):
        def git(*args):
            return subprocess.run(["git", "-C", str(self.dir), "-c", "user.email=t@example.com", "-c", "user.name=t",
                                   "-c", "commit.gpgsign=false", *args], check=True, capture_output=True, text=True).stdout.strip()
        git("init", "-q")
        git("commit", "-q", "--allow-empty", "-m", "a")
        self.refused("not the checked out source", self.create)
        self.assertEqual(git("rev-parse", "HEAD"), self.create(commit=None)["commit"])

    def test_bad_input_is_refused(self):
        empty = self.dir / "empty"
        empty.touch()
        self.refused("non-empty", self.create, files=[empty])
        self.refused("outside", self.create, output=self.dir / "sub" / "m.json")
        self.refused("twice", self.create, files=[self.apk, self.apk])
        self.refused("SHA", self.create, commit="abc123")
        self.refused("run id", self.create, env={})
        self.refused("environment", self.create, environment="qa")

    def test_tampered_manifest_paths_and_unlisted_files_are_refused(self):
        self.create()
        (self.dir / "extra.bin").write_bytes(b"x")
        self.refused("not listed", artifacts.verify, [self.manifest], exact=True)
        data = json.loads(self.manifest.read_text())
        data["files"][0]["path"] = "../app.apk"
        self.manifest.write_text(json.dumps(data))
        self.refused("unsafe", artifacts.verify, [self.manifest])
        data["files"] = []
        self.manifest.write_text(json.dumps(data))
        self.refused("no files", artifacts.verify, [self.manifest])

    def test_command_line(self):
        run = lambda *args: subprocess.run([sys.executable, str(SCRIPT), *args], cwd=self.dir, capture_output=True, text=True)
        made = run("create", "--component", "client", "--version", "1.0.0", "--environment", "dev",
                   "--commit", COMMIT, "--run-id", "1", "app.apk")
        self.assertEqual(0, made.returncode, made.stderr)
        self.assertEqual(0, run("verify", "release-manifest.json", "--commit", COMMIT).returncode)
        self.apk.write_bytes(b"changed")
        self.assertEqual(1, run("verify", "release-manifest.json").returncode)



class AppWorkflowTest(unittest.TestCase):
    def test_every_app_apk_carries_a_manifest_that_is_verified_before_the_emulator(self):
        for app in ("client", "business", "pro", "control"):
            text = (ROOT / f".github/workflows/{app}-app.yml").read_text()
            self.assertIn(f"--component {app} --environment dev", text)
            self.assertIn(f"flutter-apk/release-manifest.json", text)
            self.assertLess(text.index("artifacts.py verify apk/release-manifest.json"), text.index("emulator-smoke.sh apk")
                            if "emulator-smoke.sh apk" in text else text.index("adb install -r apk"))


if __name__ == "__main__":
    unittest.main()
