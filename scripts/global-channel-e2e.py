#!/usr/bin/env python3
"""Local end-to-end run of the global data channel (ADR-025): Home Services -> platform-core -> Control audit API.

Everything is disposable: one PostgreSQL container, a throwaway signing key served as the Identity JWKS and token
endpoint, and the two bootJars on 127.0.0.1. Nothing outside this machine is called. It covers delivery, an outage of
platform-core, the platform module being switched off and on again, the rollback of the Home switch, then the identity
part: a backfill, a consent withdrawn in another domain, a resync, a deletion through to the disabled sign-in and the
switch turned off again.

    (cd services/platform-core && ./gradlew bootJar) && (cd services/home-services && ./gradlew bootJar)
    python3 scripts/global-channel-e2e.py

Needs docker, openssl and java 21. It does not cover real Identity clients, TLS, database roles or several shards.
The other domain and the Identity admin API are stand-ins in this script.
"""
import base64
import json
import os
from pathlib import Path
import socket
import subprocess
import tempfile
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.error import HTTPError, URLError
from urllib.request import ProxyHandler, Request, build_opener

ROOT = Path(__file__).resolve().parents[1]
PASSWORD = "local-test-only"
ISSUER = "https://issuer.test"
HTTP = build_opener(ProxyHandler({}))


