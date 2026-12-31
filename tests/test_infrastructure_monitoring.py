"""The monitoring host's target generator and release (infrastructure/deploy), with stubbed cloud and SSH."""
import json
import os
import subprocess
import tarfile
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEPLOY = ROOT / "infrastructure/deploy"


class Sandbox(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        (self.root / "bin").mkdir()
        (self.root / "targets").mkdir()

    def stub(self, name, body):
        path = self.root / "bin" / name
        path.write_text("#!/usr/bin/env bash\nset -eu\n" + body)
        path.chmod(0o755)

    def run_script(self, *args, **env):
        path = f"{self.root / 'bin'}:{os.environ['PATH']}"
        return subprocess.run(["bash", *map(str, args)], capture_output=True, text=True,
                              env={**os.environ, "PATH": path, "STUB": str(self.root), **env})


class TargetsTest(Sandbox):
    def generate(self, **env):
        host = lambda ip, status: {"status": status, "networkInterfaces": [{"primaryV4Address": {"address": ip}}]}
        (self.root / "page1").write_text(json.dumps(
            {"instances": [host("10.0.1.1", "RUNNING_ACTUAL"), host("10.0.1.9", "DELETED")], "nextPageToken": "n2"}))
        (self.root / "page2").write_text(json.dumps({"instances": [host("10.0.1.2", "CHECKING_HEALTH")]}))
        self.stub("curl", '''
url=${!#}
if [[ $url == *computeMetadata* ]]; then echo '{"access_token": "t0ken"}'; exit 0; fi
cat >/dev/null
echo "$@" >> "$STUB/curl.log"
[[ $url == */broken/* ]] && exit 22
if [[ $url == *pageToken=n2 ]]; then cat "$STUB/page2"; else cat "$STUB/page1"; fi
''')
        return self.run_script(DEPLOY / "monitoring-targets.sh", self.root / "targets",
                               **{"ZANGAR_GROUPS": "apps=abc identity=def", **env})

    def targets(self, name):
        return [t for group in json.loads((self.root / "targets" / name).read_text()) for t in group["targets"]]

    def test_every_live_host_of_every_page_and_no_service_targets_by_default(self):
        result = self.generate()
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertEqual(["10.0.1.1:9100", "10.0.1.2:9100"], self.targets("node-apps-cloud.json"))
        self.assertEqual({"node-apps-cloud.json", "node-identity-cloud.json"},
                         {p.name for p in (self.root / "targets").iterdir()})
        self.assertNotIn("t0ken", (self.root / "curl.log").read_text())

    def test_service_targets_are_explicit_and_carry_the_scheme(self):
        self.assertEqual(0, self.generate(ZANGAR_METRICS_SCHEME="http").returncode)
        self.assertEqual(["10.0.1.1:8082", "10.0.1.2:8082"], self.targets("beauty-cloud.json"))
        labels = json.loads((self.root / "targets/home-cloud.json").read_text())[0]["labels"]
        self.assertEqual("http", labels["__scheme__"])

    def test_an_api_error_keeps_the_previous_targets(self):
        old = self.root / "targets/node-apps-cloud.json"
        old.write_text('[{"targets": ["old:9100"]}]')
        result = self.generate(ZANGAR_GROUPS="apps=broken")
        self.assertNotEqual(0, result.returncode)
        self.assertEqual(["old:9100"], self.targets("node-apps-cloud.json"))


class ReleaseTest(Sandbox):
    def test_stack_files_are_sent_without_targets_and_credentials(self):
        self.stub("ssh", 'case "$*" in *"tar -C"*) cat > "$STUB/bundle.tgz";; *) echo "$*" >> "$STUB/ssh.log";; esac\n')
        result = self.run_script(DEPLOY / "monitoring-release.sh", "10.0.1.5", "prod")
        self.assertEqual(0, result.returncode, result.stderr)
        with tarfile.open(self.root / "bundle.tgz") as bundle:
            names = bundle.getnames()
        self.assertIn("infrastructure/observability/compose.yaml", names)
        self.assertIn("platform/identity/monitoring/alerts.yml", names)
        self.assertFalse([n for n in names if "/targets" in n or "/credentials" in n])
        self.assertIn("monitoring-up.sh prod", (self.root / "ssh.log").read_text())

    def test_the_host_starts_the_stack_without_shell_sourcing_the_secrets(self):
        self.stub("docker", 'echo "$ENVIRONMENT $*" > "$STUB/docker.log"\n')
        self.stub("systemctl", 'exit 0\n')
        here = self.root / "host"
        here.mkdir()
        (here / "monitoring-up.sh").write_text((DEPLOY / "monitoring-up.sh").read_text())
        (here / "fetch-secrets.sh").write_text("#!/usr/bin/env bash\necho \"$*\" > \"$STUB/secret.log\"\n")
        (here / "fetch-secrets.sh").chmod(0o755)
        (self.root / "monitoring-secret-id").write_text("e6q1")
        result = self.run_script(here / "monitoring-up.sh", "prod", ZANGAR_ENV_DIR=str(self.root),
                                 ZANGAR_STACK_DIR=str(self.root / "stack"))
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertEqual("monitoring e6q1", (self.root / "secret.log").read_text().strip())
        self.assertIn("prod compose --env-file", (self.root / "docker.log").read_text())


if __name__ == "__main__":
    unittest.main()
