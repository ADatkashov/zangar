#!/usr/bin/env python3
"""Declarative, idempotent Keycloak realm management for ZANGAR Identity (stdlib only).

  kc_realm.py apply  --env dev      create/reconcile realm, roles, scopes, user profile, clients, flows
  kc_realm.py check  --env dev      drift detection: exit 0 = in sync, exit 2 = drift (nothing is changed)
  kc_realm.py export --env dev -o f partial export (realm + clients, no users) for backup before changes

Safety rules (see platform/identity/README.md):
  * never deletes a realm, user, credential or session;
  * never removes anything it finds that is not declared (extra scopes, mappers, roles) unless
    --allow-destructive is given; undeclared extras are reported as drift instead;
  * re-running `apply` on an up-to-date realm performs zero writes.
Credentials come from the environment (KC_ADMIN_USER/KC_ADMIN_PASSWORD or KC_ADMIN_CLIENT_ID/KC_ADMIN_CLIENT_SECRET)
and are never printed.
"""
import argparse, copy, json, os, sys, time, urllib.error, urllib.parse, urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / "keycloak" / "realms"
# Realm keys managed through dedicated endpoints rather than the realm PUT.
SECTIONS = {"roles", "clientScopes", "userProfile", "defaultRoleComposites", "builtinClients"}
# Service accounts that may only assign named realm roles (fine-grained admin permissions, never realm-management roles).
GRANTABLE = "zangar.service-account.grantable-realm-roles"
ROLE_GRANTERS = {"zangar-beauty-roles": ("pro",)}
PLATFORM_ROLES = "zangar.service-account.platform-roles"
METRICS_CLIENT = "zangar-metrics"
# Domain backends calling platform-core (ADR-025); the audience equals platform-core's zangar.core.service-audience.
DOMAIN_CLIENTS = ("zangar-svc-home", "zangar-svc-beauty")
SERVICE_AUDIENCE = "zangar-platform-core"


def load_json(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))


OTP_CONFIG = {}  # per-environment overrides of the phone OTP authenticator (LOCAL shortens TTL/cooldown for tests)
# Base limit (owner decision): 5 SMS per phone per hour in every environment; the SPI clamps to it too (OtpConfig).
MAX_SMS_PER_PHONE_HOUR = 5
# Temporary elevation for controlled DEV tests (scripts/dev_otp_limits.py). Never declared; ignored by the SPI once expired.
ELEVATION_KEYS = ("otp.elevated.phone.hour", "otp.elevated.until", "otp.elevated.by")
MAX_ELEVATION_SECONDS = 2 * 3600
ELEVATION_TOLERATED = False  # True for dev/local: a live elevation is reported as a note, not as drift
CONTROL_DEV_SMS = False  # ADR-007 amendment 2026-12-06: owner-approved DEV-only exception, control signs in by phone OTP; refused in every other env


def desired_state(env):
    """Merge realm.json + clients/*.json + environments/<env>.json into one desired-state document."""
    realm = load_json(ROOT / "realm.json")
    envcfg = load_json(ROOT / "environments" / f"{env}.json")
    OTP_CONFIG.clear()
    OTP_CONFIG.update(envcfg.get("otp", {}))
    global ELEVATION_TOLERATED
    ELEVATION_TOLERATED = env in ("dev", "local")
    global CONTROL_DEV_SMS
    CONTROL_DEV_SMS = bool(envcfg.get("controlDevSmsException", False))
    realm["realm"] = envcfg["realm"]
    realm["displayName"] = envcfg.get("displayName", envcfg["realm"])
    realm["sslRequired"] = envcfg["sslRequired"]
    clients = []
    for f in sorted((ROOT / "clients").glob("*.json")):
        c = load_json(f)
        sub = envcfg["clients"][c["clientId"]]
        c["redirectUris"] = list(sub["redirectUris"])
        c["attributes"]["post.logout.redirect.uris"] = "##".join(sub["postLogoutRedirectUris"])
        if CONTROL_DEV_SMS and c["clientId"] == "zangar-control":   # same DEV-only exception as the browser flow (ADR-007 / ADR-009 amendments)
            c["attributes"]["zangar.native.otp"] = "true"
            c["attributes"]["zangar.required.role"] = "control"
        if c["clientId"] == "zangar-business":
            enrollment = env == "dev" or (env == "local" and os.getenv("ZANGAR_LOCAL_ENROLLMENT_TEST") == "1")
            c["attributes"]["zangar.business.enrollment"] = str(enrollment).lower()
        clients.append(c)
    validate(env, realm, clients)
    return realm, clients


