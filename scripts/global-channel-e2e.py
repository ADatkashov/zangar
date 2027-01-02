#!/usr/bin/env python3
"""Local end-to-end run of the global data channel (ADR-025): Home Services and Beauty <-> platform-core.

Everything is disposable: one PostgreSQL container with three databases, a throwaway signing key served as the
Identity JWKS and token endpoint, and the three bootJars on 127.0.0.1. Nothing outside this machine is called. It
covers: the switches off; an event from each domain to the central audit, an outage of platform-core, its module off
and on again; the rollback of the domain switches; then the identity part with a deletion that needs both domains:
backfill and reconciliation, an opt-out made in one domain applying in the other (both directions), a resync, a
deletion blocked by one domain and later cleared, one waiting while a domain is down, a pg_dump/pg_restore of
platform_db with the deletions replayed; and everything switched off again.

    for s in platform-core home-services beauty; do (cd services/$s && ./gradlew bootJar); done
    python3 scripts/global-channel-e2e.py

Needs docker, openssl and java 21. It does not cover real Identity clients, TLS, database roles or several shards.
The Identity admin API is a stand-in in this script.
"""
import base64
import json
import os
from pathlib import Path
import re
import socket
import subprocess
import tempfile
import threading
import time
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.error import HTTPError, URLError
from urllib.parse import parse_qs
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
                client = parse_qs(sent.decode())["client_id"][0]
                body = {"expires_in": 300, "access_token": keys.token(
                    ["zangar-platform-core"], client, "service-account-" + client, [])}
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
            subprocess.run(["java", "-jar", str(self.jar)], env=env, stdout=out, stderr=out, check=True, timeout=180)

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

    def number(database, sql):
        return int(psql(database, sql))

    def step(text):
        print("ok: " + text, flush=True)

    try:
        wait("postgres", lambda: subprocess.run(
            ["docker", "exec", container, "pg_isready", "-h", "127.0.0.1"], capture_output=True).returncode == 0)
        for database in ("home_db", "beauty_db", "platform_db"):
            psql("postgres", "CREATE DATABASE " + database)
        port = subprocess.run(["docker", "port", container, "5432"], check=True, capture_output=True,
                              text=True).stdout.strip().rsplit(":", 1)[1]

        def base(database):
            return {"PORT": str(free_port()), "DB_URL": f"jdbc:postgresql://127.0.0.1:{port}/{database}",
                    "DB_USER": "postgres", "DB_PASSWORD": PASSWORD, "OIDC_ISSUER": ISSUER,
                    "OIDC_JWK_SET_URI": issuer_url + "/jwks", "OIDC_AUDIENCE": "zangar-api"}

        core = Service("platform-core", logs, {**base("platform_db"),
                       "ZANGAR_CORE_CLIENTS": "svc-home=home,svc-beauty=beauty",
                       "ZANGAR_CORE_IDENTITY_ERASURE_DOMAINS": "home,beauty",
                       "ZANGAR_CORE_TRUST_READERS": "operator-1"})

        def domain(name, database, client):
            return Service(name, logs, {**base(database),
                              "ZANGAR_PLATFORM_CORE_URL": "http://127.0.0.1:" + core.env["PORT"],
                              "ZANGAR_GLOBAL_TOKEN_URL": issuer_url + "/token",
                              "ZANGAR_GLOBAL_CLIENT_ID": client, "ZANGAR_GLOBAL_CLIENT_SECRET": PASSWORD,
                              "ZANGAR_GLOBAL_RELAY_INTERVAL": "PT1S"})

        home = domain("home-services", "home_db", "svc-home")
        beauty = domain("beauty", "beauty_db", "svc-beauty")
        beauty.env["ZANGAR_CONTROL_BOOTSTRAP_SUPER_ADMINS"] = "ctl-1"
        services = [home, beauty, core]
        for service in (core, home, beauty):
            service.migrate()

        operator = lambda: keys.token(["zangar-api", "zangar-control-api"], "control", "operator-1", ["control"])
        beauty_admin = lambda: keys.token(["zangar-api", "zangar-control-api"], "zangar-control", "ctl-1", ["control"])
        consumer = lambda subject: keys.token(["zangar-api"], "zangar-client", subject, ["consumer"])

        def ok(service, method, path, token, body=None):
            status, answer = call(method, service.url(path), token, body)
            assert status in (200, 201, 204), f"{service.name} refused {method} {path}: {status}"
            return answer

        def request_deletion(subject):
            ok(home, "POST", "/api/v1/me/account-deletion", consumer(subject), {"confirm": True})

        def invite(subject):
            ok(beauty, "POST", "/api/v1/control/admins", beauty_admin(),
               {"subject": subject, "displayName": "Synthetic", "role": "support"})

        def register_device(subject):
            ok(beauty, "PUT", "/api/v1/notifications/devices", consumer(subject),
               {"app": "client", "installationId": str(uuid.uuid4()), "platform": "android",
                "token": "synthetic-" + uuid.uuid4().hex, "locale": "ru"})

        def push(service, subject, value=None):
            path = "/api/v1/notifications/preferences?app=client"
            if value is None:
                return ok(service, "GET", path, consumer(subject))["pushEnabled"]
            return ok(service, "PUT", path, consumer(subject), {"pushEnabled": value})

        def audited(actor, action):
            page = ok(core, "GET", "/api/v1/control/security/audit/events?limit=50&actor=" + actor, operator())
            return json.dumps(page).count('"' + action + '"')

        def deletions_audited(subject):
            return audited(subject, "account_deletion_requested")

        def queued(database):
            return number(database, "SELECT count(*) FROM global_outbox WHERE delivered_at IS NULL")

        def total(database):
            return number(database, "SELECT count(*) FROM global_outbox")

        def idle():
            return queued("home_db") == 0 and queued("beauty_db") == 0

        def caught_up():
            """Both domains sent everything and applied their identity stream up to its head."""
            if not idle():
                return False
            for database, stream in (("home_db", "identity-home"), ("beauty_db", "identity-beauty")):
                head = number("platform_db", f"SELECT head FROM core.global_stream WHERE stream = '{stream}'")
                position = number(database, "SELECT coalesce(max(position), 0) FROM global_cursor "
                                  f"WHERE stream = '{stream}'")
                if position < head:
                    return False
            return True

        def restart(service, **env):
            service.stop()
            service.start(**env)

        def disabled_stays_false(subject, seconds=8):
            end = time.time() + seconds
            while time.time() < end:
                assert subject not in disabled, "the shared sign-in was disabled too early: " + subject
                time.sleep(1)

        channel = {"ZANGAR_GLOBAL_ENABLED": "true"}
        deleting = {"ZANGAR_ACCOUNT_DELETION_EXECUTE": "true", "ZANGAR_ACCOUNT_DELETION_GRACE_DAYS": "0",
                    "ZANGAR_ACCOUNT_DELETION_SWEEP_INITIAL_MS": "2000", "ZANGAR_ACCOUNT_DELETION_SWEEP_MS": "2000",
                    "KC_BASE_URL": issuer_url, "KC_REALM": "e2e", "KC_ADMIN_CLIENT_ID": "home-admin",
                    "KC_ADMIN_CLIENT_SECRET": PASSWORD, "KC_EDGE_SECRET": PASSWORD}
        trust_only = {"ZANGAR_CORE_TRUST_ENABLED": "true"}
        modules = {**trust_only, "ZANGAR_CORE_IDENTITY_ENABLED": "true", "ZANGAR_CORE_COMPANIES_ENABLED": "true"}

        # Everything off: nothing is queued or sent.
        core.start()
        home.start()
        beauty.start()
        invite("e2e-off-operator")
        register_device("e2e-off-consumer")
        request_deletion("e2e-off")
        time.sleep(3)
        assert total("home_db") == 0 and total("beauty_db") == 0
        step("switches off: both domains work and queue nothing")

        # An event from each domain with only the channel on: the trust module alone is enough, because neither domain
        # sends anything else (an unknown type would end as a dead letter).
        restart(core, **trust_only)
        restart(home, **channel)
        restart(beauty, **channel)
        request_deletion("e2e-first")
        invite("e2e-beauty-first")
        wait("delivery", lambda: deletions_audited("e2e-first") == 1 and audited("ctl-1", "operator.invited") == 1
             and idle(), 60)
        assert psql("home_db", "SELECT count(*) FROM global_outbox WHERE payload <> '{}'::jsonb") == "0"
        assert psql("beauty_db", "SELECT count(*) FROM global_outbox WHERE payload <> '{}'::jsonb") == "0"
        register_device("e2e-audit-only")
        time.sleep(3)
        assert number("beauty_db", "SELECT count(*) FROM global_outbox "
                      "WHERE event_type <> 'trust.security_event.recorded'") == 0
        step("one event from each domain reached the central audit once; delivered rows keep no payload; with only "
             "the channel on Beauty queued nothing but audit events")

        core.stop()
        request_deletion("e2e-outage")
        invite("e2e-beauty-outage")
        time.sleep(3)
        assert queued("home_db") == 1 and queued("beauty_db") >= 1
        core.start(**trust_only)
        wait("delivery after the outage", lambda: deletions_audited("e2e-outage") == 1
             and audited("ctl-1", "operator.invited") == 2 and idle(), 240)
        step("both domains' events waited through a platform-core outage and arrived once")

        restart(core, ZANGAR_CORE_TRUST_ENABLED="false")
        request_deletion("e2e-module-off")
        invite("e2e-beauty-module-off")
        time.sleep(4)
        assert queued("home_db") == 1 and queued("beauty_db") >= 1
        restart(core, **trust_only)
        wait("delivery after switching the module on", lambda: deletions_audited("e2e-module-off") == 1
             and audited("ctl-1", "operator.invited") == 3 and idle(), 240)
        assert deletions_audited("e2e-first") == 1 and deletions_audited("e2e-outage") == 1
        step("with the trust module off the events waited; switched on again they arrived once")

        restart(home)
        restart(beauty)
        before = (total("home_db"), total("beauty_db"))
        request_deletion("e2e-rollback")
        invite("e2e-beauty-rollback")
        time.sleep(3)
        assert (total("home_db"), total("beauty_db")) == before and deletions_audited("e2e-rollback") == 0
        assert audited("ctl-1", "operator.invited") == 3
        assert psql("home_db", "SELECT count(*) FROM security_event WHERE actor_subject = 'e2e-rollback'") == "1"
        step("rollback: with the domain switches off nothing is queued and the local journals still record")

        # The identity part, deletions needing both domains. These people exist before the switch.
        person, other = "e2e-person", "e2e-other"
        for subject in (person, other):
            ok(home, "PUT", "/api/v1/me/profile", consumer(subject), {"displayName": "Synthetic"})
            register_device(subject)

        def records(subject, source=None):
            where = "" if source is None else f" AND source = '{source}'"
            return number("platform_db", "SELECT count(*) FROM core.identity_record WHERE subject = '" + subject
                          + "' AND NOT removed" + where)

        identity_on = {**channel, **deleting, "ZANGAR_GLOBAL_IDENTITY_ENABLED": "true",
                       "ZANGAR_GLOBAL_PULL_INTERVAL": "PT1S", "ZANGAR_GLOBAL_ERASURE_INTERVAL": "PT1S",
                       "ZANGAR_GLOBAL_BACKFILL_INTERVAL": "PT1S", "ZANGAR_GLOBAL_RECONCILE_INTERVAL": "PT2S"}
        beauty_on = {**channel, "ZANGAR_GLOBAL_IDENTITY_ENABLED": "true", "ZANGAR_GLOBAL_COMPANIES_ENABLED": "true",
                     "ZANGAR_GLOBAL_BACKFILL_GENERATION": "1", "ZANGAR_GLOBAL_RECONCILE_INTERVAL": "PT2S"}
        restart(core, **modules)
        restart(home, **identity_on)
        restart(beauty, **beauty_on)

        def home_reconciled():
            return psql("home_db", "SELECT missing + different + extra FROM global_reconciliation "
                        "WHERE kind = 'PROFILE' AND local_count > 0") == "0"

        def beauty_reconciled():
            last = None
            for line in beauty.log.read_text(errors="replace").splitlines():
                found = re.search(r"reconciliation Report\[kind=DEVICE, local=(\d+), .*?missing=(\d+), different=(\d+)",
                                  line)
                if found:
                    last = found.groups()
            return last is not None and last[0] != "0" and last[1:] == ("0", "0")

        wait("backfill", lambda: records(person, "home") >= 1 and records(person, "beauty") >= 1 and idle(), 120)
        wait("home reconciliation", home_reconciled, 90)
        wait("beauty reconciliation", beauty_reconciled, 90)
        step("both backfills sent what existed before the switch and both reconciliations matched")

        # Opt-outs crossing domains.
        def restricted(subject):
            return number("beauty_db", "SELECT count(*) FROM global_push_restriction WHERE subject = '" + subject
                          + "' AND app = 'client'")

        assert push(home, person) is True and restricted(other) == 0
        push(beauty, person, False)
        wait("opt-out from Beauty in Home", lambda: push(home, person) is False, 60)
        push(home, other, False)
        wait("opt-out from Home in Beauty", lambda: restricted(other) == 1, 60)
        ok(home, "PUT", "/api/v1/me/marketing/consent", consumer(person), {"push": True})
        ok(home, "PUT", "/api/v1/me/marketing/consent", consumer(person), {"push": False})
        wait("marketing withdrawal at the platform", lambda: number(
            "platform_db", "SELECT count(*) FROM core.identity_choice WHERE subject = '" + person
            + "' AND kind = 'consent' AND NOT allowed") >= 1 and idle(), 60)
        step("an opt-out made in Beauty applies in Home and one made in Home applies in Beauty")

        # A snapshot still on its way would write the restrictions back after they are dropped below.
        wait("both domains caught up with the platform", caught_up, 60)

        # Resync: drop what was received and read the streams again.
        psql("home_db", "DELETE FROM global_restriction")
        psql("beauty_db", "DELETE FROM global_push_restriction")
        assert push(home, person) is True
        for database, stream in (("home_db", "identity-home"), ("beauty_db", "identity-beauty")):
            psql(database, "UPDATE global_cursor SET position = 0, generation = generation + 1, recovering = true "
                 f"WHERE stream = '{stream}'")
        wait("resync", lambda: push(home, person) is False and restricted(other) == 1, 60)
        assert not disabled and psql("home_db", "SELECT count(*) FROM global_erasure") == "0"
        assert psql("beauty_db", "SELECT count(*) FROM global_erasure") == "0"
        step("a resync in both domains restored the opt-outs and erased nobody")

        def pending(subject, column):
            return psql("platform_db", f"SELECT {column} FROM core.identity_erasure_request "
                        f"WHERE subject = '{subject}'")

        def devices(subject):
            return number("beauty_db", "SELECT count(*) FROM notification_device WHERE subject = '" + subject + "'")

        def erased_everywhere(subject):
            return (subject in disabled and records(subject) == 0 and devices(subject) == 0 and idle()
                    and pending(subject, "count(*)") == "0"
                    and psql("home_db", "SELECT count(*) FROM global_erasure WHERE subject = '" + subject + "'") == "0"
                    and psql("beauty_db", f"SELECT count(*) FROM global_erasure WHERE subject = '{subject}'") == "0"
                    and number("platform_db", "SELECT count(*) FROM core.identity_erasure_ack WHERE subject_hash = "
                               f"core.identity_subject_hash('{subject}')") == 2)

        # A backup of the platform taken while both people still exist.
        def in_container(*command):
            subprocess.run(["docker", "exec", container, *command], check=True, capture_output=True)

        in_container("pg_dump", "-h", "127.0.0.1", "-U", "postgres", "-Fc", "-f", "/tmp/platform.dump", "platform_db")

        # Blocked by Beauty: the person is an active operator there, which Home cannot know.
        invite(person)
        wait("operator role at the platform", lambda: records(person, "beauty") >= 2 and idle(), 60)
        request_deletion(person)
        wait("blocked deletion", lambda: pending(person, "blocked_by") == "beauty" and psql(
            "beauty_db", "SELECT answer FROM global_erasure WHERE subject = '" + person + "'")
             == "blocked:operator_role", 120)
        disabled_stays_false(person)
        assert psql("home_db", "SELECT count(*) FROM user_profile WHERE subject = '" + person + "'") == "0"
        assert devices(person) == 1
        step("a deletion stayed pending while Beauty refused it: sign-in enabled, Beauty data kept")

        ok(beauty, "POST", f"/api/v1/control/admins/{person}/deactivate", beauty_admin())
        wait("cleared deletion", lambda: erased_everywhere(person), 180)
        step("once Beauty cleared it, both domains and the platform erased the person and the sign-in was disabled")

        # One domain is not enough: Beauty is down and has given no answer.
        beauty.stop()
        request_deletion(other)
        wait("deletion waiting for Beauty", lambda: pending(other, "waiting_for") == "beauty", 90)
        disabled_stays_false(other)
        assert devices(other) == 1 and records(other) >= 1
        beauty.start(**beauty_on)
        wait("deletion after Beauty returned", lambda: erased_everywhere(other), 180)
        step("a deletion waited for the second domain and was completed when it answered")

        # The platform is restored from the backup: the erased people are back in it until the runbook replays them.
        for service in (home, beauty, core):
            service.stop()
        psql("postgres", "DROP DATABASE platform_db WITH (FORCE)")
        psql("postgres", "CREATE DATABASE platform_db")
        in_container("pg_restore", "-h", "127.0.0.1", "-U", "postgres", "--exit-on-error", "-d", "platform_db",
                     "/tmp/platform.dump")
        assert records(person) > 0 and records(other) > 0
        # platform-core README, "Restore": rotate the stream epochs, then each domain sends its completed erasures again.
        core.start(**modules)
        psql("platform_db", "UPDATE core.global_stream SET epoch = gen_random_uuid()")
        home.start(**identity_on)
        beauty.start(**beauty_on)
        for database in ("home_db", "beauty_db"):
            psql(database, "UPDATE global_erasure SET answer = NULL")
            psql(database, "UPDATE global_erasure_log SET replay = true")
        wait("the replayed erasures", lambda: erased_everywhere(person) and erased_everywhere(other)
             and number("home_db", "SELECT count(*) FROM global_erasure_log WHERE replay") == 0
             and number("beauty_db", "SELECT count(*) FROM global_erasure_log WHERE replay") == 0, 180)

        def resynchronised(database, stream):
            epoch = psql("platform_db", f"SELECT epoch FROM core.global_stream WHERE stream = '{stream}'")
            return psql(database, "SELECT count(*) FROM global_cursor WHERE NOT recovering AND stream = "
                        f"'{stream}' AND epoch = '{epoch}'") == "1"

        wait("consumers after the restore", lambda: resynchronised("home_db", "identity-home")
             and resynchronised("beauty_db", "identity-beauty") and idle(), 120)
        wait("nothing left pending", lambda: number("home_db", "SELECT count(*) FROM global_erasure") == 0
             and number("beauty_db", "SELECT count(*) FROM global_erasure") == 0, 120)
        assert records(person) == 0 and records(other) == 0 and devices(person) == 0
        step("after pg_restore of platform_db the replayed deletions erased both people again; both domains resynced")

        # Everything off again: the services behave as before.
        restart(core)
        restart(home, **deleting)
        restart(beauty)
        before = (total("home_db"), total("beauty_db"))
        after = "e2e-after"
        ok(home, "PUT", "/api/v1/me/profile", consumer(after), {"displayName": "Synthetic"})
        register_device(after)
        push(beauty, after, False)
        push(home, after, False)
        ok(home, "PUT", "/api/v1/me/marketing/consent", consumer(after), {"push": True})
        invite("e2e-beauty-after")
        request_deletion(after)
        wait("deletion with the switches off", lambda: after in disabled, 90)
        time.sleep(3)
        assert (total("home_db"), total("beauty_db")) == before and records(after) == 0
        assert devices(after) == 1
        step("everything off again: nothing is queued or sent and an account is deleted as before")
    except BaseException:
        if os.environ.get("E2E_DEBUG"):
            for database in ("home_db", "beauty_db"):
                print(database, psql(database, "SELECT event_type, delivered_at IS NOT NULL, attempts, last_error "
                                     "FROM global_outbox ORDER BY seq DESC LIMIT 8"))
            print(psql("platform_db", "SELECT action, count(*) FROM core.trust_audit_event GROUP BY 1"))
        raise
    finally:
        for service in services:
            service.stop()
        subprocess.run(["docker", "rm", "-f", container], capture_output=True)
        os.remove(keys.path)
        print("logs: " + logs)


if __name__ == "__main__":
    main()
