"""Release/rollback behaviour of infrastructure/deploy, with stub docker and curl. No Docker needed."""
import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

DEPLOY = Path("infrastructure/deploy")
GOOD = "registry.example/zangar/beauty@sha256:" + "a" * 64
GOOD_2 = "registry.example/zangar/beauty@sha256:" + "b" * 64
BAD = "registry.example/zangar/beauty@sha256:" + "f" * 64

# docker records the image it was asked to run; curl reports healthy unless that image is BAD.
DOCKER = """#!/usr/bin/env bash
echo "$*" >>"$STUB/docker.log"
[[ $1 == pull && $2 == *missing* ]] && exit 1
[[ $1 == compose ]] && echo "$IMAGE" >"$STUB/running"
exit 0
"""
CURL = """#!/usr/bin/env bash
grep -q "sha256:ffff" "$STUB/running" && exit 22
exit 0
"""


class DeployTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        for name, body in (("docker", DOCKER), ("curl", CURL)):
            (self.root / name).write_text(body)
            (self.root / name).chmod(0o755)
        (self.root / "beauty.env").write_text("A=1\n")
        self.env = {"PATH": f"{self.root}{os.pathsep}{os.environ['PATH']}", "STUB": str(self.root),
                    "ZANGAR_STATE_DIR": str(self.root / "state"), "ZANGAR_ENV_DIR": str(self.root),
                    "ZANGAR_HEALTH_TIMEOUT": "1", "ZANGAR_HEALTH_INTERVAL": "1", "ZANGAR_HOST_IP": "10.1.2.3"}

    def deploy(self, *args):
        return subprocess.run(["bash", str(DEPLOY / "deploy.sh"), *args], env=self.env, capture_output=True, text=True)

    def running(self):
        return (self.root / "running").read_text().strip()

    def test_release_then_rollback(self):
        self.assertEqual(0, self.deploy("release", "beauty", GOOD).returncode)
        self.assertEqual(0, self.deploy("release", "beauty", GOOD_2).returncode)
        self.assertEqual(GOOD_2, self.running())
        self.assertEqual(0, self.deploy("rollback", "beauty").returncode)
        self.assertEqual(GOOD, self.running())

    def test_unhealthy_release_restores_the_previous_image_and_fails(self):
        self.deploy("release", "beauty", GOOD)
        result = self.deploy("release", "beauty", BAD)
        self.assertNotEqual(0, result.returncode)
        self.assertIn("restored the previous image", result.stderr)
        self.assertEqual(GOOD, self.running())
        self.assertIn(f"current={GOOD}", self.deploy("status", "beauty").stdout)

    def test_unhealthy_first_release_fails(self):
        result = self.deploy("release", "beauty", BAD)
        self.assertNotEqual(0, result.returncode)
        self.assertIn("no earlier release", result.stderr)

    def test_mutable_tags_and_unknown_services_are_refused(self):
        for args in (("release", "beauty", "registry.example/zangar/beauty:latest"), ("release", "nope", GOOD),
                     ("release", "beauty"), ("rollback", "beauty")):
            self.assertNotEqual(0, self.deploy(*args).returncode, args)
        self.assertFalse((self.root / "running").exists())

    def test_a_missing_image_changes_nothing(self):
        self.deploy("release", "beauty", GOOD)
        missing = "registry.example/missing@sha256:" + "c" * 64
        self.assertNotEqual(0, self.deploy("release", "beauty", missing).returncode)
        self.assertEqual(GOOD, self.running())

    def test_identity_gets_its_cluster_override(self):
        (self.root / "identity.env").write_text("A='1'\n")
        self.assertEqual(0, self.deploy("release", "identity", GOOD).returncode)
        self.assertIn("compose.identity.yaml", (self.root / "docker.log").read_text())

    def test_private_registry_login_happens_before_each_release(self):
        stub = self.root / "scripts"
        stub.mkdir()
        for name in ("deploy.sh", "compose.yaml", "services.conf"):
            (stub / name).write_bytes((DEPLOY / name).read_bytes())
            (stub / name).chmod(0o755)
        (stub / "registry-login.sh").write_text("#!/usr/bin/env bash\nexit 1\n")
        (stub / "registry-login.sh").chmod(0o755)
        (self.root / "beauty.env").write_text("A='1'\n")
        image = "registry.yandexcloud.kz/reg/beauty@sha256:" + "a" * 64
        result = subprocess.run(["bash", str(stub / "deploy.sh"), "release", "beauty", image], env=self.env,
                                capture_output=True, text=True)
        self.assertNotEqual(0, result.returncode)
        self.assertIn("cannot log in", result.stderr)

    def test_boot_releases_the_recorded_image(self):
        stub = self.root / "scripts"
        stub.mkdir()
        for name in ("boot.sh", "deploy.sh", "compose.yaml", "services.conf"):
            (stub / name).write_bytes((DEPLOY / name).read_bytes())
            (stub / name).chmod(0o755)
        (stub / "fetch-secrets.sh").write_text("#!/usr/bin/env bash\n[[ $2 == ok ]]\n")
        (stub / "fetch-secrets.sh").chmod(0o755)
        (self.root / "beauty.env").write_text(f"ZANGAR_IMAGE='{GOOD}'\n")
        result = subprocess.run(["bash", str(stub / "boot.sh"), "beauty=ok", "home-services=unset"], env={**self.env, "ZANGAR_RETRY_DELAY": "0"},
                                capture_output=True, text=True)
        self.assertEqual(1, result.returncode, "a service without secrets is reported")
        self.assertIn("no secrets for home-services", result.stdout)
        self.assertEqual(GOOD, self.running())

    def test_restore_does_not_keep_the_rejected_image_as_rollback_target(self):
        (self.root / "beauty.env").write_text("A='1'\n")
        for image in ("a", "b"):
            self.assertEqual(0, self.deploy("release", "beauty", f"registry.test/beauty@sha256:{image * 64}").returncode)
        older = "registry.test/beauty@sha256:" + "c" * 64
        self.assertEqual(0, self.deploy("restore", "beauty", "registry.test/beauty@sha256:" + "a" * 64, older).returncode)
        self.assertIn(older, self.deploy("status", "beauty").stdout)

    def test_releasing_one_service_uses_only_its_compose_project(self):
        self.deploy("release", "beauty", GOOD)
        compose = [line for line in (self.root / "docker.log").read_text().splitlines() if line.startswith("compose")]
        self.assertTrue(compose and all("-p zangar-beauty " in line for line in compose))


