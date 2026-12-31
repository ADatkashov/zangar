"""The monitoring host's target generator and release (infrastructure/deploy), with stubbed cloud and SSH."""
import base64
import json
import os
import re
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

    def test_service_targets_are_explicit_and_use_the_tls_ports(self):
        self.assertEqual(0, self.generate(ZANGAR_SERVICE_TARGETS="1").returncode)
        self.assertEqual(["10.0.1.1:9082", "10.0.1.2:9082"], self.targets("beauty-cloud.json"))

    def test_service_targets_left_from_an_earlier_config_are_removed(self):
        stale = self.root / "targets/home-cloud.json"
        stale.write_text("[]")
        self.assertEqual(0, self.generate().returncode)
        self.assertFalse(stale.exists())

    def test_the_cloud_config_turns_the_service_targets_on(self):
        (self.root / "prometheus.cloud.yml").write_text("")
        self.assertEqual(0, self.generate().returncode)
        self.assertEqual(["10.0.1.1:9081", "10.0.1.2:9081"], self.targets("home-cloud.json"))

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
        (self.root / "monitoring.env").write_text("METRICS_CLIENT_SECRET='a$b\\'c'\nTLS_CA_B64='Q0E='\n")
        result = self.run_script(here / "monitoring-up.sh", "prod", ZANGAR_ENV_DIR=str(self.root),
                                 ZANGAR_STACK_DIR=str(self.root / "stack"),
                                 ZANGAR_PROMETHEUS_UID=str(os.getuid()), ZANGAR_PROMETHEUS_GID=str(os.getgid()))
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertEqual("monitoring e6q1", (self.root / "secret.log").read_text().strip())
        log = (self.root / "docker.log").read_text()
        self.assertIn("prod compose --env-file", log)
        self.assertIn("--force-recreate", log)
        secret = self.root / "stack/infrastructure/observability/credentials/metrics-client-secret"
        self.assertEqual("a$b'c", secret.read_text())
        self.assertEqual(0o400, secret.stat().st_mode & 0o777)
        self.assertFalse((secret.parent / "app-ca.crt").exists())  # 'Q0E=' is no certificate

    def start_stack(self, secrets):
        self.stub("docker", 'echo "$PROMETHEUS_CONFIG" > "$STUB/prometheus.log"\necho "$ALERTMANAGER_CONFIG" > "$STUB/alertmanager.log"\necho "$*" > "$STUB/compose.log"\n')
        self.stub("systemctl", 'exit 0\n')
        here = self.root / "host"
        here.mkdir(exist_ok=True)
        (here / "monitoring-up.sh").write_text((DEPLOY / "monitoring-up.sh").read_text())
        (here / "fetch-secrets.sh").write_text("#!/usr/bin/env bash\n")
        (here / "fetch-secrets.sh").chmod(0o755)
        (self.root / "monitoring-secret-id").write_text("e6q1")
        (self.root / "monitoring.env").write_text(secrets)
        stack = self.root / "stack/infrastructure/observability"
        stack.mkdir(parents=True, exist_ok=True)
        (stack / "alertmanager.telegram.yml").write_text("")
        for name in ("cloud-config.sh", "prometheus.yml"):
            (stack / name).write_text((ROOT / "infrastructure/observability" / name).read_text())
        result = self.run_script(here / "monitoring-up.sh", "prod", ZANGAR_ENV_DIR=str(self.root),
                                 ZANGAR_STACK_DIR=str(self.root / "stack"),
                                 ZANGAR_PROMETHEUS_UID=str(os.getuid()), ZANGAR_PROMETHEUS_GID=str(os.getgid()),
                                 ZANGAR_COLLECTOR_UID=str(os.getuid()), ZANGAR_COLLECTOR_GID=str(os.getgid()),
                                 ZANGAR_HOST_IP="10.0.1.250")
        self.assertEqual(0, result.returncode, result.stderr)
        return (self.root / "alertmanager.log").read_text().strip(), stack / "credentials/alerting"

    def test_telegram_is_selected_only_with_both_values(self):
        config, files = self.start_stack("TELEGRAM_BOT_TOKEN='1:abc'\nTELEGRAM_CHAT_ID='-100'\n")
        self.assertEqual("alertmanager.telegram.yml", config)
        self.assertEqual("1:abc", (files / "telegram-bot-token").read_text())
        self.assertEqual(0o400, (files / "telegram-chat-id").stat().st_mode & 0o777)
        config, files = self.start_stack("TELEGRAM_BOT_TOKEN='1:abc'\nALERTMANAGER_CONFIG='alertmanager.telegram.yml'\n")
        self.assertEqual("alertmanager.yml", config)
        self.assertEqual([], list(files.iterdir()))

    def test_the_services_are_scraped_only_with_secret_ca_and_token_url(self):
        stack = self.root / "stack/infrastructure/observability"
        subprocess.run(["openssl", "req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-256", "-nodes",
                        "-subj", "/CN=ca", "-keyout", str(self.root / "ca.key"), "-out", str(self.root / "ca.crt")],
                       check=True, capture_output=True)
        ca = base64.b64encode((self.root / "ca.crt").read_bytes()).decode()
        secrets = (f"METRICS_CLIENT_SECRET='s3cret'\nTLS_CA_B64='{ca}'\n"
                   "METRICS_TOKEN_URL='https://id.example/realms/z/protocol/openid-connect/token'\n")
        self.start_stack(secrets)
        cloud = (stack / "prometheus.cloud.yml").read_text()
        local = (stack / "prometheus.yml").read_text()
        self.assertEqual(0, cloud.count("credentials_file"))
        self.assertEqual(local.count("credentials_file"), cloud.count("server_name: app.zangar.internal"))
        self.assertEqual(local.count("job_name"), cloud.count("job_name"))
        self.assertIn("token_url: https://id.example/realms/z/protocol/openid-connect/token\n", cloud)
        self.assertNotIn("s3cret", cloud)
        self.assertEqual("prometheus.cloud.yml", (self.root / "prometheus.log").read_text().strip())
        stale = stack / "targets/home-cloud.json"
        stale.write_text("[]")
        no_url = f"METRICS_CLIENT_SECRET='s3cret'\nTLS_CA_B64='{ca}'\n"
        broken = (secrets.replace("https://", "http://"), secrets.replace("id.example", "id.example:8443"), no_url,
                  secrets.replace(ca, "not base64!"), secrets.replace(ca, "Q0E="))
        for incomplete in broken:
            self.start_stack(incomplete)
            self.assertFalse((stack / "prometheus.cloud.yml").exists())
            self.assertFalse(stale.exists())
            self.assertEqual("prometheus.yml", (self.root / "prometheus.log").read_text().strip())

    def test_the_collector_opens_only_with_a_matching_certificate_and_key(self):
        self.start_stack("TELEGRAM_BOT_TOKEN=''\n")
        self.assertNotIn("monitoring-otlp.yaml", (self.root / "compose.log").read_text())
        for pair, matching in ((("a", "b"), False), (("a", "a"), True)):
            for name in set(pair):
                subprocess.run(["openssl", "req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-256",
                                "-nodes", "-subj", "/CN=t", "-keyout", str(self.root / f"{name}.key"),
                                "-out", str(self.root / f"{name}.crt")], check=True, capture_output=True)
            cert = base64.b64encode((self.root / f"{pair[0]}.crt").read_bytes()).decode()
            key = base64.b64encode((self.root / f"{pair[1]}.key").read_bytes()).decode()
            _, files = self.start_stack(f"OTLP_TLS_CERT_B64='{cert}'\nOTLP_TLS_KEY_B64='{key}'\n")
            self.assertEqual(matching, "monitoring-otlp.yaml" in (self.root / "compose.log").read_text())
        self.assertEqual(0o400, (files.parent / "otlp/key.pem").stat().st_mode & 0o777)

    def test_every_service_of_the_stack_restarts_with_the_host(self):
        def services(path):
            text = path.read_text().split("services:\n", 1)[1].split("\nvolumes:", 1)[0]
            return set(re.findall(r"^  ([a-z][a-z0-9-]*):", text, re.M))

        self.assertEqual(services(ROOT / "infrastructure/observability/compose.yaml"),
                         services(DEPLOY / "monitoring-compose.yaml"))


if __name__ == "__main__":
    unittest.main()
