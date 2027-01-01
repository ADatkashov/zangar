#!/usr/bin/env python3
"""DEV only: read or switch the global data channel (ADR-025) between Home Services, Beauty and platform-core.

Settings are written to the Render services through the Render API (Terraform ignores env_vars after creation) and each
written service is redeployed with its CURRENT live image. The client secrets of zangar-svc-home / zangar-svc-beauty are read
from Keycloak (Identity Realm Apply creates the clients), masked and never printed. Everything is read and checked before
the first write.

Env: RENDER_API_KEY, CHANNEL_MODE = status (default, read only) | on | off."""
import base64
import importlib.util
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
_spec = importlib.util.spec_from_file_location("beauty_identity_env", HERE / "beauty-identity-env.py")
base = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(base)
fail, mask, require = base.fail, base.mask, base.require

CORE = "zangar-dev-platform-core"
IMAGES = {CORE: "ghcr.io/adatkashov/zangar-platform-core",
          base.HOME_SERVICES: "ghcr.io/adatkashov/zangar-home-services",
          base.BEAUTY: "ghcr.io/adatkashov/zangar-beauty"}
DOMAINS = {base.HOME_SERVICES: ("zangar-svc-home", "home"), base.BEAUTY: ("zangar-svc-beauty", "beauty")}
AUDIENCE = "zangar-platform-core"
SECRET = "ZANGAR_GLOBAL_CLIENT_SECRET"
CORE_SWITCHES = ("ZANGAR_CORE_TRUST_ENABLED", "ZANGAR_CORE_IDENTITY_ENABLED")
DOMAIN_SWITCHES = ("ZANGAR_GLOBAL_ENABLED", "ZANGAR_GLOBAL_IDENTITY_ENABLED")
SHOWN = {CORE: ("ZANGAR_CORE_CLIENTS",) + CORE_SWITCHES,
         **{name: DOMAIN_SWITCHES + ("ZANGAR_PLATFORM_CORE_URL", "ZANGAR_GLOBAL_CLIENT_ID") for name in DOMAINS}}


class Keycloak(base.Keycloak):
    def client_secret(self, client):
        found = self.admin.get("/admin/realms/%s/clients?clientId=%s" % (base.REALM, client))
        if not found:
            fail("client %s not found in realm %s: run Identity Realm Apply (mode apply) first" % (client, base.REALM))
        c = found[0]
        if c.get("publicClient") or not c.get("serviceAccountsEnabled"):
            fail("client %s is not a confidential service-account client" % client)
        return self.admin.get("/admin/realms/%s/clients/%s/client-secret" % (base.REALM, c["id"])).get("value", "")

    def claims(self, client, secret):
        """Claims of a client_credentials token, asked exactly as the service asks. The token is not kept."""
        form = urllib.parse.urlencode({"grant_type": "client_credentials", "client_id": client, "client_secret": secret}).encode()
        req = urllib.request.Request("%s/realms/%s/protocol/openid-connect/token" % (self.url, base.REALM), data=form,
                                     method="POST", headers={"Content-Type": "application/x-www-form-urlencoded"})
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                payload = json.loads(r.read())["access_token"].split(".")[1]
        except urllib.error.HTTPError as e:
            fail("client_credentials check for %s refused with HTTP %s" % (client, e.code))
        return json.loads(base64.urlsafe_b64decode(payload + "=" * (-len(payload) % 4)))


def live_image(render, sid, repo, name):
    live = next((d for d in render.deploys(sid) if d.get("status") == "live"), None)
    image = (live or {}).get("image") or {}
    ref, sha = image.get("ref", ""), image.get("sha", "")
    if ref.startswith(repo + "@sha256:"):
        return ref
    if ref.startswith((repo + ":", repo + "@")) and sha.startswith("sha256:"):
        return repo + "@" + sha
    fail("cannot determine the live image digest of %s: deploy it first" % name)