class FetchSecretsTest(unittest.TestCase):
    def fetch(self, entries):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            payload = root / "payload.json"
            payload.write_text(json.dumps({"entries": entries}))
            curl = root / "curl"
            curl.write_text('#!/usr/bin/env bash\nif [[ "$*" == *169.254* ]]; then echo \'{"access_token":"t"}\';'
                            f' else cat >/dev/null; cat {payload}; fi\n')
            curl.chmod(0o755)
            env = {"PATH": f"{root}{os.pathsep}{os.environ['PATH']}", "ZANGAR_ENV_DIR": str(root / "env")}
            result = subprocess.run(["bash", str(DEPLOY / "fetch-secrets.sh"), "beauty", "e6qabc"], env=env,
                                    capture_output=True, text=True)
            target = root / "env" / "beauty.env"
            written = target.read_text() if target.exists() else None
            mode = target.stat().st_mode & 0o777 if target.exists() else None
            return result, written, mode

    def test_writes_a_private_env_file_without_printing_values(self):
        result, written, mode = self.fetch([{"key": "DB_PASSWORD", "textValue": "s3cret value"}])
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertEqual("DB_PASSWORD='s3cret value'\n", written)
        self.assertEqual(0o600, mode)
        self.assertNotIn("s3cret", result.stdout + result.stderr)

    def test_rejects_entries_that_could_inject_variables(self):
        for entry in ({"key": "DB_PASSWORD", "textValue": "a\nPATH=/x"}, {"key": "bad key", "textValue": "a"}):
            result, written, _ = self.fetch([entry])
            self.assertNotEqual(0, result.returncode)
            self.assertIsNone(written)


class GitLabHostScriptsTest(unittest.TestCase):
    def test_runner_config_keeps_the_hardened_template_and_hides_the_token(self):
        with tempfile.TemporaryDirectory() as tmp:
            token = Path(tmp, "token")
            token.write_text("glrt-test_token\n")
            out = Path(tmp, "cfg")
            result = subprocess.run(["bash", "infrastructure/gitlab/runner/configure.sh", "https://gitlab.example.kz",
                                     str(token), str(out), "10.90.0.10"], capture_output=True, text=True)
            self.assertEqual(0, result.returncode, result.stderr)
            config = (out / "config.toml").read_text()
            self.assertEqual(0o600, (out / "config.toml").stat().st_mode & 0o777)
            for expected in ('url = "https://gitlab.example.kz"', 'token = "glrt-test_token"', "privileged = false",
                             'extra_hosts = ["gitlab.example.kz:10.90.0.10", "registry.gitlab.example.kz:10.90.0.10"]'):
                self.assertIn(expected, config)
            self.assertNotIn("glrt-", result.stdout + result.stderr)

    def test_backup_needs_an_encryption_key(self):
        result = subprocess.run(["bash", "infrastructure/gitlab/server/backup.sh"], env={"PATH": os.environ["PATH"]},
                                capture_output=True, text=True)
        self.assertNotEqual(0, result.returncode)

    def test_gitlab_image_is_pinned_by_digest(self):
        for name in ("server", "runner"):
            self.assertRegex(Path(f"infrastructure/gitlab/{name}/compose.yaml").read_text(), r"@sha256:[0-9a-f]{64}")


if __name__ == "__main__":
    unittest.main()
