#!/usr/bin/env python3
"""DEV only: give the Beauty service its Keycloak role-assignment settings and Control bootstrap, then redeploy Beauty alone.

Sources (nothing comes from Git or GitHub inputs):
  * Identity admin user/password and admin edge secret: env vars of the Render service zangar-identity-dev;
  * KC_ROLE_CLIENT_SECRET and KC_PRO_ROLE_ID: read from Keycloak's admin API (realm zangar-dev);
  * ZANGAR_CONTROL_BOOTSTRAP_SUPER_ADMINS: the env var of the same name on zangar-dev-home-services, copied as is, or
    (dev-test-operator) the subject of the synthetic DEV Control test account, looked up in Keycloak.
Every value is masked for the runner and never printed or written to a file. Everything is read and verified before the first write;
only zangar-dev-beauty is written and redeployed (its current live image, by digest).

Env: RENDER_API_KEY, BOOTSTRAP_MODE = copy-from-home-services (default) | dev-test-operator | skip, GITHUB_ENV (receives PUBLIC_URL)."""
import importlib.util
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
REALM = "zangar-dev"
ROLE_CLIENT = "zangar-beauty-roles"
BEAUTY = "zangar-dev-beauty"
HOME_SERVICES = "zangar-dev-home-services"
IDENTITY = "zangar-identity-dev"
IMAGE = "ghcr.io/adatkashov/zangar-beauty"
BOOTSTRAP = "ZANGAR_CONTROL_BOOTSTRAP_SUPER_ADMINS"
# The synthetic DEV Control account of services/home-services/ops/dev_device_fixtures.py (a test keeps them equal).
TEST_OPERATOR, TEST_OPERATOR_PHONE = "zangar-demo-control", "+77019990004"
API = "https://api.render.com/v1"