def validate(env, realm, clients):
    """Static policy checks that must hold for every environment (also run in CI before any apply)."""
    errors = []
    limit = str(OTP_CONFIG.get("otp.rate.phone.hour", MAX_SMS_PER_PHONE_HOUR))
    if not limit.isdigit() or not 1 <= int(limit) <= MAX_SMS_PER_PHONE_HOUR:
        errors.append(f"otp.rate.phone.hour must be 1..{MAX_SMS_PER_PHONE_HOUR}, got {limit!r}")
    if any(key in OTP_CONFIG for key in ELEVATION_KEYS):
        errors.append("an OTP limit elevation is temporary and never part of a declared environment")
    for c in clients:
        cid = c["clientId"]
        if c["attributes"].get("zangar.business.enrollment") == "true" and (
            cid != "zangar-business" or env not in ("dev", "local")
        ):
            errors.append("Business enrollment is enabled only on the Business client in DEV/local")
        if "{{" in json.dumps(c):
            errors.append(f"{cid}: unresolved placeholder")
        if cid != METRICS_CLIENT and PLATFORM_ROLES in c.get("attributes", {}):
            errors.append(f"{cid}: only {METRICS_CLIENT} holds platform roles as a service account")
        if cid == "zangar-api-admin":
            # The single service-account exception (lane D account-security seam in Home Services): a
            # confidential client-credentials client with no user flows and no API audience. Its shape is
            # asserted narrowly here; every other client stays public/code-flow-only below.
            if c.get("publicClient") or not c.get("serviceAccountsEnabled") or c.get("standardFlowEnabled") or c.get("directAccessGrantsEnabled") or c.get("implicitFlowEnabled"):
                errors.append("zangar-api-admin: must be confidential, service-account-only (no user flows)")
            if c.get("redirectUris"):
                errors.append("zangar-api-admin: service clients have no redirect URIs")
            if GRANTABLE in c.get("attributes", {}):
                errors.append("zangar-api-admin: does not assign roles through fine-grained permissions")
            if c.get("fullScopeAllowed"):
                errors.append("zangar-api-admin: fullScopeAllowed must stay false (roles enter its token only via the scope mappings reconcile adds)")
            if set(c.get("defaultClientScopes") or []) != {"basic", "roles", "kc-admin-api"}:
                errors.append("zangar-api-admin: default scopes must be exactly basic+roles+kc-admin-api (roles carries the role mappers; kc-admin-api carries the Admin API audience mapper and the scope AdminRoot requires since 26.8)")
            for role in (r.strip() for r in c["attributes"].get("zangar.service-account.realm-roles", "").split(",")):
                if role not in ("view-users", "manage-users"):
                    errors.append(f"zangar-api-admin: realm role {role!r} is outside the account-security allowlist (view-users, manage-users)")
            continue
        if cid in ROLE_GRANTERS:
            errors += role_granter_errors(cid, c, realm)
            continue
        if cid == METRICS_CLIENT:
            errors += metrics_client_errors(c)
            continue
        if cid in DOMAIN_CLIENTS:
            errors += domain_client_errors(cid, c)
            continue
        if GRANTABLE in c.get("attributes", {}):
            errors.append(f"{cid}: only {sorted(ROLE_GRANTERS)} may be granted role assignment")
        if not c.get("publicClient") or c.get("directAccessGrantsEnabled") or c.get("implicitFlowEnabled") or c.get("serviceAccountsEnabled"):
            errors.append(f"{cid}: must be a public, code-flow-only client (no direct grants/implicit/service account)")
        if c["attributes"].get("pkce.code.challenge.method") != "S256":
            errors.append(f"{cid}: PKCE S256 required")
        for uri in c["redirectUris"] + c["attributes"].get("post.logout.redirect.uris", "").split("##"):
            if "*" in uri or uri in ("+", "/*"):
                errors.append(f"{cid}: wildcard redirect URI {uri}")
            if env in ("prod", "test") and uri and not uri.startswith("https://"):
                errors.append(f"{cid}: {env} requires verified https App Link/Universal Link redirect, got {uri}")
        if c.get("fullScopeAllowed"):
            errors.append(f"{cid}: fullScopeAllowed must be false")
        restricted = any(m.get("protocolMapper") == "zangar-passkey-handoff-mapper" for m in c.get("protocolMappers", []))
        if c["attributes"].get("zangar.passkey") == "true" and not restricted:
            errors.append(f"{cid}: passkeys require the handoff restriction mapper (handoff tokens must carry no roles)")
        if c["attributes"].get("zangar.passkey") == "true" and c.get("x-zangar", {}).get("requiredRole") == "control":
            errors.append(f"{cid}: passkeys are not allowed for operators (password + TOTP stay mandatory)")
        # Native in-app phone sign-in (ADR-009) exists only for the consumer app; the server also needs ZANGAR_NATIVE_OTP=1 (default off).
        if c["attributes"].get("zangar.native.otp") == "true":
            role = c.get("x-zangar", {}).get("requiredRole")
            if role not in ("consumer", "business", "pro") and not (role == "control" and CONTROL_DEV_SMS and env == "dev"):
                errors.append(f"{cid}: native phone sign-in (zangar.native.otp) is not allowed for role {role} (control only in the dev exception)")
            if role != "consumer" and c["attributes"].get("zangar.required.role") != role:
                errors.append(f"{cid}: native phone sign-in needs the role gate attribute zangar.required.role={role}")
    if CONTROL_DEV_SMS and env != "dev":
        errors.append("controlDevSmsException (control sign-in by SMS) is allowed only in the dev environment (ADR-007 amendment)")
    if realm.get("registrationAllowed"):
        errors.append("self-registration must stay disabled")
    if realm.get("revokeRefreshToken") is not True or realm.get("refreshTokenMaxReuse") != 0:
        errors.append("refresh token rotation with max reuse 0 is mandatory")
    if realm["realm"] == "master":
        errors.append("ZANGAR users must never live in master")
    if env == "prod" and realm["sslRequired"] != "all":
        errors.append("prod requires sslRequired=all")
    if errors:
        raise SystemExit("policy validation failed:\n  " + "\n  ".join(errors))


