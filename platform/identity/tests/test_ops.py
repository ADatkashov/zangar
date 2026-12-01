"""Operational tests with the real containers from local/compose.yml: restart recovery, persistence, backup/restore.
Skipped unless IDENTITY_OPS_TESTS=1 (they restart containers). Restore runs in an ISOLATED network and port."""
import json, os, secrets, subprocess, time, unittest
from pathlib import Path
import kc
from kc import adm, create_user, delete_user, http, login, tokens, verify

COMPOSE = ["docker", "compose", "-f", str(Path(__file__).resolve().parent.parent / "local" / "compose.yml"),
           "--env-file", str(Path(__file__).resolve().parent.parent / "local" / ".env")]
IMAGE = "zangar-identity-keycloak:local"


def sh(*cmd, **kw):
    return subprocess.run(list(cmd), check=kw.pop("check", True), capture_output=True, text=True, **kw)


def wait_ready(url="http://127.0.0.1:8180/health/ready", seconds=180):
    end = time.time() + seconds
    while time.time() < end:
        try:
            if http("GET", url)[0] == 200:
                return
        except Exception:
            pass
        time.sleep(2)
    raise AssertionError("Keycloak did not become ready: " + url)


def kids():
    return sorted(k["kid"] for k in json.loads(http("GET", f"{kc.BASE}/protocol/openid-connect/certs")[1])["keys"])


