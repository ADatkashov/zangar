#!/usr/bin/env python3
"""Local end-to-end run of the global data channel (ADR-025): Home Services -> platform-core -> Control audit API.

Everything is disposable: one PostgreSQL container, a throwaway signing key served as the Identity JWKS and token
endpoint, and the two bootJars on 127.0.0.1. Nothing outside this machine is called. It covers delivery, an outage of
platform-core, the platform module being switched off and on again, and the rollback of the Home switch.

    (cd services/platform-core && ./gradlew bootJar) && (cd services/home-services && ./gradlew bootJar)
    python3 scripts/global-channel-e2e.py

Needs docker, openssl and java 21. It does not cover real Identity clients, TLS, database roles or several shards.
Home Services consumes no platform stream yet, so "back" means the central audit read through platform-core.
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


def identity(keys):
    class Handler(BaseHTTPRequestHandler):
        def reply(self):
            self.rfile.read(int(self.headers.get("Content-Length") or 0))
            if self.path == "/jwks":
                body = keys.jwks
            else:
                body = {"expires_in": 300, "access_token": keys.token(
                    ["zangar-platform-core"], "svc-home", "service-home", [])}
            data = json.dumps(body).encode()
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        do_GET = do_POST = reply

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
    issuer_url = identity(keys)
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

        core = Service("platform-core", logs, {**base("platform_db"), "ZANGAR_CORE_CLIENTS": "svc-home=home",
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
    finally:
        for service in services:
            service.stop()
        subprocess.run(["docker", "rm", "-f", container], capture_output=True)
        os.remove(keys.path)
        print("logs: " + logs)


if __name__ == "__main__":
    main()