def metrics_client_errors(c):
    """The token Prometheus gets may read metrics and do nothing else."""
    errors = []
    if (c.get("publicClient") or not c.get("serviceAccountsEnabled") or c.get("standardFlowEnabled")
            or c.get("directAccessGrantsEnabled") or c.get("implicitFlowEnabled") or c.get("redirectUris")):
        errors.append(f"{METRICS_CLIENT}: must be confidential, service-account-only, without redirect URIs")
    if c.get("fullScopeAllowed") or c["x-zangar"]["scopeRoles"] != ["metrics-reader"]:
        errors.append(f"{METRICS_CLIENT}: its token carries exactly the role metrics-reader")
    if c.get("attributes", {}).get(PLATFORM_ROLES) != "metrics-reader":
        errors.append(f"{METRICS_CLIENT}: its service account holds exactly metrics-reader")
    if set(c.get("defaultClientScopes") or []) != {"basic", "zangar-roles"} or c.get("optionalClientScopes"):
        errors.append(f"{METRICS_CLIENT}: default scopes must be exactly basic+zangar-roles, no optional scopes")
    audiences = [m.get("config", {}).get("included.custom.audience") for m in c.get("protocolMappers", [])]
    if audiences != [METRICS_CLIENT]:
        errors.append(f"{METRICS_CLIENT}: the only mapper adds the audience {METRICS_CLIENT}, never an API audience")
    if c.get("attributes", {}).get("access.token.lifespan") != "300":
        errors.append(f"{METRICS_CLIENT}: access tokens live 5 minutes")
    if GRANTABLE in c.get("attributes", {}) or "zangar.service-account.realm-roles" in c.get("attributes", {}):
        errors.append(f"{METRICS_CLIENT}: no administration rights")
    return errors


def domain_client_errors(cid, c):
    """The token a domain backend gets is accepted by platform-core and by nothing else."""
    errors = []
    if (c.get("publicClient") or not c.get("serviceAccountsEnabled") or c.get("standardFlowEnabled")
            or c.get("directAccessGrantsEnabled") or c.get("implicitFlowEnabled") or c.get("redirectUris")):
        errors.append(f"{cid}: must be confidential, service-account-only, without redirect URIs")
    if c.get("fullScopeAllowed") or c["x-zangar"]["scopeRoles"]:
        errors.append(f"{cid}: its token carries no roles")
    if c.get("defaultClientScopes") != ["basic"] or c.get("optionalClientScopes"):
        errors.append(f"{cid}: the only scope is basic")
    # The whole mapper: another mapper type or one more config key could put an API audience or a role into the token.
    mappers = [(m.get("protocolMapper"), m.get("config")) for m in c.get("protocolMappers", [])]
    wanted = {"included.custom.audience": SERVICE_AUDIENCE, "access.token.claim": "true", "id.token.claim": "false"}
    if mappers != [("oidc-audience-mapper", wanted)]:
        errors.append(f"{cid}: the only mapper adds the audience {SERVICE_AUDIENCE}, never an API audience")
    if c.get("attributes", {}).get("access.token.lifespan") != "300":
        errors.append(f"{cid}: access tokens live 5 minutes")
    if {GRANTABLE, PLATFORM_ROLES, "zangar.service-account.realm-roles"} & set(c.get("attributes", {})):
        errors.append(f"{cid}: no roles for its service account")
    return errors


def role_granter_errors(cid, c, realm):
    errors = []
    if (c.get("publicClient") or not c.get("serviceAccountsEnabled") or c.get("standardFlowEnabled")
            or c.get("directAccessGrantsEnabled") or c.get("implicitFlowEnabled") or c.get("redirectUris")):
        errors.append(f"{cid}: must be confidential, service-account-only, without redirect URIs")
    if c.get("fullScopeAllowed") or c["x-zangar"]["scopeRoles"]:
        errors.append(f"{cid}: its token carries no roles (fullScopeAllowed false, no scope roles)")
    if set(c.get("defaultClientScopes") or []) != {"basic", "kc-admin-api"} or c.get("optionalClientScopes"):
        errors.append(f"{cid}: default scopes must be exactly basic+kc-admin-api, no optional scopes")
    if "zangar.service-account.realm-roles" in c.get("attributes", {}):
        errors.append(f"{cid}: must not hold realm-management roles")
    if c.get("attributes", {}).get(GRANTABLE) != ",".join(ROLE_GRANTERS[cid]):
        errors.append(f"{cid}: may assign exactly {list(ROLE_GRANTERS[cid])}")
    if realm.get("adminPermissionsEnabled") is not True:
        errors.append(f"{cid}: needs adminPermissionsEnabled=true on the realm")
    return errors


class Admin:
    def __init__(self, base, dry):
        self.base, self.dry, self.actions, self._tok = base.rstrip("/"), dry, [], None

    def token(self):
        if self._tok:
            return self._tok
        if os.environ.get("KC_ADMIN_CLIENT_ID"):
            form = {"grant_type": "client_credentials", "client_id": os.environ["KC_ADMIN_CLIENT_ID"],
                    "client_secret": os.environ["KC_ADMIN_CLIENT_SECRET"]}
        else:
            form = {"grant_type": "password", "client_id": "admin-cli",
                    "username": os.environ["KC_ADMIN_USER"], "password": os.environ["KC_ADMIN_PASSWORD"]}
        s, b = self._raw("POST", f"{self.base}/realms/master/protocol/openid-connect/token", form, form=True, auth=False)
        if s != 200 and form.get("password", "") != form.get("password", "").strip():
            # a bootstrap secret stored with a trailing newline may or may not have been trimmed by Keycloak: try the trimmed form once
            s, b = self._raw("POST", f"{self.base}/realms/master/protocol/openid-connect/token", {**form, "password": form["password"].strip()}, form=True, auth=False)
        if s != 200:
            raise SystemExit(f"admin authentication failed (HTTP {s})")
        self._tok = json.loads(b)["access_token"]
        return self._tok

    def _raw(self, method, url, data=None, form=False, auth=True, retry=True):
        headers = {}
        body = None
        if data is not None:
            body = urllib.parse.urlencode(data).encode() if form else json.dumps(data).encode()
            headers["Content-Type"] = "application/x-www-form-urlencoded" if form else "application/json"
        if auth:
            headers["Authorization"] = "Bearer " + self.token()
        if os.environ.get("KC_EDGE_SECRET"):   # deployed Keycloak answers 404 on the admin plane without this header (F5 guard)
            headers["X-Zangar-Edge-Secret"] = os.environ["KC_EDGE_SECRET"]
        req = urllib.request.Request(url, data=body, headers=headers, method=method)
        try:
            with urllib.request.urlopen(req, timeout=120) as r:
                return r.status, r.read().decode()
        except urllib.error.HTTPError as e:
            if e.code == 401 and auth and retry:
                # master-realm admin tokens live 60 s; a slow (free-tier, 0.1 CPU) server makes a long apply outlive the token
                self._tok = None
                return self._raw(method, url, data, form, auth, retry=False)
            return e.code, e.read().decode()

    def get(self, path, ok404=False):
        s, b = self._raw("GET", self.base + path)
        if s == 404 and ok404:
            return None
        if s != 200:
            raise SystemExit(f"GET {path} -> {s}")
        return json.loads(b) if b else None

    def write(self, method, path, data, what):
        """Record the action; perform it unless this is a dry run."""
        self.actions.append(what)
        print(("WOULD " if self.dry else "") + what, flush=True)
        if self.dry:
            return None
        s, b = self._raw(method, self.base + path, data)
        if s not in (200, 201, 204, 409 if method == "POST" and "role-mappings" in path else -1):
            raise SystemExit(f"{method} {path} -> {s} {b[:300]}")
        return s