def b64(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


class Keys:
    def __init__(self, directory):
        self.path = Path(directory) / "key.pem"
        subprocess.run(["openssl", "genrsa", "-out", str(self.path), "2048"], check=True, capture_output=True)
        modulus = subprocess.run(["openssl", "rsa", "-in", str(self.path), "-noout", "-modulus"], check=True,
                                 capture_output=True, text=True).stdout.strip().split("=")[1]
        self.jwks = {"keys": [{"kty": "RSA", "kid": "e2e", "alg": "RS256", "use": "sig",
                               "n": b64(bytes.fromhex(modulus)), "e": "AQAB"}]}

    def token(self, audience, client, subject, roles):
        now = int(time.time())
        head = b64(json.dumps({"alg": "RS256", "kid": "e2e"}).encode())
        body = b64(json.dumps({"iss": ISSUER, "sub": subject, "aud": audience, "azp": client, "roles": roles,
                               "iat": now, "exp": now + 600}).encode())
        signature = subprocess.run(["openssl", "dgst", "-sha256", "-sign", str(self.path)], check=True,
                                   input=f"{head}.{body}".encode(), capture_output=True).stdout
        return f"{head}.{body}.{b64(signature)}"


def identity(keys, disabled):
    class Handler(BaseHTTPRequestHandler):
        def reply(self):
            sent = self.rfile.read(int(self.headers.get("Content-Length") or 0))
            if self.path == "/jwks":
                body = keys.jwks
            elif "/admin/realms/" in self.path:
                user = self.path.rsplit("/", 1)[1]
                if self.command == "PUT" and json.loads(sent).get("enabled") is False:
                    disabled.add(user)
                body = {"id": user, "enabled": user not in disabled}
            else:
                body = {"expires_in": 300, "access_token": keys.token(
                    ["zangar-platform-core"], "svc-home", "service-home", [])}
            data = json.dumps(body).encode()
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        do_GET = do_POST = do_PUT = reply

        def log_message(self, *args):
            pass

    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return f"http://127.0.0.1:{server.server_port}"


def free_port():
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


def call(method, url, token=None, body=None):
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = "Bearer " + token
    request = Request(url, method=method, headers=headers, data=None if body is None else json.dumps(body).encode())
    try:
        with HTTP.open(request, timeout=10) as response:
            return response.status, json.loads(response.read() or b"null")
    except HTTPError as error:
        return error.code, None


def wait(what, check, seconds=120):
    deadline = time.time() + seconds
    while time.time() < deadline:
        try:
            if check():
                return
        except (URLError, ConnectionError, TimeoutError):
            pass
        time.sleep(1)
    raise RuntimeError("timed out: " + what)


class Service:
    def __init__(self, name, logs, env):
        self.name, self.env = name, env
        self.jar = ROOT / "services" / name / "build/libs/service.jar"
        self.log = Path(logs) / f"{name}.log"
        self.process = None

    def migrate(self):
        env = {**os.environ, **self.env, "SPRING_PROFILES_ACTIVE": "migrate",
               "MIGRATION_USER": "postgres", "MIGRATION_PASSWORD": PASSWORD}
        with self.log.open("ab") as out:
            subprocess.run(["java", "-jar", str(self.jar)], env=env, stdout=out, stderr=out, check=True, timeout=300)

    def start(self, **extra):
        self.port = self.env["PORT"]
        with self.log.open("ab") as out:
            self.process = subprocess.Popen(["java", "-jar", str(self.jar)], stdout=out, stderr=out,
                                            env={**os.environ, **self.env, **extra})
        wait(self.name + " ready", self.ready)

    def ready(self):
        if self.process.poll() is not None:
            raise RuntimeError(f"{self.name} stopped, see {self.log}")
        return call("GET", f"http://127.0.0.1:{self.port}/actuator/health/readiness")[0] == 200

    def url(self, path):
        return f"http://127.0.0.1:{self.port}{path}"

    def stop(self):
        if self.process:
            self.process.terminate()
            self.process.wait(timeout=60)
            self.process = None


def main():
    logs = tempfile.mkdtemp(prefix="global-channel-e2e-")
    keys = Keys(logs)
    disabled = set()
    issuer_url = identity(keys, disabled)
    container = subprocess.run(
        ["docker", "run", "-d", "--rm", "-e", f"POSTGRES_PASSWORD={PASSWORD}", "-p", "127.0.0.1::5432",
         "postgres:17"], check=True, capture_output=True, text=True).stdout.strip()
    services = []

    def psql(database, sql):
        return subprocess.run(["docker", "exec", container, "psql", "-v", "ON_ERROR_STOP=1", "-h", "127.0.0.1", "-U",
                               "postgres", "-d", database, "-Atc", sql],
                              check=True, capture_output=True, text=True).stdout.strip()

    try:
        wait("postgres", lambda: subprocess.run(
            ["docker", "exec", container, "pg_isready", "-h", "127.0.0.1"], capture_output=True).returncode == 0)
        psql("postgres", "CREATE DATABASE home_db")
        psql("postgres", "CREATE DATABASE platform_db")
        port = subprocess.run(["docker", "port", container, "5432"], check=True, capture_output=True,
                              text=True).stdout.strip().rsplit(":", 1)[1]

        def base(database):
            return {"PORT": str(free_port()), "DB_URL": f"jdbc:postgresql://127.0.0.1:{port}/{database}",
                    "DB_USER": "postgres", "DB_PASSWORD": PASSWORD, "OIDC_ISSUER": ISSUER,
                    "OIDC_JWK_SET_URI": issuer_url + "/jwks", "OIDC_AUDIENCE": "zangar-api"}

        core = Service("platform-core", logs, {**base("platform_db"), "ZANGAR_CORE_CLIENTS":
                                               "svc-home=home,svc-beauty=beauty",
                                               "ZANGAR_CORE_IDENTITY_ERASURE_DOMAINS": "home",
                                               "ZANGAR_CORE_TRUST_READERS": "operator-1"})
        home = Service("home-services", logs, {**base("home_db"), "ZANGAR_GLOBAL_TOKEN_URL": issuer_url + "/token",
                                               "ZANGAR_GLOBAL_CLIENT_ID": "svc-home",
                                               "ZANGAR_GLOBAL_CLIENT_SECRET": PASSWORD,
                                               "ZANGAR_GLOBAL_RELAY_INTERVAL": "PT1S"})
        home.env["ZANGAR_PLATFORM_CORE_URL"] = "http://127.0.0.1:" + core.env["PORT"]
        services = [home, core]
        core.migrate()
        home.migrate()

        operator = lambda: keys.token(["zangar-api", "zangar-control-api"], "control", "operator-1", ["control"])
        consumer = lambda subject: keys.token(["zangar-api"], "client", subject, ["consumer"])

        def request_deletion(subject):
            status, _ = call("POST", home.url("/api/v1/me/account-deletion"), consumer(subject), {"confirm": True})
            assert status == 200, f"Home refused the request: {status}"

        def audited(subject):
            status, page = call("GET", core.url(
                "/api/v1/control/security/audit/events?limit=50&actor=" + subject), operator())
            assert status == 200, f"audit read failed: {status}"
            return json.dumps(page).count("account_deletion_requested")

        def queued():
            return int(psql("home_db", "SELECT count(*) FROM global_outbox WHERE delivered_at IS NULL"))

        def total():
            return int(psql("home_db", "SELECT count(*) FROM global_outbox"))

        def step(text):
            print("ok: " + text, flush=True)

        core.start(ZANGAR_CORE_TRUST_ENABLED="true")
        home.start(ZANGAR_GLOBAL_ENABLED="true")
        request_deletion("e2e-first")
        wait("delivery", lambda: audited("e2e-first") == 1 and queued() == 0, 60)
        assert psql("home_db", "SELECT count(*) FROM global_outbox WHERE payload <> '{}'::jsonb") == "0"
        step("a Home event reached the central audit once and the delivered row keeps no payload")

        core.stop()
        request_deletion("e2e-outage")
        time.sleep(3)
        assert queued() == 1
        core.start(ZANGAR_CORE_TRUST_ENABLED="true")
        wait("delivery after the outage", lambda: audited("e2e-outage") == 1 and queued() == 0, 180)
        step("an event waited through a platform-core outage and arrived once")

        core.stop()
        core.start()
        request_deletion("e2e-module-off")
        time.sleep(4)
        assert queued() == 1
        core.stop()
        core.start(ZANGAR_CORE_TRUST_ENABLED="true")
        wait("delivery after switching the module on",
             lambda: audited("e2e-module-off") == 1 and queued() == 0, 180)
        step("with the trust module off the event waited; switched on again it arrived once")
        assert audited("e2e-first") == 1 and audited("e2e-outage") == 1

        home.stop()
        home.start()
        before = total()
        request_deletion("e2e-rollback")
        time.sleep(3)
        assert total() == before and audited("e2e-rollback") == 0
        assert psql("home_db", "SELECT count(*) FROM security_event WHERE actor_subject = 'e2e-rollback'") == "1"
        step("rollback: with the Home switch off nothing is queued or sent and the local journal still records")

        # The identity part. The person exists before the switch is turned on.
        def put(path, subject, body):
            status, answer = call("PUT", home.url(path), consumer(subject), body)
            assert status == 200, f"Home refused {path}: {status}"
            return answer

        def consent(subject):
            status, answer = call("GET", home.url("/api/v1/me/marketing/consent"), consumer(subject))
            assert status == 200, f"consent read failed: {status}"
            return answer

        def records(subject):
            return int(psql("platform_db", "SELECT count(*) FROM core.identity_record WHERE subject = '"
                            + subject + "' AND NOT removed"))

        person = "e2e-person"
        put("/api/v1/me/profile", person, {"displayName": "Synthetic"})
        put("/api/v1/me/marketing/consent", person, {"push": True})
        core.stop()
        core.start(ZANGAR_CORE_TRUST_ENABLED="true", ZANGAR_CORE_IDENTITY_ENABLED="true")
        home.stop()
        switched_on = {"ZANGAR_GLOBAL_ENABLED": "true", "ZANGAR_GLOBAL_IDENTITY_ENABLED": "true",
                       "ZANGAR_GLOBAL_PULL_INTERVAL": "PT1S", "ZANGAR_GLOBAL_ERASURE_INTERVAL": "PT1S",
                       "ZANGAR_GLOBAL_BACKFILL_INTERVAL": "PT1S", "ZANGAR_GLOBAL_RECONCILE_INTERVAL": "PT2S",
                       "ZANGAR_ACCOUNT_DELETION_EXECUTE": "true", "ZANGAR_ACCOUNT_DELETION_GRACE_DAYS": "0",
                       "ZANGAR_ACCOUNT_DELETION_SWEEP_INITIAL_MS": "2000", "ZANGAR_ACCOUNT_DELETION_SWEEP_MS": "2000",
                       "KC_BASE_URL": issuer_url, "KC_REALM": "e2e", "KC_ADMIN_CLIENT_ID": "home-admin",
                       "KC_ADMIN_CLIENT_SECRET": PASSWORD, "KC_EDGE_SECRET": PASSWORD}
        home.start(**switched_on)

        def reconciled():
            row = psql("home_db", "SELECT missing + different + extra FROM global_reconciliation "
                       "WHERE kind = 'PROFILE' AND local_count > 0")
            return row == "0"

        wait("backfill", lambda: records(person) == 1 and queued() == 0, 90)
        wait("reconciliation", reconciled, 90)
        step("the backfill sent what existed before the switch and the reconciliation with the platform matched")

        now = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
        status, answer = call("POST", core.url("/internal/v1/events"), keys.token(
            ["zangar-platform-core"], "svc-beauty", "service-beauty", []), {"events": [{
                "eventId": "00000000-0000-4000-8000-000000000001", "source": "beauty",
                "type": "identity.consent.recorded", "schemaVersion": 1, "aggregateType": "consent",
                "aggregateId": person, "version": 1, "occurredAt": now, "cityId": None, "deleted": False,
                "payload": {"subject": person, "audience": "CLIENT", "channel": "push", "allowed": False,
                            "actAt": now}}]})
        assert status == 200 and answer["results"][0]["status"] == "APPLIED", f"withdrawal not applied: {answer}"
        wait("withdrawal", lambda: consent(person)["push"] is False, 60)
        step("a consent withdrawn in another domain applies in Home")

        psql("home_db", "DELETE FROM global_restriction")
        assert consent(person)["push"] is True
        psql("home_db", "UPDATE global_cursor SET position = 0, generation = generation + 1, recovering = true "
             "WHERE stream = 'identity-home'")
        wait("resync", lambda: consent(person)["push"] is False, 60)
        step("a resync of the platform stream restored the withdrawal and erased nobody")
        assert person not in disabled and psql("home_db", "SELECT count(*) FROM global_erasure") == "0"

        request_deletion(person)
        wait("deletion", lambda: person in disabled and psql(
            "home_db", "SELECT count(*) FROM global_erasure") == "0" and queued() == 0, 180)
        assert psql("home_db", "SELECT count(*) FROM user_profile WHERE subject = '" + person + "'") == "0"
        wait("platform copy erased", lambda: records(person) == 0 and int(psql(
            "platform_db", "SELECT count(*) FROM core.identity_erasure_ack WHERE domain = 'home'")) >= 1, 60)
        step("a deletion was purged in Home and the platform, and only then the sign-in was disabled and confirmed")

        home.stop()
        home.start(**{**switched_on, "ZANGAR_GLOBAL_IDENTITY_ENABLED": "false"})
        before = total()
        put("/api/v1/me/profile", "e2e-after", {"displayName": "Synthetic"})
        time.sleep(3)
        assert psql("home_db", "SELECT count(*) FROM global_outbox WHERE event_type LIKE 'identity.%' "
                    "AND payload->>'subject' = 'e2e-after'") == "0"
        request_deletion("e2e-after")
        wait("deletion with the switch off", lambda: "e2e-after" in disabled, 60)
        assert records("e2e-after") == 0 and total() >= before
        step("identity switch off: nothing about people is sent and Home deletes an account as before")
    finally:
        for service in services:
            service.stop()
        subprocess.run(["docker", "rm", "-f", container], capture_output=True)
        os.remove(keys.path)
        print("logs: " + logs)


if __name__ == "__main__":
    main()
