"""TLS between the load balancer and the hosts: certificates and the host's proxy (infrastructure/deploy)."""
import base64
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEPLOY = ROOT / "infrastructure/deploy"


class TlsTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        (self.root / "bin").mkdir()
        docker = self.root / "bin/docker"
        docker.write_text('#!/usr/bin/env bash\necho "$*" > "$STUB/docker.log"\n')
        docker.chmod(0o755)

    def run_script(self, *args, **env):
        path = f"{self.root / 'bin'}:{os.environ['PATH']}"
        return subprocess.run(["bash", *map(str, args)], capture_output=True, text=True, env={
            **os.environ, "PATH": path, "STUB": str(self.root), "ZANGAR_ENV_DIR": str(self.root),
            "ZANGAR_PROXY_UID": str(os.getuid()), "ZANGAR_PROXY_GID": str(os.getgid()), **env})

    def test_certificate_is_signed_for_the_internal_name_and_never_overwritten(self):
        out = self.root / "pki"
        self.assertEqual(0, self.run_script(DEPLOY / "tls-certificates.sh", out).returncode)
        verify = subprocess.run(["openssl", "verify", "-CAfile", str(out / "ca.crt"), "-verify_hostname",
                                 "app.zangar.internal", str(out / "host.crt")], capture_output=True, text=True)
        self.assertEqual(0, verify.returncode, verify.stderr)
        self.assertEqual(0o600, (out / "host.key").stat().st_mode & 0o777)
        self.assertNotEqual(0, self.run_script(DEPLOY / "tls-certificates.sh", out).returncode)

    def certificate(self, name="pki"):
        out = self.root / name
        self.assertEqual(0, self.run_script(DEPLOY / "tls-certificates.sh", out).returncode)
        return {part: base64.b64encode((out / part).read_bytes()).decode() for part in ("host.crt", "host.key")}

    def write_env(self, cert, key):
        (self.root / "tls.env").write_text(f"TLS_CERT_B64='{cert}'\nTLS_KEY_B64='{key}'\n")

    def test_the_proxy_listens_for_each_service_of_the_host(self):
        pair = self.certificate()
        self.write_env(pair["host.crt"], pair["host.key"])
        result = self.run_script(DEPLOY / "tls-proxy.sh", "home-services", "beauty")
        self.assertEqual(0, result.returncode, result.stderr)
        config = (self.root / "tls/nginx.conf").read_text()
        self.assertIn("listen 9081 ssl; proxy_pass host.docker.internal:8081;", config)
        self.assertIn("listen 9082 ssl; proxy_pass host.docker.internal:8082;", config)
        self.assertIn('- "9082:9082"', (self.root / "tls/compose.yaml").read_text())
        self.assertEqual(base64.b64decode(pair["host.key"]), (self.root / "tls/key.pem").read_bytes())
        self.assertEqual(0o400, (self.root / "tls/key.pem").stat().st_mode & 0o777)
        self.assertNotIn(pair["host.key"], (self.root / "docker.log").read_text())
        self.assertIn("@sha256:", (self.root / "tls/compose.yaml").read_text())

    def test_a_rotated_certificate_replaces_the_old_one_with_uutils_install(self):
        # uutils coreutils (Ubuntu 26.04) refuses `install ... /dev/stdin <existing file>`.
        install = self.root / "bin/install"
        install.write_text('#!/usr/bin/env bash\nif [[ " $* " == *" /dev/stdin "* && -e ${!#} ]]; then exit 1; fi\n'
                           f'exec {shutil.which("install")} "$@"\n')
        install.chmod(0o755)
        for name in ("pki", "rotated"):
            pair = self.certificate(name)
            self.write_env(pair["host.crt"], pair["host.key"])
            result = self.run_script(DEPLOY / "tls-proxy.sh", "beauty")
            self.assertEqual(0, result.returncode, result.stderr)
            self.assertEqual(base64.b64decode(pair["host.key"]), (self.root / "tls/key.pem").read_bytes())

    def test_a_mismatched_pair_changes_nothing(self):
        first, second = self.certificate(), self.certificate("other")
        self.write_env(first["host.crt"], second["host.key"])
        self.assertNotEqual(0, self.run_script(DEPLOY / "tls-proxy.sh", "beauty").returncode)
        self.assertFalse((self.root / "tls").exists())
        self.assertFalse((self.root / "docker.log").exists())

    def test_without_a_certificate_nothing_starts(self):
        (self.root / "tls.env").write_text("TLS_CERT_B64=''\n")
        self.assertNotEqual(0, self.run_script(DEPLOY / "tls-proxy.sh", "beauty").returncode)
        self.assertFalse((self.root / "docker.log").exists())


if __name__ == "__main__":
    unittest.main()