def norm(v):
    if isinstance(v, bool):
        return str(v).lower()
    if v is None:
        return ""
    return str(v) if isinstance(v, (int, float)) else v


def differs(want, have):
    """True if `have` does not contain everything in `want` (subset comparison, lists as sets, scalars as strings)."""
    if isinstance(want, dict):
        return not isinstance(have, dict) or any(differs(v, have.get(k)) for k, v in want.items())
    if isinstance(want, list):
        if not isinstance(have, list):
            # Keycloak returns null for an empty redirectUris (service clients): an empty want matches missing.
            return bool(want)
        if want and isinstance(want[0], dict):
            return len(want) != len(have) or any(differs(w, h) for w, h in zip(want, have))
        return sorted(map(str, want)) != sorted(map(str, have))
    return norm(want) != norm(have)


def reconcile_realm(a, realm, destructive):
    name = realm["realm"]
    current = a.get(f"/admin/realms/{name}", ok404=True)
    if current is None:
        a.write("POST", "/admin/realms", {"realm": name, "enabled": True}, f"create realm {name}")
        current = {} if a.dry else a.get(f"/admin/realms/{name}")
    settings = {k: v for k, v in realm.items() if k not in SECTIONS}
    if differs(settings, current):
        merged = copy.deepcopy(current)
        for k, v in settings.items():
            merged[k] = {**merged.get(k, {}), **v} if isinstance(v, dict) else v
        a.write("PUT", f"/admin/realms/{name}", merged, f"update realm settings {name}")
    R = f"/admin/realms/{name}"
    # roles
    have_roles = {r["name"]: r for r in (a.get(f"{R}/roles") if current else [])}
    for role in realm["roles"]:
        if role["name"] not in have_roles:
            a.write("POST", f"{R}/roles", role, f"create realm role {role['name']}")
        elif differs({"description": role.get("description")}, have_roles[role["name"]]):
            a.write("PUT", f"{R}/roles-by-id/{have_roles[role['name']]['id']}", {**have_roles[role["name"]], **role}, f"update realm role {role['name']}")
    # default role composites (every user is a consumer)
    if current:
        dr = a.get(f"{R}/roles/default-roles-{name}", ok404=True)
        if dr is not None:
            comp = {c["name"] for c in a.get(f"{R}/roles-by-id/{dr['id']}/composites")}
            for want in realm["defaultRoleComposites"]:
                if want not in comp:
                    role = a.get(f"{R}/roles/{want}")
                    a.write("POST", f"{R}/roles-by-id/{dr['id']}/composites", [role], f"add {want} to default roles")
    # client scopes
    have_scopes = {s["name"]: s for s in (a.get(f"{R}/client-scopes") if current else [])}
    for sc in realm["clientScopes"]:
        scope = have_scopes.get(sc["name"])
        base = {k: v for k, v in sc.items() if k != "protocolMappers"}
        if scope is None:
            a.write("POST", f"{R}/client-scopes", sc, f"create client scope {sc['name']}")
            continue
        if differs(base, scope):
            a.write("PUT", f"{R}/client-scopes/{scope['id']}", {**scope, **base}, f"update client scope {sc['name']}")
        reconcile_mappers(a, f"{R}/client-scopes/{scope['id']}", sc["protocolMappers"], scope.get("protocolMappers", []), sc["name"], destructive)
    # user profile
    if current:
        have = a.get(f"{R}/users/profile")
        want = realm["userProfile"]
        if differs(want["attributes"], have["attributes"]):
            a.write("PUT", f"{R}/users/profile", {**have, "attributes": want["attributes"], "unmanagedAttributePolicy": want["unmanagedAttributePolicy"]}, "update user profile")
        elif have.get("unmanagedAttributePolicy") != want["unmanagedAttributePolicy"]:
            a.write("PUT", f"{R}/users/profile", {**have, "unmanagedAttributePolicy": want["unmanagedAttributePolicy"]}, "update user profile policy")


def reconcile_mappers(a, owner_path, want, have, label, destructive):
    by = {m["name"]: m for m in have}
    for m in want:
        h = by.get(m["name"])
        if h is None:
            a.write("POST", f"{owner_path}/protocol-mappers/models", m, f"create mapper {label}/{m['name']}")
        elif differs({"protocolMapper": m["protocolMapper"], "config": m["config"]}, h):
            a.write("PUT", f"{owner_path}/protocol-mappers/models/{h['id']}", {**h, **m}, f"update mapper {label}/{m['name']}")
    extras = set(by) - {m["name"] for m in want}
    for ex in sorted(extras):
        if destructive:
            a.write("DELETE", f"{owner_path}/protocol-mappers/models/{by[ex]['id']}", None, f"delete undeclared mapper {label}/{ex}")
        else:
            a.actions.append(f"DRIFT undeclared mapper {label}/{ex}")
            print(f"DRIFT undeclared mapper {label}/{ex} (kept; use --allow-destructive to remove)")