def apply(render, sid, name, values, image, sleep):
    for key, value in values.items():
        if render.get(sid, key) == value:
            print(name + ": " + key + " already in sync")
        else:
            render.put(sid, key, value)
            print(name + ": " + key + " written")
    deploy_id = render.deploy(sid, image)
    if not deploy_id:
        fail("deploy of %s not accepted" % name)
    for _ in range(90):
        status = render.deploy_status(sid, deploy_id)
        if status == "live":
            print(name + ": redeployed " + image)
            return
        if status in ("build_failed", "update_failed", "canceled", "deactivated"):
            break
        sleep(20)
    fail("deploy of %s did not become live" % name)


def run(render, keycloak_factory, mode, sleep=time.sleep):
    if mode not in ("status", "on", "off"):
        fail("unknown mode")
    services = {name: render.service(name) for name in IMAGES}
    for name, svc in services.items():
        if not svc:
            fail("Render service %s not found" % name)
        if svc["serviceDetails"].get("plan") != "free":
            fail(name + " is not on the free plan")
    ids = {name: svc["id"] for name, svc in services.items()}

    if mode == "status":
        for name, keys in SHOWN.items():
            for key in keys:
                print("%s: %s = %s" % (name, key, render.get(ids[name], key) or "(not set)"))
        for name in DOMAINS:
            print("%s: %s %s" % (name, SECRET, "is set" if render.get(ids[name], SECRET) else "(not set)"))
        return

    images = {name: live_image(render, ids[name], repo, name) for name, repo in IMAGES.items()}
    if mode == "off":
        # Senders first: a switched-off platform module refuses events and they become dead letters.
        # Every sender is tried even when one fails, so that as few as possible keep copying.
        failed = []
        for name in DOMAINS:
            try:
                apply(render, ids[name], name, {key: "false" for key in DOMAIN_SWITCHES}, images[name], sleep)
            except SystemExit as e:
                print(e)
                failed.append(name)
        if failed:
            fail("not switched off: %s; platform-core was left on, run off again" % ", ".join(failed))
        apply(render, ids[CORE], CORE, {key: "false" for key in CORE_SWITCHES}, images[CORE], sleep)
        return

    identity = render.service(base.IDENTITY)
    if not identity:
        fail("Render service %s not found" % base.IDENTITY)
    url = identity["serviceDetails"]["url"].rstrip("/")
    user = require(render.get(identity["id"], "KC_BOOTSTRAP_ADMIN_USERNAME"), "identity admin user")
    password = require(render.get(identity["id"], "KC_BOOTSTRAP_ADMIN_PASSWORD"), "identity admin password")
    edge = require(render.get(identity["id"], "ZANGAR_ADMIN_EDGE_SECRET"), "identity admin edge secret")
    kc = keycloak_factory(url, user, password, edge)
    kc.wait_ready()
    secrets = {}
    for client, _ in DOMAINS.values():
        secrets[client] = require(kc.client_secret(client), "secret of " + client)
        claims = kc.claims(client, secrets[client])
        audience = claims.get("aud")
        if claims.get("azp") != client or AUDIENCE not in ([audience] if isinstance(audience, str) else audience or []):
            fail("token of %s would be refused by platform-core (azp or audience): run Identity Realm Apply" % client)
        print("client_credentials check for %s OK" % client)

    # platform-core first, so that no event arrives at a switched-off module.
    core_values = {"ZANGAR_CORE_CLIENTS": ",".join("%s=%s" % pair for pair in DOMAINS.values()),
                   **{key: "true" for key in CORE_SWITCHES}}
    apply(render, ids[CORE], CORE, core_values, images[CORE], sleep)
    core_url = services[CORE]["serviceDetails"]["url"].rstrip("/")
    for name, (client, _) in DOMAINS.items():
        values = {"ZANGAR_PLATFORM_CORE_URL": core_url,
                  "ZANGAR_GLOBAL_TOKEN_URL": "%s/realms/%s/protocol/openid-connect/token" % (url, base.REALM),
                  "ZANGAR_GLOBAL_CLIENT_ID": client, SECRET: secrets[client],
                  **{key: "true" for key in DOMAIN_SWITCHES}}
        apply(render, ids[name], name, values, images[name], sleep)


def main():
    if not os.environ.get("RENDER_API_KEY"):
        fail("missing RENDER_API_KEY")
    run(base.Render(), Keycloak, os.environ.get("CHANNEL_MODE") or "status")


if __name__ == "__main__":
    sys.exit(main())
