"""Traces and logs on the app hosts: the agent's installation and when deploy.sh adds it (infrastructure/deploy)."""
import base64
import hashlib
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEPLOY = ROOT / "infrastructure/deploy"
IMAGE = "example.test/app@sha256:" + "a" * 64


class TelemetryTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.host = self.root / "host"
        self.otel = self.root / "otel"
        shutil.copytree(DEPLOY, self.host)
        shutil.copy(ROOT / "infrastructure/observability/java-agent.properties", self.host)
        (self.root / "bin").mkdir()
        self.stub("docker", 'echo "$* ${ZANGAR_MONITORING_IP:-} ${ZANGAR_SERVICE:-} ${ZANGAR_ENVIRONMENT:-}" >> "$STUB/docker.log"\n')
        self.stub("curl", '''
out=""
while (($#)); do if [[ $1 == -o ]]; then out=$2; fi; shift; done
[[ $out == /dev/null ]] || cp "$STUB/release.jar" "$out"
''')
        (self.root / "release.jar").write_bytes(b"agent")
        (self.root / "tls.env").write_text(f"TLS_CA_B64='{base64.b64encode(b'CA').decode()}'\n")
        (self.root / "telemetry.env").write_text("ZANGAR_MONITORING_IP=10.0.1.250\nZANGAR_ENVIRONMENT=prod\n")
        for service in ("beauty", "identity"):
            (self.root / f"{service}.env").write_text("")

    def stub(self, name, body):
        path = self.root / "bin" / name
        path.write_text("#!/usr/bin/env bash\nset -eu\n" + body)
        path.chmod(0o755)

    def run_script(self, *args, health_timeout="3", digest=hashlib.sha256(b"agent").hexdigest()):
        return subprocess.run(["bash", str(self.host / args[0]), *args[1:]], capture_output=True, text=True, env={
            **os.environ, "PATH": f"{self.root / 'bin'}:{os.environ['PATH']}", "STUB": str(self.root),
            "ZANGAR_ENV_DIR": str(self.root), "ZANGAR_STATE_DIR": str(self.root / "state"),
            "ZANGAR_OTEL_DIR": str(self.otel), "ZANGAR_OTEL_AGENT_SHA256": digest, "ZANGAR_HOST_IP": "10.0.1.5",
            "ZANGAR_HEALTH_TIMEOUT": health_timeout, "ZANGAR_HEALTH_INTERVAL": "1"})

    def release(self, service):
        (self.root / "docker.log").unlink(missing_ok=True)
        result = self.run_script("deploy.sh", "release", service, IMAGE)
        self.assertEqual(0, result.returncode, result.stderr)
        return (self.root / "docker.log").read_text()

    def test_services_get_the_agent_only_when_it_is_in_place(self):
        self.assertNotIn("telemetry", self.release("beauty"))
        self.assertEqual(0, self.run_script("otel-agent.sh").returncode)
        log = self.release("beauty")
        self.assertIn("compose.telemetry.yaml", log)
        self.assertIn("10.0.1.250 beauty prod", log)
        self.assertNotIn("telemetry", self.release("identity"))
        (self.root / "telemetry.env").write_text("ZANGAR_MONITORING_IP=\nZANGAR_ENVIRONMENT=dev\n")
        self.assertNotIn("telemetry", self.release("beauty"))

    def test_a_service_the_agent_breaks_comes_back_without_it(self):
        self.assertEqual(0, self.run_script("otel-agent.sh").returncode)
        # Healthy only when the last start had no telemetry overlay.
        self.stub("curl", '! tail -n 1 "$STUB/docker.log" | grep -q telemetry')
        self.stub("docker", 'case "$*" in compose*) echo "$*" >> "$STUB/docker.log";; esac\n')
        result = self.run_script("deploy.sh", "release", "beauty", IMAGE)
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertIn("WITHOUT telemetry", result.stderr)
        second = IMAGE.replace("a" * 64, "b" * 64)
        self.stub("curl", 'last=$(tail -n 1 "$STUB/docker.log"); [[ $last != *telemetry* && $(tail -n 1 "$STUB/image") == *aaaa ]]')
        self.stub("docker", 'case "$*" in compose*) echo "$*" >> "$STUB/docker.log"; echo "$IMAGE" >> "$STUB/image";; esac\n')
        result = self.run_script("deploy.sh", "release", "beauty", second)
        self.assertNotEqual(0, result.returncode)
        self.assertIn("restored the previous image", result.stderr)

    def test_a_wrong_download_is_not_installed(self):
        result = self.run_script("otel-agent.sh", digest="0" * 64)
        self.assertNotEqual(0, result.returncode)
        self.assertFalse((self.otel / "agent.jar").exists())
        self.assertEqual(["ca.crt", "java-agent.properties"], sorted(p.name for p in self.otel.iterdir()))


if __name__ == "__main__":
    unittest.main()