def reconcile_builtin_clients(a, realm_name, builtin, have_all):
    """Keycloak ships clients such as admin-cli with Direct Access Grants ON: a password-only token path that bypasses PKCE,
    the per-client role gate and any OTP/MFA policy of the browser flows. They are locked down declaratively."""
    for cid, want in builtin.items():
        have = have_all.get(cid)
        if have is not None and differs(want, have):
            a.write("PUT", f"/admin/realms/{realm_name}/clients/{have['id']}", {**have, **want}, f"lock down built-in client {cid}")


def reconcile_clients(a, realm_name, clients, destructive, builtin=None):
    R = f"/admin/realms/{realm_name}"
    exists = a.get(R, ok404=True) is not None
    have_all = {c["clientId"]: c for c in a.get(f"{R}/clients?max=500")} if exists else {}
    reconcile_builtin_clients(a, realm_name, builtin or {}, have_all)
    scopes = {s["name"]: s["id"] for s in a.get(f"{R}/client-scopes")} if exists else {}
    flow_ids = {f["alias"]: f["id"] for f in a.get(f"{R}/authentication/flows")} if exists else {}
    for c in clients:
        spec = {k: v for k, v in c.items() if k not in ("protocolMappers", "defaultClientScopes", "optionalClientScopes", "x-zangar")}
        fs = flow_spec(c)
        if fs and not a.dry or (fs and fs[0] in flow_ids):
            spec["authenticationFlowBindingOverrides"] = {"browser": flow_ids[fs[0]]}
        have = have_all.get(c["clientId"])
        fresh = have is None  # scopes Keycloak attaches at creation are a baseline, not operator choices: prune them
        if have is None:
            a.write("POST", f"{R}/clients", spec, f"create client {c['clientId']}")
            if a.dry:
                continue
            have = a.get(f"{R}/clients?clientId={c['clientId']}")[0]
        elif differs(spec, have):
            a.write("PUT", f"{R}/clients/{have['id']}", {**have, **spec, "attributes": {**have.get("attributes", {}), **spec["attributes"]}}, f"update client {c['clientId']}")
        cid = have["id"]
        for kind, names in (("default", c["defaultClientScopes"]), ("optional", c["optionalClientScopes"])):
            cur = {s["name"] for s in a.get(f"{R}/clients/{cid}/{kind}-client-scopes")}
            other = "optional" if kind == "default" else "default"
            other_cur = {s["name"] for s in a.get(f"{R}/clients/{cid}/{other}-client-scopes")}
            for n in names:
                if n not in cur:
                    if n in other_cur:  # moving between default/optional is an explicit change
                        a.write("DELETE", f"{R}/clients/{cid}/{other}-client-scopes/{scopes[n]}", None, f"unassign {n} from {other} scopes of {c['clientId']}")
                    a.write("PUT", f"{R}/clients/{cid}/{kind}-client-scopes/{scopes[n]}", None, f"assign {kind} scope {n} to {c['clientId']}")
            for n in sorted(cur - set(names)):
                if destructive or fresh:
                    a.write("DELETE", f"{R}/clients/{cid}/{kind}-client-scopes/{scopes[n]}", None, f"remove undeclared {kind} scope {n} from {c['clientId']}")
                else:
                    a.actions.append(f"DRIFT undeclared {kind} scope {n} on {c['clientId']}")
                    print(f"DRIFT undeclared {kind} scope {n} on {c['clientId']}")
        # fullScopeAllowed=false: only the listed realm roles may appear in this client's tokens (least privilege per app)
        have_roles = {r["name"] for r in a.get(f"{R}/clients/{cid}/scope-mappings/realm")}
        missing = [n for n in c["x-zangar"]["scopeRoles"] if n not in have_roles]
        if missing:
            reps = [a.get(f"{R}/roles/{n}") for n in missing]
            a.write("POST", f"{R}/clients/{cid}/scope-mappings/realm", reps, f"allow roles {missing} in tokens of {c['clientId']}")
        for n in sorted(have_roles - set(c["x-zangar"]["scopeRoles"])):
            if destructive:
                a.write("DELETE", f"{R}/clients/{cid}/scope-mappings/realm", [a.get(f"{R}/roles/{n}")], f"remove undeclared scope role {n} from {c['clientId']}")
            else:
                a.actions.append(f"DRIFT undeclared scope role {n} on {c['clientId']}")
                print(f"DRIFT undeclared scope role {n} on {c['clientId']}")
        reconcile_mappers(a, f"{R}/clients/{cid}", c["protocolMappers"], have.get("protocolMappers", []), c["clientId"], destructive)
        if c.get("attributes", {}).get(GRANTABLE):
            reconcile_role_grants(a, R, c, cid, destructive)
        # Service-account roles (only zangar-api-admin declares them in its attribute): view-users/manage-users are
        # roles of Keycloak's built-in realm-management client, so they are granted as client role mappings.
        platform = [r for r in c.get("attributes", {}).get(PLATFORM_ROLES, "").split(",") if r]
        if platform:
            sa_user = a.get(f"{R}/clients/{cid}/service-account-user")
            held = {r["name"] for r in a.get(f"{R}/users/{sa_user['id']}/role-mappings/realm")}
            wanted = [n for n in platform if n not in held]
            if wanted:
                reps = [a.get(f"{R}/roles/{n}") for n in wanted]
                a.write("POST", f"{R}/users/{sa_user['id']}/role-mappings/realm", reps, f"grant service-account roles {wanted} to {c['clientId']}")
        sa_roles = [r.strip() for r in c.get("attributes", {}).get("zangar.service-account.realm-roles", "").split(",") if r.strip()]
        if sa_roles:
            # Read-only GETs are safe in dry/check mode too: only a real gap counts as drift (CI runs check after apply).
            rm = next(x for x in a.get(f"{R}/clients?clientId=realm-management") if x["clientId"] == "realm-management")
            sa_user = a.get(f"{R}/clients/{cid}/service-account-user")
            have_sa = {r["name"] for r in a.get(f"{R}/users/{sa_user['id']}/role-mappings/clients/{rm['id']}")}
            missing_sa = [n for n in sa_roles if n not in have_sa]
            if missing_sa:
                reps = [a.get(f"{R}/clients/{rm['id']}/roles/{n}") for n in missing_sa]
                a.write("POST", f"{R}/users/{sa_user['id']}/role-mappings/clients/{rm['id']}", reps, f"grant service-account roles {missing_sa} to {c['clientId']}")
            # fullScopeAllowed=false (least privilege): the same roles must ALSO be mapped ON the client, or
            # they never enter its client-credentials token and Admin REST rejects the call (401, deploy run
            # 49119060531 self-check: token OK, GET users -> 401).
            have_cm = {r["name"] for r in a.get(f"{R}/clients/{cid}/scope-mappings/clients/{rm['id']}")}
            missing_cm = [n for n in sa_roles if n not in have_cm]
            if missing_cm:
                reps = [a.get(f"{R}/clients/{rm['id']}/roles/{n}") for n in missing_cm]
                a.write("POST", f"{R}/clients/{cid}/scope-mappings/clients/{rm['id']}", reps, f"map service-account roles {missing_cm} on {c['clientId']}")


