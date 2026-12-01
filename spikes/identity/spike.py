"""Keycloak OIDC spike against a running instance. Prints PASS/FAIL per check; exits non-zero on any FAIL.
Credentials arrive via environment (never printed). Users are created through the admin API at runtime."""
import base64, hashlib, html, json, os, re, secrets, sys, urllib.error, urllib.parse, urllib.request
import http.cookiejar as cookiejar
import jwt  # PyJWT[crypto]

KC = os.environ.get("KC_URL", "http://localhost:8180")
REALM = "zangar-dev"
BASE = f"{KC}/realms/{REALM}"
ADMIN = f"{KC}/admin/realms/{REALM}"
API = os.environ.get("API_URL")  # optional: Spring template under test
results = []


class AllowSecureOverHttp(cookiejar.DefaultCookiePolicy):
    """Local spike runs over plain http; Keycloak marks session cookies Secure, so allow them here only."""
    def return_ok_secure(self, cookie, request):
        return True


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *a, **k):
        return None


def check(name, ok, detail=""):
    results.append(ok)
    print(f"{'PASS' if ok else 'FAIL'}  {name}" + (f"  [{detail}]" if detail and not ok else ""), flush=True)


def http(method, url, data=None, headers=None, opener=None, form=False):
    body = None
    headers = dict(headers or {})
    if data is not None:
        if form:
            body = urllib.parse.urlencode(data).encode()
            headers["Content-Type"] = "application/x-www-form-urlencoded"
        else:
            body = json.dumps(data).encode()
            headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=body, headers=headers, method=method)
    op = opener or urllib.request.build_opener(NoRedirect)
    try:
        with op.open(req, timeout=20) as r:
            return r.status, r.read().decode(), dict(r.headers)
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode(), dict(e.headers)


def admin_token():
    s, b, _ = http("POST", f"{KC}/realms/master/protocol/openid-connect/token",
                   {"grant_type": "password", "client_id": "admin-cli",
                    "username": os.environ["KC_ADMIN"], "password": os.environ["KC_ADMIN_PASSWORD"]}, form=True)
    assert s == 200, f"admin login failed {s}"
    return json.loads(b)["access_token"]


def declare_org_attribute(tok):
    """org_id is a tenant attribute: only admins may edit it; users must never self-assign a tenant."""
    h = {"Authorization": f"Bearer {tok}"}
    s, b, _ = http("GET", f"{ADMIN}/users/profile", headers=h)
    prof = json.loads(b)
    if not any(a["name"] == "org_id" for a in prof["attributes"]):
        prof["attributes"].append({"name": "org_id", "displayName": "org_id",
                                   "permissions": {"view": ["admin"], "edit": ["admin"]}, "multivalued": False})
    s, b, _ = http("PUT", f"{ADMIN}/users/profile", prof, h)
    assert s == 200, f"user profile update {s} {b[:200]}"


def create_user(tok, username, password, roles, org):
    h = {"Authorization": f"Bearer {tok}"}
    s, b, _ = http("POST", f"{ADMIN}/users", {"username": username, "enabled": True, "email": f"{username}@example.test",
                   "emailVerified": True, "firstName": username, "lastName": "Test",
                   "attributes": {"org_id": [org]}, "credentials": [{"type": "password", "value": password, "temporary": False}]}, h)
    assert s == 201, f"create user {s} {b}"
    uid = http("GET", f"{ADMIN}/users?username={username}&exact=true", headers=h)[1]
    uid = json.loads(uid)[0]["id"]
    reps = [json.loads(http("GET", f"{ADMIN}/roles/{r}", headers=h)[1]) for r in roles]
    s, _, _ = http("POST", f"{ADMIN}/users/{uid}/role-mappings/realm", reps, h)
    assert s == 204, f"role map {s}"
    return uid


def login(username, password, scope="openid"):
    """Authorization code + PKCE (S256) flow driven without a browser."""
    verifier = secrets.token_urlsafe(48)
    challenge = base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest()).rstrip(b"=").decode()
    jar = cookiejar.CookieJar(policy=AllowSecureOverHttp())
    op = urllib.request.build_opener(NoRedirect, urllib.request.HTTPCookieProcessor(jar))
    q = {"client_id": "zangar-mobile", "response_type": "code", "scope": scope, "redirect_uri": "zangar://callback",
         "code_challenge": challenge, "code_challenge_method": "S256", "state": "st"}
    s, page, _ = http("GET", f"{BASE}/protocol/openid-connect/auth?" + urllib.parse.urlencode(q), opener=op)
    m = re.search(r'action="([^"]+)"', page)
    assert s == 200 and m, f"no login form ({s})"
    s, body, h = http("POST", html.unescape(m.group(1)), {"username": username, "password": password}, opener=op, form=True)
    loc = h.get("Location", "")
    if not (s == 302 and loc.startswith("zangar://callback")):
        txt = re.sub(r"\s+", " ", re.sub(r"<(script|style)[^>]*>.*?</\1>", " ", body, flags=re.S))
        txt = re.sub(r"<[^>]+>", " ", txt)
        print("DEBUG login response:", s, "visible text:", re.sub(r"\s+", " ", txt)[:400])
    assert s == 302 and loc.startswith("zangar://callback"), f"login failed {s}"
    code = urllib.parse.parse_qs(urllib.parse.urlparse(loc).query)["code"][0]
    return code, verifier


