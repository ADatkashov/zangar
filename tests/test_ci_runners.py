"""Self-hosted runner templates: the untrusted-code boundary and hardening. No Docker needed."""
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

import yaml

RUNNERS = Path("infrastructure/runners")


def run(script, env, path_extra=None):
    base = {"PATH": os.environ["PATH"]}
    if path_extra:
        base["PATH"] = f"{path_extra}{os.pathsep}{base['PATH']}"
    return subprocess.run(["bash", str(RUNNERS / script)], env={**base, **env}, capture_output=True, text=True)


class UntrustedCodeBoundaryTest(unittest.TestCase):
    def test_no_workflow_of_this_public_repository_targets_a_self_hosted_runner(self):
        hosted = ("ubuntu-", "macos-", "windows-")
        for path in Path(".github/workflows").glob("*.yml"):
            for name, job in yaml.safe_load(path.read_text())["jobs"].items():
                if "uses" in job:
                    continue
                self.assertTrue(isinstance(job["runs-on"], str) and job["runs-on"].startswith(hosted),
                                f"{path}:{name} runs on {job['runs-on']!r}; see docs/ci-cd/RUNNER_ARCHITECTURE.md")

    def hook(self, event, ref="refs/heads/main", repository="o/r"):
        return run("job-started.sh", {"RUNNER_REPOSITORY": "o/r", "GITHUB_REPOSITORY": repository,
                                      "GITHUB_REF": ref, "GITHUB_EVENT_NAME": event}).returncode

    def test_job_hook_allows_only_trusted_main(self):
        for event in ("push", "workflow_dispatch", "schedule"):
            self.assertEqual(0, self.hook(event))
        for event in ("pull_request", "pull_request_target", "workflow_run", "issue_comment", ""):
            self.assertEqual(1, self.hook(event), event)
        self.assertEqual(1, self.hook("push", ref="refs/pull/7/merge"))
        self.assertEqual(1, self.hook("push", repository="someone/fork"))
        self.assertEqual(1, run("job-started.sh", {"GITHUB_EVENT_NAME": "push"}).returncode)


class EntrypointTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        for sub in ("bin", "dist", "work"):
            (self.root / sub).mkdir()
        self.executable("bin/id", "echo 1001")
        self.executable("dist/run.sh", 'echo "run $*"')
        self.executable("dist/config.sh", 'echo "config $*"')
        (self.root / "cred").write_text("one-time-value")

    def executable(self, name, body):
        path = self.root / name
        path.write_text(f"#!/bin/sh\n{body}\n")
        path.chmod(0o755)

    def start(self, **env):
        values = {"RUNNER_REPOSITORY": "o/r", "RUNNER_DIST": str(self.root / "dist"),
                  "RUNNER_DIR": str(self.root / "work"), "RUNNER_CREDENTIAL_FILE": str(self.root / "cred"),
                  "RUNNER_DOCKER_SOCKET": str(self.root / "no.sock"), **env}
        return run("entrypoint.sh", values, path_extra=self.root / "bin")

    def test_jit_config_runs_one_job(self):
        done = self.start()
        self.assertEqual(0, done.returncode, done.stderr)
        self.assertEqual("run --jitconfig one-time-value\n", done.stdout)

    def test_registration_token_registers_an_ephemeral_runner(self):
        done = self.start(RUNNER_CREDENTIAL_KIND="token")
        self.assertEqual(0, done.returncode, done.stderr)
        self.assertIn("--ephemeral", done.stdout)

    def test_refuses_reuse_root_bad_repository_and_missing_credential(self):
        self.assertEqual(0, self.start().returncode)
        self.assertIn("not empty", self.start().stderr)
        self.assertIn("OWNER/REPO", self.start(RUNNER_REPOSITORY="x").stderr)
        self.assertIn("missing", self.start(RUNNER_CREDENTIAL_FILE=str(self.root / "none")).stderr)
        self.executable("bin/id", "echo 0")
        self.assertIn("root", self.start().stderr)


class HardeningTest(unittest.TestCase):
    def test_compose_has_no_privileges_socket_or_host_mounts(self):
        compose = yaml.safe_load((RUNNERS / "compose.yaml").read_text())
        for name, service in compose["services"].items():
            self.assertEqual(["ALL"], service["cap_drop"], name)
            self.assertIn("no-new-privileges:true", service["security_opt"])
            self.assertTrue(service["read_only"])
            self.assertEqual("no", service["restart"])
            self.assertEqual(["/runner"], service["volumes"])  # anonymous: removed with the container
            for key in ("privileged", "network_mode", "devices", "ports", "pid"):
                self.assertNotIn(key, service)
            for limit in ("cpus", "mem_limit", "pids_limit"):
                self.assertIn(limit, service)
        self.assertNotIn("docker.sock", (RUNNERS / "compose.yaml").read_text())

    def test_image_is_pinned_verified_non_root_with_hook_and_healthcheck(self):
        text = (RUNNERS / "Dockerfile").read_text()
        self.assertRegex(text, r"FROM ubuntu:24\.04@sha256:[0-9a-f]{64}")
        for name in ("RUNNER_SHA256_X64", "RUNNER_SHA256_ARM64", "CMDLINE_TOOLS_SHA256"):
            self.assertRegex(text, rf"ARG {name}=[0-9a-f]{{64}}\n")
        self.assertEqual(text.count("sha256sum -c -"), 2)
        self.assertIn("ACTIONS_RUNNER_HOOK_JOB_STARTED=/usr/local/bin/job-started.sh", text)
        self.assertIn("HEALTHCHECK", text)
        self.assertEqual("USER runner", [line for line in text.splitlines() if line.startswith("USER ")][-1])

    def test_scripts_parse(self):
        for script in RUNNERS.glob("*.sh"):
            subprocess.run(["bash", "-n", str(script)], check=True)


if __name__ == "__main__":
    unittest.main()