def reconcile_role_grants(a, R, client, cid, destructive):
    """Least privilege for assigning named realm roles: the service account holds no role at all; two fine-grained
    permissions let its client map (and unmap) only those roles on users. Verified on Keycloak 26.8: it cannot read,
    list, edit, create or delete users, map any other role, or reach any other part of the Admin API."""
    name = client["clientId"]
    roles = [r.strip() for r in client["attributes"][GRANTABLE].split(",")]
    found = a.get(f"{R}/clients?clientId=admin-permissions")
    if not found:  # only in a dry run: the realm setting that creates this client has not been applied
        a.write("POST", f"{R}/clients/{cid}/role-grant-permissions", None, f"create role grant permissions of {name}")
        return
    sa_user = a.get(f"{R}/clients/{cid}/service-account-user")
    held = a.get(f"{R}/users/{sa_user['id']}/role-mappings").get("clientMappings", {})
    if held:
        raise SystemExit(f"{name}: its service account holds client roles of {sorted(held)}; remove them by hand")
    Z = f"{R}/clients/{found[0]['id']}/authz/resource-server"

    def named(kind, wanted):
        return next((p for p in a.get(f"{Z}/{kind}?name={wanted}&max=50") if p["name"] == wanted), None)

    policy_name = f"{name}-client"
    want_policy = {"name": policy_name, "type": "client", "logic": "POSITIVE", "decisionStrategy": "UNANIMOUS", "clients": [cid]}
    policy = named("policy", policy_name)
    if policy is None:
        a.write("POST", f"{Z}/policy/client", want_policy, f"create admin policy {policy_name}")
        policy = named("policy", policy_name)
    elif a.get(f"{Z}/policy/client/{policy['id']}").get("clients") != [cid]:
        a.write("PUT", f"{Z}/policy/client/{policy['id']}", {**want_policy, "id": policy["id"]}, f"update admin policy {policy_name}")
    if policy is None:  # dry run
        a.write("POST", f"{Z}/permission/scope", None, f"create role grant permissions of {name}")
        return
    role_ids = sorted(a.get(f"{R}/roles/{n}")["id"] for n in roles)
    wanted = {f"{name}-map-roles": ("Users", [], ["map-roles"]), f"{name}-map-{'-'.join(roles)}": ("Roles", role_ids, ["map-role"])}
    for perm_name, (resource_type, resources, scopes) in wanted.items():
        body = {"name": perm_name, "resourceType": resource_type, "resources": resources, "scopes": scopes,
                "policies": [policy["id"]], "decisionStrategy": "UNANIMOUS"}
        have = named("permission", perm_name)
        if have is None:
            a.write("POST", f"{Z}/permission/scope", body, f"create admin permission {perm_name}")
            continue
        part = lambda what: a.get(f"{Z}/policy/{have['id']}/{what}")
        # "All users" is represented by the resource type itself.
        have_resources = sorted(r["name"] for r in part("resources") if r["name"] != resource_type)
        if (have_resources != resources or sorted(s["name"] for s in part("scopes")) != scopes
                or [p["id"] for p in part("associatedPolicies")] != [policy["id"]]):
            a.write("PUT", f"{Z}/permission/scope/{have['id']}", {**body, "id": have["id"]}, f"update admin permission {perm_name}")
    for extra in a.get(f"{Z}/policy/{policy['id']}/dependentPolicies"):
        if extra["name"] in wanted:
            continue
        if destructive:
            a.write("DELETE", f"{Z}/permission/scope/{extra['id']}", None, f"delete undeclared admin permission {extra['name']}")
        else:
            a.actions.append(f"DRIFT undeclared admin permission {extra['name']} of {name}")
            print(f"DRIFT undeclared admin permission {extra['name']} of {name}")