def exchange(code, verifier):
    return http("POST", f"{BASE}/protocol/openid-connect/token", {
        "grant_type": "authorization_code", "client_id": "zangar-mobile", "code": code,
        "redirect_uri": "zangar://callback", "code_verifier": verifier}, form=True)


def refresh(rt):
    return http("POST", f"{BASE}/protocol/openid-connect/token",
                {"grant_type": "refresh_token", "client_id": "zangar-mobile", "refresh_token": rt}, form=True)


def verify_local(access):
    jwks = jwt.PyJWKClient(f"{BASE}/protocol/openid-connect/certs")
    key = jwks.get_signing_key_from_jwt(access).key
    return jwt.decode(access, key, algorithms=["RS256"], issuer=BASE, audience="zangar-api")


def main():
    pw = secrets.token_urlsafe(18)
    tok = admin_token()
    declare_org_attribute(tok)
    create_user(tok, "alice", pw, ["consumer"], "org-a")
    create_user(tok, "bob", pw, ["consumer"], "org-b")
    create_user(tok, "root", pw, ["control"], "org-ctl")

    s, b, _ = http("GET", f"{BASE}/.well-known/openid-configuration")
    disc = json.loads(b) if s == 200 else {}
    check("discovery document + S256 PKCE advertised", s == 200 and "S256" in disc.get("code_challenge_methods_supported", []))

    code, ver = login("alice", pw)
    s, b, _ = exchange(code, "wrong-" + ver)
    check("wrong PKCE verifier rejected", s == 400, f"status {s}")
    code, ver = login("alice", pw)
    s, b, _ = exchange(code, ver)
    check("authorization code + PKCE exchange", s == 200, f"status {s}")
    tokens = json.loads(b)
    claims = verify_local(tokens["access_token"])
    check("JWT verified locally (RS256 via JWKS, issuer, audience, exp)", True)
    check("roles claim carries RBAC role", claims.get("roles") == ["consumer"] or "consumer" in claims.get("roles", []), str(claims.get("roles")))
    check("tenant (org_id) claim present", claims.get("org_id") == "org-a", str(claims.get("org_id")))
    # refresh token rotation + reuse detection
    rt1 = tokens["refresh_token"]
    s, b, _ = refresh(rt1)
    rt2 = json.loads(b).get("refresh_token") if s == 200 else None
    check("refresh issues a NEW refresh token (rotation)", s == 200 and rt2 and rt2 != rt1, f"status {s}")
    s, _, _ = refresh(rt1)
    check("reuse of rotated refresh token rejected", s == 400, f"status {s}")
    s, _, _ = refresh(rt2)
    print(f"INFO  after reuse of old token, newest refresh token status={s} (400 = family revoked)")

    # authorization code replay must fail (Keycloak also revokes tokens issued from a replayed code)
    code, ver = login("alice", pw)
    first = exchange(code, ver)[0]
    replay = exchange(code, ver)[0]
    check("authorization code is single-use", first == 200 and replay == 400, f"first {first} replay {replay}")

    # logout
    code, ver = login("alice", pw)
    t = json.loads(exchange(code, ver)[1])
    s, _, _ = http("POST", f"{BASE}/protocol/openid-connect/logout",
                   {"client_id": "zangar-mobile", "refresh_token": t["refresh_token"]}, form=True)
    check("logout (RP-initiated, back channel with refresh token)", s in (200, 204), f"status {s}")
    s, _, _ = refresh(t["refresh_token"])
    check("refresh after logout rejected", s == 400, f"status {s}")

    # admin session revoke
    code, ver = login("bob", pw)
    t = json.loads(exchange(code, ver)[1])
    sid = verify_local(t["access_token"])["sid"]
    s, _, _ = http("DELETE", f"{ADMIN}/sessions/{sid}", headers={"Authorization": f"Bearer {admin_token()}"})
    check("admin session revoke", s == 204, f"status {s}")
    s, _, _ = refresh(t["refresh_token"])
    check("refresh after admin session revoke rejected", s == 400, f"status {s}")

    # organizations feature feasibility (report only)
    s, b, _ = http("GET", f"{ADMIN}/organizations", headers={"Authorization": f"Bearer {admin_token()}"})
    print(f"INFO  Keycloak organizations endpoint status={s} (200 = feature available; org_id attribute mapper used for the spike)")

    # resource authorization against the Spring template (when running)
    if API:
        def call(path, access=None):
            h = {"Authorization": f"Bearer {access}"} if access else {}
            return http("GET", API + path, headers=h)
        alice = json.loads(exchange(*login("alice", pw))[1])["access_token"]
        root = json.loads(exchange(*login("root", pw))[1])["access_token"]
        check("template: no token -> 401", call("/api/v1/whoami")[0] == 401)
        r = call("/api/v1/whoami", alice)
        check("template: Keycloak token accepted", r[0] == 200, f"status {r[0]} body {r[1][:200]}")
        check("template: consumer on admin endpoint -> 403", call("/api/v1/admin/ping", alice)[0] == 403)
        r = call("/api/v1/admin/ping", root)
        check("template: control role on admin endpoint -> 200", r[0] == 200, f"status {r[0]} body {r[1][:200]}")
        forged = alice[:-4] + ("AAAA" if not alice.endswith("AAAA") else "BBBB")
        check("template: tampered signature -> 401", call("/api/v1/whoami", forged)[0] == 401)

    failed = results.count(False)
    print(f"\n{len(results) - failed}/{len(results)} checks passed")
    sys.exit(1 if failed else 0)


main()
