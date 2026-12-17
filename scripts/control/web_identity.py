"""Bind just the DEV Control BFF to the existing operator flow. Run inside protected dev."""
import json
import os
import sys
import urllib.error
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "platform/identity/scripts"))
import kc_realm
import render_env

IDENTITY = "srv-dc8db36tlv9c73fc6qi0"
HOME = "srv-dc9ft5ui0phs73aj4ig0"
WEB = "srv-dchvjh8n74is73b63fb0"
ISSUER = "https://zangar-identity-dev.onrender.com"
ORIGIN = "https://zangar-control-dev.onrender.com"
CLIENT = "zangar-control-web"
ROOT = "/admin/realms/zangar-dev"


def spec():
    realm, clients = kc_realm.desired_state("dev")
    if realm["realm"] != "zangar-dev" or not kc_realm.CONTROL_DEV_SMS:
        raise SystemExit("Review operator policy before switching flows")
    web = next(c for c in clients if c["clientId"] == "zangar-control")
    web.update(clientId=CLIENT, publicClient=False, clientAuthenticatorType="client-secret",
               name="ZANGAR Control Web", description="DEV operator BFF",
               redirectUris=[ORIGIN + "/login/oauth2/code/control"], optionalClientScopes=[])
    web["attributes"].pop("zangar.native.otp", None)
    web["attributes"]["post.logout.redirect.uris"] = ORIGIN + "/"
    web["x-zangar"]["scopeRoles"] = ["control"]
    return web


def read(service, key, optional=False):
    os.environ["SID"] = service
    try:
        value = render_env.call("GET", key)["value"]
    except urllib.error.HTTPError as exc:
        if optional and exc.code == 404:
            return ""
        raise
    if not value.strip() or value.startswith("unset-"):
        raise SystemExit("Missing " + key)
    return value


def sync(service, key, value):
    if read(service, key, optional=True) == value:
        print(key, "already configured")
        return
    render_env.call("PUT", key, json.dumps({"value": value}).encode())
    if read(service, key) != value:
        raise SystemExit("Readback failed for " + key)
    print(key, "updated")


def allowed_clients(current):
    ids = [s.strip() for s in current.split(",") if s.strip()]
    if "zangar-control" not in ids:
        raise SystemExit("Unexpected DEV allowlist")
    return ",".join(dict.fromkeys(ids + [CLIENT]))


def provision():
    web = spec()
    if read(WEB, "ZANGAR_ISSUER") != ISSUER + "/realms/zangar-dev" or read(WEB, "ZANGAR_HOME_SERVICES_URL") != "https://zangar-dev-home-services.onrender.com":
        raise SystemExit("Unexpected Control Web target")
    allowed = allowed_clients(read(HOME, "OIDC_ALLOWED_CLIENTS"))
    for key, source in [("KC_ADMIN_USER", "KC_BOOTSTRAP_ADMIN_USERNAME"),
                        ("KC_ADMIN_PASSWORD", "KC_BOOTSTRAP_ADMIN_PASSWORD"),
                        ("KC_EDGE_SECRET", "ZANGAR_ADMIN_EDGE_SECRET")]:
        os.environ[key] = read(IDENTITY, source)
    admin = kc_realm.Admin(ISSUER, dry=False)
    alias, flow = kc_realm.flow_spec(web)
    if alias != "zangar-browser-control-dev-sms" or kc_realm.live_signature(admin, ROOT, alias) != kc_realm.signature(flow):
        raise SystemExit("Existing operator flow differs from policy; no changes made")
    bindings = {f["alias"]: f["id"] for f in admin.get(ROOT + "/authentication/flows")}
    mobile = admin.get(ROOT + "/clients?clientId=zangar-control")
    if len(mobile) != 1 or mobile[0].get("authenticationFlowBindingOverrides", {}).get("browser") != bindings[alias]:
        raise SystemExit("Unexpected mobile operator flow; no changes made")
    # No changes to the shared flow, realm settings, accounts, roles or other clients.
    kc_realm.reconcile_clients(admin, "zangar-dev", [web], destructive=False)
    result = admin.get(ROOT + "/clients?clientId=" + CLIENT)
    if len(result) != 1 or result[0]["clientId"] != CLIENT:
        raise SystemExit("Control Web client not found")
    path = ROOT + "/clients/" + result[0]["id"]
    actual = admin.get(path)
    fields = ["clientId", "redirectUris", "publicClient", "clientAuthenticatorType", "standardFlowEnabled",
              "directAccessGrantsEnabled", "implicitFlowEnabled", "serviceAccountsEnabled", "fullScopeAllowed"]
    if any(actual.get(k) != web[k] for k in fields) or actual["attributes"].get("pkce.code.challenge.method") != "S256":
        raise SystemExit("Unexpected client policy")
    if actual["authenticationFlowBindingOverrides"].get("browser") != bindings[alias]:
        raise SystemExit("Login binding failed")
    if {r["name"] for r in admin.get(path + "/scope-mappings/realm")} != {"control"}:
        raise SystemExit("Unexpected role scope")
    if any(a.startswith("DRIFT") for a in admin.actions):
        raise SystemExit("Review client drift before enabling login")
    secret = admin.get(path + "/client-secret")["value"]
    if not secret or not secret.strip("*"):
        raise SystemExit("Missing confidential client secret")
    sync(HOME, "OIDC_ALLOWED_CLIENTS", allowed)
    sync(WEB, "CONTROL_WEB_OIDC_SECRET", secret)
    print("DEV operator flow and BFF client verified; no OTP requested")


if __name__ == "__main__":
    if os.environ.get("GITHUB_REF") != "refs/heads/main":
        raise SystemExit("Use the protected DEV workflow on main")
    provision()