def flow_spec(client):
    """Per-client browser flow. Top level contains only REQUIRED/CONDITIONAL steps, so SSO (Cookie) can never skip the gate.
    consumer: phone OTP, self-registration allowed, no gate (every user is a consumer).
    business/pro: SSO + phone OTP WITHOUT self-registration (accounts must exist and hold the role) + role gate.
    control: NO SSO, password + TOTP (MFA) every time, role gate; accounts are provisioned by an identity admin."""
    role = client.get("x-zangar", {}).get("requiredRole")
    if not role:
        return None  # service-account client: no browser flow exists to bind
    enrollment = role == "business" and client.get("attributes", {}).get("zangar.business.enrollment") == "true"
    # A bound flow is never rebuilt in place (see reconcile_flows), so a changed declaration gets a new alias: "-v2" added the
    # passkey entry step. Control's flows are unchanged and keep their names.
    alias = "zangar-browser-business-enrollment-v2" if enrollment else f"zangar-browser-{role}" + ("" if role == "control" else "-v2")

    def phone(register):
        cfg = {"otp.allow.registration": "true" if register else "false", **OTP_CONFIG}
        return ("ex", "zangar-phone-otp", "REQUIRED", {"alias": f"{alias}-phone", "config": cfg})

    if role == "control" and CONTROL_DEV_SMS:
        # DEV-ONLY, owner-approved exception (ADR-007 amendment 2026-12-06): phone OTP for an EXISTING operator account, no self-registration,
        # no SSO cookie, no passkey, role gate kept. Different alias, so the password + TOTP flow is never rebuilt or altered.
        alias = "zangar-browser-control-dev-sms"
        login = [("sub", f"{alias} login", "REQUIRED", [phone(register=False)])]
    elif role == "control":
        # Second factor = authenticator-app OTP OR a single-use recovery authentication code (native Keycloak feature, supported since 26.3).
        # Both are SECOND factors after the password: a recovery code never replaces the password and never is an SMS-only path.
        login = [("sub", f"{alias} login", "REQUIRED", [("ex", "auth-username-password-form", "REQUIRED", None),
                 ("sub", f"{alias} second factor", "REQUIRED", [
                     ("ex", "auth-otp-form", "ALTERNATIVE", None),
                     ("ex", "auth-recovery-authn-code-form", "ALTERNATIVE", None)])])]
    else:
        login = [("sub", f"{alias} login", "REQUIRED", [
            # First, so an app that asked for its passkey (or carries its own fresh sign-in) is served before any SSO cookie;
            # without those request parameters it steps aside.
            ("ex", "zangar-passkey-entry", "ALTERNATIVE", None),
            ("ex", "auth-cookie", "ALTERNATIVE", None),
            ("sub", f"{alias} credentials", "ALTERNATIVE", [phone(register=(role == "consumer" or enrollment))]),
            # Passkey (usernameless WebAuthn, user verification required): signs in an EXISTING account only, never creates one.
            # The role gate below still applies to it. Operators (control) keep password + TOTP only.
            ("sub", f"{alias} passkey", "ALTERNATIVE", [("ex", "webauthn-authenticator-passwordless", "REQUIRED", None)])])]
    if role == "consumer" or enrollment:
        return alias, login
    gate = ("sub", f"{alias} gate", "CONDITIONAL", [
        ("ex", "conditional-user-role", "REQUIRED", {"alias": f"{alias}-needs-{role}", "config": {"condUserRole": role, "negate": "true"}}),
        ("ex", "deny-access-authenticator", "REQUIRED", {"alias": f"{alias}-deny", "config": {"denyErrorMessage": "noAppAccess"}})])
    return alias, login + [gate]


def signature(items, level=0):
    out = []
    for kind, name, req, rest in items:
        cfg = tuple(sorted(rest["config"].items())) if kind == "ex" and rest else ()
        out.append((level, name, req, cfg))
        if kind == "sub":
            out += signature(rest, level + 1)
    return out


def without_elevation(config, alias):
    """In dev/local drop a well-formed, bounded elevation before comparing; anything else stays and shows up as drift."""
    until = str(config.get("otp.elevated.until", ""))
    if not ELEVATION_TOLERATED or not until.isdigit():
        return config
    left = int(until) - int(time.time())
    if left > MAX_ELEVATION_SECONDS:
        return config
    if left > 0:
        print(f"NOTE temporary OTP limit elevation on {alias}: {config.get('otp.elevated.phone.hour')}/h for synthetic numbers, "
              f"{left // 60 + 1} min left")
    return {k: v for k, v in config.items() if k not in ELEVATION_KEYS}


def live_signature(a, R, alias):
    """Same shape as signature(), read from Keycloak, including each step's configuration (condUserRole, negate, ...)."""
    out = []
    for e in a.get(f"{R}/authentication/flows/{urllib.parse.quote(alias)}/executions"):
        cfg = ()
        if e.get("authenticationConfig"):
            config = a.get(f"{R}/authentication/config/{e['authenticationConfig']}")["config"]
            cfg = tuple(sorted(without_elevation(config, alias).items()))
        out.append((e["level"], e.get("providerId") if not e.get("authenticationFlow") else e["displayName"], e["requirement"], cfg))
    return out


def reconcile_flows(a, realm_name, clients, destructive):
    """Returns the aliases of flows that exactly match their declaration. A client must never be bound to any other flow:
    a partial or altered flow can lack the role gate (see apply, which refuses to touch clients in that case)."""
    R = f"/admin/realms/{realm_name}"
    exists = a.get(R, ok404=True) is not None
    have_flows = {f["alias"]: f for f in a.get(f"{R}/authentication/flows")} if exists else {}
    trusted = set()
    for c in clients:
        spec = flow_spec(c)
        if spec is None:
            continue
        alias, items = spec
        if alias in have_flows:
            if live_signature(a, R, alias) == signature(items):
                trusted.add(alias)
                continue
            a.actions.append(f"DRIFT authentication flow {alias} differs from declaration")
            print(f"DRIFT authentication flow {alias} differs from declaration")
            if destructive:
                raise SystemExit(f"flow {alias}: rebuilding a bound flow is a manual, reviewed operation (see README runbooks)")
            continue
        a.write("POST", f"{R}/authentication/flows", {"alias": alias, "providerId": "basic-flow", "topLevel": True, "builtIn": False,
                "description": f"ZANGAR per-client browser flow for {c['clientId']}"}, f"create authentication flow {alias}")
        if a.dry:
            continue
        build(a, R, alias, items)
        if live_signature(a, R, alias) != signature(items):
            raise SystemExit(f"flow {alias} was not built as declared; clients are left untouched")
        trusted.add(alias)
    return trusted