def _load(name):
    spec = importlib.util.spec_from_file_location(name, REPO / "platform/identity/scripts" / (name + ".py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def mask(value):
    for line in value.splitlines():
        if line:
            print("::add-mask::" + line.replace("%", "%25"), flush=True)


def fail(message):
    raise SystemExit("::error::" + message)


class Render:
    def __init__(self):
        self.env_api = _load("render_env")

    def _call(self, method, path, body=None):
        req = urllib.request.Request(API + path, data=json.dumps(body).encode() if body is not None else None, method=method,
                                     headers={"Authorization": "Bearer " + os.environ["RENDER_API_KEY"], "Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=30) as r:
                return json.loads(r.read() or b"{}")
        except urllib.error.HTTPError as e:
            raise SystemExit("::error::render api error %s for %s %s" % (e.code, method, path.split("?")[0]))  # body may hold values

    def service(self, name):
        rows = self._call("GET", "/services?name=%s&limit=5" % name)
        return next((r["service"] for r in rows if r["service"]["name"] == name), None)

    def get(self, sid, key):
        os.environ["SID"] = sid
        try:
            return self.env_api.call("GET", key).get("value", "")
        except urllib.error.HTTPError as e:
            if e.code == 404:
                return ""
            raise SystemExit("::error::render api error %s for get %s" % (e.code, key))

    def put(self, sid, key, value):
        os.environ["SID"] = sid
        try:
            self.env_api.call("PUT", key, json.dumps({"value": value}).encode())
        except urllib.error.HTTPError as e:
            raise SystemExit("::error::render api error %s for put %s" % (e.code, key))

    def deploys(self, sid):
        return [row["deploy"] for row in self._call("GET", "/services/%s/deploys?limit=20" % sid)]

    def deploy(self, sid, image):
        return self._call("POST", "/services/%s/deploys" % sid, {"imageUrl": image}).get("id", "")

    def deploy_status(self, sid, deploy_id):
        return self._call("GET", "/services/%s/deploys/%s" % (sid, deploy_id)).get("status", "")


class Keycloak:
    def __init__(self, url, user, password, edge):
        # kc_realm.Admin is the exact auth path realm-apply uses (password grant, edge header, trimmed retry); it reads the environment.
        os.environ.pop("KC_ADMIN_CLIENT_ID", None)
        os.environ.update(KC_ADMIN_USER=user, KC_ADMIN_PASSWORD=password, KC_EDGE_SECRET=edge)
        self.url, self.edge = url, edge
        self.admin = _load("kc_realm").Admin(url, dry=False)

    def wait_ready(self):
        for _ in range(90):
            try:
                with urllib.request.urlopen(self.url + "/health/ready", timeout=20):
                    return
            except OSError:
                time.sleep(10)
        fail("identity service did not become ready")

    def role_client_secret(self):
        found = self.admin.get("/admin/realms/%s/clients?clientId=%s" % (REALM, ROLE_CLIENT))
        if not found:
            fail("client %s not found in realm %s: run Identity Realm Apply first" % (ROLE_CLIENT, REALM))
        c = found[0]
        if c.get("publicClient") or not c.get("serviceAccountsEnabled"):
            fail("client %s is not a confidential service-account client" % ROLE_CLIENT)
        return self.admin.get("/admin/realms/%s/clients/%s/client-secret" % (REALM, c["id"])).get("value", "")

    def pro_role_id(self):
        return self.admin.get("/admin/realms/%s/roles/pro" % REALM).get("id", "")

    def test_operator_subject(self):
        """Subject of the DEV Control test account; empty unless it exists, is enabled and carries the fixture phone."""
        query = urllib.parse.urlencode({"username": TEST_OPERATOR, "exact": "true"})
        found = self.admin.get("/admin/realms/%s/users?%s" % (REALM, query))
        account = found[0] if len(found) == 1 else {}
        phone = account.get("attributes", {}).get("phone_number")
        return account.get("id", "") if account.get("enabled") and phone == [TEST_OPERATOR_PHONE] else ""

    def verify_client(self, secret):
        """The same client_credentials call Beauty makes (realm token endpoint). Only the status is reported."""
        form = urllib.parse.urlencode({"grant_type": "client_credentials", "client_id": ROLE_CLIENT, "client_secret": secret}).encode()
        req = urllib.request.Request("%s/realms/%s/protocol/openid-connect/token" % (self.url, REALM), data=form, method="POST",
                                     headers={"Content-Type": "application/x-www-form-urlencoded", "X-Zangar-Edge-Secret": self.edge})
        try:
            with urllib.request.urlopen(req, timeout=60):
                return
        except urllib.error.HTTPError as e:
            fail("client_credentials check for %s refused with HTTP %s" % (ROLE_CLIENT, e.code))


def require(value, what):
    if not value or value.startswith("unset-"):
        fail(what + " is not set")
    mask(value)
    return value


def live_image(render, sid):
    """Digest-pinned image of the live deploy, so the redeploy changes configuration only."""
    live = next((d for d in render.deploys(sid) if d.get("status") == "live"), None)
    image = (live or {}).get("image") or {}
    ref, sha = image.get("ref", ""), image.get("sha", "")
    if ref.startswith(IMAGE + "@sha256:"):
        return ref
    if ref.startswith((IMAGE + ":", IMAGE + "@")) and sha.startswith("sha256:"):
        return IMAGE + "@" + sha
    fail("cannot determine the live image digest of %s: run Beauty Deploy first" % BEAUTY)


def run(render, keycloak_factory, bootstrap_mode, sleep=time.sleep):
    if bootstrap_mode not in ("copy-from-home-services", "dev-test-operator", "skip"):
        fail("unknown bootstrap mode")
    services = {name: render.service(name) for name in (BEAUTY, IDENTITY, HOME_SERVICES)}
    for name, svc in services.items():
        if not svc:
            fail("Render service %s not found" % name)
    beauty, identity = services[BEAUTY], services[IDENTITY]
    if beauty["serviceDetails"].get("plan") != "free":
        fail(BEAUTY + " is not on the free plan")
    public_url = beauty["serviceDetails"]["url"].rstrip("/")
    identity_url = identity["serviceDetails"]["url"].rstrip("/")
    image = live_image(render, beauty["id"])

    wanted = {}
    if bootstrap_mode == "copy-from-home-services":
        subjects = render.get(services[HOME_SERVICES]["id"], BOOTSTRAP).strip()
        if not subjects:
            fail("%s is not set on %s, so there is nothing to copy and no operator is invented. Nothing was changed. "
                 "Set it there first, or run with bootstrap=skip to configure only the KC_* variables." % (BOOTSTRAP, HOME_SERVICES))
        mask(subjects)
        for subject in subjects.split(","):
            mask(subject.strip())
        wanted[BOOTSTRAP] = subjects

    user = require(render.get(identity["id"], "KC_BOOTSTRAP_ADMIN_USERNAME"), "identity admin user")
    password = require(render.get(identity["id"], "KC_BOOTSTRAP_ADMIN_PASSWORD"), "identity admin password")
    edge = require(render.get(identity["id"], "ZANGAR_ADMIN_EDGE_SECRET"), "identity admin edge secret")
    kc = keycloak_factory(identity_url, user, password, edge)
    kc.wait_ready()
    secret = require(kc.role_client_secret(), "secret of " + ROLE_CLIENT)
    role_id = require(kc.pro_role_id(), "id of realm role pro")
    kc.verify_client(secret)
    print("client_credentials check for %s OK" % ROLE_CLIENT)
    if bootstrap_mode == "dev-test-operator":
        wanted[BOOTSTRAP] = require(kc.test_operator_subject(), "DEV Control test account")

    wanted.update(KC_BASE_URL=identity_url, KC_REALM=REALM, KC_ROLE_CLIENT_ID=ROLE_CLIENT,
                  KC_ROLE_CLIENT_SECRET=secret, KC_PRO_ROLE_ID=role_id, KC_EDGE_SECRET=edge)
    for key, value in wanted.items():
        if render.get(beauty["id"], key) == value:
            print(key + " already in sync")
        else:
            render.put(beauty["id"], key, value)
            print(key + " synced")
    if bootstrap_mode == "skip":
        print("::warning::%s left unchanged (bootstrap=skip)" % BOOTSTRAP)

    deploy_id = render.deploy(beauty["id"], image)
    if not deploy_id:
        fail("deploy not accepted")
    print("deploy %s of %s" % (deploy_id, image))
    for _ in range(90):
        status = render.deploy_status(beauty["id"], deploy_id)
        print("deploy status: " + status, flush=True)
        if status == "live":
            return public_url
        if status in ("build_failed", "update_failed", "canceled", "deactivated"):
            break
        sleep(20)
    fail("deploy did not become live")


def main():
    if not os.environ.get("RENDER_API_KEY"):
        fail("missing RENDER_API_KEY")
    url = run(Render(), Keycloak, os.environ.get("BOOTSTRAP_MODE") or "copy-from-home-services")
    with open(os.environ["GITHUB_ENV"], "a", encoding="utf-8") as env:
        env.write("PUBLIC_URL=%s\n" % url)


if __name__ == "__main__":
    sys.exit(main())