@unittest.skipUnless(os.environ.get("IDENTITY_OPS_TESTS") == "1", "set IDENTITY_OPS_TESTS=1 (restarts containers)")
class Operations(unittest.TestCase):
    def test_keycloak_restart_keeps_users_keys_and_issued_tokens(self):
        """After a Keycloak container restart: same signing keys (kid), user still exists and can log in, a token issued
        before the restart still verifies, and the refresh token still works (sessions are persisted)."""
        u = create_user("persist", ["consumer"])
        try:
            t = tokens("zangar-client", u)
            before = kids()
            sh(*COMPOSE, "restart", "keycloak")
            wait_ready()
            self.assertEqual(before, kids())
            self.assertTrue(verify(t["access_token"]))
            self.assertTrue(login("zangar-client", u).code)
            self.assertEqual(200, kc.refresh("zangar-client", t["refresh_token"])[0])
        finally:
            delete_user(u)

    def test_database_restart_recovery(self):
        """Restarting PostgreSQL does not lose data; Keycloak recovers without manual action."""
        u = create_user("dbrestart", ["consumer"])
        try:
            sh(*COMPOSE, "restart", "keycloak-db")
            deadline = time.time() + 120
            ok = False
            while time.time() < deadline and not ok:
                try:
                    ok = bool(login("zangar-client", u).code)
                except Exception:
                    pass
                time.sleep(2)
            self.assertTrue(ok, "Keycloak did not recover after PostgreSQL restart")
        finally:
            delete_user(u)

    def test_readiness_reflects_the_database_and_metrics_stay_private(self):
        """Health is served on the public port (build option) and is DB-aware: with PostgreSQL down /health/ready is 503 while
        OIDC discovery and /realms/master still answer 200 (so they are NOT a readiness signal). /metrics is NOT on the public port."""
        main = "http://127.0.0.1:8180"
        self.assertEqual(200, http("GET", main + "/health/ready")[0])
        self.assertEqual(404, http("GET", main + "/metrics")[0], "metrics must stay on the management port only")
        self.assertEqual(200, http("GET", "http://127.0.0.1:9000/metrics")[0])
        sh(*COMPOSE, "stop", "keycloak-db")
        try:
            time.sleep(8)
            self.assertEqual(503, http("GET", main + "/health/ready")[0])
            self.assertEqual(200, http("GET", main + "/realms/master")[0], "public OIDC endpoints are not a readiness signal")
        finally:
            sh(*COMPOSE, "start", "keycloak-db")
        wait_ready()

    def test_backup_and_restore_into_isolated_environment(self):
        """pg_dump of the Keycloak database restored into a separate PostgreSQL + Keycloak (own network/port) yields the same
        signing keys and the same users: realm config, keys and credentials are fully contained in the database dump."""
        u = create_user("backup", ["consumer"])
        tag = secrets.token_hex(3)
        net, pg, kcn, pw = f"zrestore-{tag}", f"zrestore-pg-{tag}", f"zrestore-kc-{tag}", secrets.token_hex(12)
        try:
            dump = subprocess.run([*COMPOSE, "exec", "-T", "keycloak-db", "pg_dump", "-U", "keycloak_db_user", "-d", "keycloak", "-Fc", "--no-owner"],
                                  capture_output=True, check=True).stdout
            self.assertGreater(len(dump), 10_000)
            sh("docker", "network", "create", net)
            sh("docker", "run", "-d", "--name", pg, "--network", net, "-e", "POSTGRES_DB=keycloak", "-e", "POSTGRES_USER=keycloak_db_user",
               "-e", f"POSTGRES_PASSWORD={pw}", "postgres:17")
            for _ in range(30):
                if sh("docker", "exec", pg, "pg_isready", "-U", "keycloak_db_user", "-d", "keycloak", check=False).returncode == 0:
                    break
                time.sleep(1)
            time.sleep(2)
            subprocess.run(["docker", "exec", "-i", pg, "pg_restore", "-U", "keycloak_db_user", "-d", "keycloak", "--no-owner"],
                           input=dump, capture_output=True, check=True)
            sh("docker", "run", "-d", "--name", kcn, "--network", net, "-p", "127.0.0.1:8181:8080", "-p", "127.0.0.1:9001:9000",
               "-e", f"KC_DB_URL=jdbc:postgresql://{pg}:5432/keycloak", "-e", "KC_DB_USERNAME=keycloak_db_user", "-e", f"KC_DB_PASSWORD={pw}",
               "-e", "KC_HOSTNAME=http://localhost:8181", "-e", "KC_HTTP_ENABLED=true",
               "-e", "ZANGAR_ENV=local", "-e", "ZANGAR_SMS_PROVIDER=fake", "-e", "ZANGAR_OTP_PEPPER=" + secrets.token_hex(24), IMAGE)
            wait_ready("http://127.0.0.1:8181/health/ready")
            restored = json.loads(http("GET", f"http://localhost:8181/realms/{kc.REALM}/protocol/openid-connect/certs")[1])["keys"]
            self.assertEqual(kids(), sorted(k["kid"] for k in restored), "signing keys must survive restore")
            s, b, _ = http("POST", "http://localhost:8181/realms/master/protocol/openid-connect/token",
                           {"grant_type": "password", "client_id": "admin-cli", "username": os.environ["KC_ADMIN_USER"], "password": os.environ["KC_ADMIN_PASSWORD"]}, form=True)
            self.assertEqual(200, s, "bootstrap/admin credentials are part of the database dump")
            users = http("GET", f"http://localhost:8181/admin/realms/{kc.REALM}/users?username={u['username']}&exact=true",
                         headers={"Authorization": "Bearer " + json.loads(b)["access_token"]})
            self.assertEqual(u["username"], json.loads(users[1])[0]["username"])
        finally:
            try:
                delete_user(u)
            finally:
                sh("docker", "rm", "-f", kcn, pg, check=False)
                sh("docker", "network", "rm", net, check=False)

    def test_keycloak_refuses_to_start_with_unsafe_otp_configuration(self):
        """Production guard (startup): FakeSmsProvider outside local/dev/test, an unset environment (treated as production), a
        fixed-code OTP bypass and a missing pepper all make Keycloak exit with an error instead of serving traffic."""
        tag, net, pg, pw = secrets.token_hex(3), None, None, secrets.token_hex(12)
        net, pg = f"zguard-{tag}", f"zguard-pg-{tag}"
        base = ["-e", f"KC_DB_URL=jdbc:postgresql://{pg}:5432/keycloak", "-e", "KC_DB_USERNAME=keycloak_db_user", "-e", f"KC_DB_PASSWORD={pw}",
                "-e", "KC_HOSTNAME=http://localhost:8182", "-e", "KC_HTTP_ENABLED=true", "-e", "ZANGAR_SMS_PROVIDER=fake",
                "-e", "ZANGAR_OTP_PEPPER=" + "p" * 40]
        cases = {
            "prod + fake": ["-e", "ZANGAR_ENV=prod"],
            "environment unset": [],
            "dev + fixed OTP code": ["-e", "ZANGAR_ENV=dev", "-e", "ZANGAR_OTP_FIXED_CODE=123456"],
            "dev without pepper": ["-e", "ZANGAR_ENV=dev", "-e", "ZANGAR_OTP_PEPPER="],
        }
        expected = {"prod + fake": "forbidden unless ZANGAR_ENV", "environment unset": "forbidden unless ZANGAR_ENV",
                    "dev + fixed OTP code": "forbidden OTP bypass", "dev without pepper": "ZANGAR_OTP_PEPPER"}
        sh("docker", "network", "create", net)
        try:
            sh("docker", "run", "-d", "--name", pg, "--network", net, "-e", "POSTGRES_DB=keycloak", "-e", "POSTGRES_USER=keycloak_db_user",
               "-e", f"POSTGRES_PASSWORD={pw}", "postgres:17")
            time.sleep(8)
            for name, env in cases.items():
                cname = f"zguard-kc-{tag}-{abs(hash(name)) % 9999}"
                sh("docker", "run", "-d", "--name", cname, "--network", net, *base, *env, IMAGE)
                try:
                    code = int(sh("docker", "wait", cname, timeout=150).stdout.strip() or "0")
                    logs = sh("docker", "logs", cname, check=False)
                    out = logs.stdout + logs.stderr
                    self.assertNotEqual(0, code, f"{name}: Keycloak must not keep running")
                    self.assertIn(expected[name], out, f"{name}: reason must be logged")
                finally:
                    sh("docker", "rm", "-f", cname, check=False)
        finally:
            sh("docker", "rm", "-f", pg, check=False)
            sh("docker", "network", "rm", net, check=False)


if __name__ == "__main__":
    unittest.main()