# Native passkey self-service: register (kc_action=webauthn-register-passwordless) and remove (kc_action=delete_credential:<id>).
REQUIRED_ACTIONS = {"ZANGAR_CHANGE_PHONE": "ZANGAR: change phone number", "CONFIGURE_RECOVERY_AUTHN_CODES": None,
                    "webauthn-register-passwordless": None, "delete_credential": None}


def reconcile_required_actions(a, realm_name):
    """Required-action providers added after a realm was created are not registered in it: register and enable the ones we rely on."""
    R = f"/admin/realms/{realm_name}"
    if a.get(R, ok404=True) is None:
        return
    have = {r["alias"]: r for r in a.get(f"{R}/authentication/required-actions")}
    for alias, name in REQUIRED_ACTIONS.items():
        if alias not in have:
            if name is None:
                continue   # a native provider that this server does not offer: nothing to register
            a.write("POST", f"{R}/authentication/register-required-action", {"providerId": alias, "name": name}, f"register required action {alias}")
        elif not have[alias].get("enabled"):
            a.write("PUT", f"{R}/authentication/required-actions/{alias}", {**have[alias], "enabled": True}, f"enable required action {alias}")


def build(a, R, parent, items):
    for kind, name, req, rest in items:
        q = urllib.parse.quote(parent)
        before = {e["id"] for e in a.get(f"{R}/authentication/flows/{q}/executions")}
        if kind == "ex":
            a.write("POST", f"{R}/authentication/flows/{q}/executions/execution", {"provider": name}, f"add step {name} to {parent}")
        else:
            a.write("POST", f"{R}/authentication/flows/{q}/executions/flow", {"alias": name, "type": "basic-flow", "provider": "registration-page-form", "description": name}, f"add sub-flow {name} to {parent}")
        new = [e for e in a.get(f"{R}/authentication/flows/{q}/executions") if e["id"] not in before][0]
        a.write("PUT", f"{R}/authentication/flows/{q}/executions", {**new, "requirement": req}, f"set {name} {req}")
        if kind == "ex" and rest:
            a.write("POST", f"{R}/authentication/executions/{new['id']}/config", rest, f"configure {name}")
        if kind == "sub":
            build(a, R, name, rest)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("command", choices=["apply", "check", "export", "validate", "reset"])
    ap.add_argument("--env", required=True, choices=["local", "dev", "test", "prod"])
    ap.add_argument("--url", default=os.environ.get("KC_URL", "http://localhost:8180"))
    ap.add_argument("--allow-destructive", action="store_true")
    ap.add_argument("-o", "--output")
    args = ap.parse_args()
    realm, clients = desired_state(args.env)
    if args.command == "validate":
        print(f"policy validation passed for {args.env} ({realm['realm']}, {len(clients)} clients)")
        return 0
    if args.command == "reset":
        # Recreate a throw-away realm after a half-applied run. Never for prod; the realm must hold no users but the ones tests create.
        if args.env not in ("dev", "local", "test"):
            raise SystemExit("reset is refused outside dev/local/test")
        a = Admin(args.url, dry=False)
        users = a.get(f"/admin/realms/{realm['realm']}/users/count", ok404=True)
        if users not in (None, 0) and os.environ.get("KC_RESET_CONFIRM") != "delete-realm-" + realm["realm"]:
            raise SystemExit(f"realm {realm['realm']} has {users} user(s): set KC_RESET_CONFIRM=delete-realm-{realm['realm']} to delete it anyway")
        s_, _b = a._raw("DELETE", f"{a.base}/admin/realms/{realm['realm']}")
        print(f"reset: DELETE realm {realm['realm']} -> HTTP {s_} ({users if users is not None else 'absent'} users before)")
        return 0 if s_ in (204, 404) else 1
    a = Admin(args.url, dry=args.command in ("check",))
    if args.command == "export":
        data = a._raw("POST", f"{a.base}/admin/realms/{realm['realm']}/partial-export?exportClients=true&exportGroupsAndRoles=true")
        if data[0] != 200:
            raise SystemExit(f"export failed {data[0]}")
        Path(args.output).write_text(data[1])
        os.chmod(args.output, 0o600)
        print(f"exported {realm['realm']} to {args.output} (no users, no credentials; secrets are masked by Keycloak)")
        return 0
    reconcile_realm(a, realm, args.allow_destructive)
    reconcile_required_actions(a, realm["realm"])
    trusted = reconcile_flows(a, realm["realm"], clients, args.allow_destructive)
    untrusted = [f[0] for f in map(flow_spec, clients) if f and f[0] not in trusted and not a.dry]
    if untrusted:
        raise SystemExit(f"refusing to create/bind clients while flows {untrusted} differ from their declaration (role gate/MFA could be missing)")
    reconcile_clients(a, realm["realm"], clients, args.allow_destructive, realm.get("builtinClients"))
    writes = [x for x in a.actions]
    if args.command == "check":
        print("IN SYNC" if not writes else f"DRIFT: {len(writes)} difference(s)")
        return 0 if not writes else 2
    print(f"applied {len([x for x in writes if not x.startswith('DRIFT')])} change(s)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
