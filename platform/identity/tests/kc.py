"""Test helpers: a tiny Keycloak driver (stdlib + PyJWT). Drives the real browser flow without a browser."""
import base64, hashlib, hmac, html, json, os, re, secrets, struct, time, urllib.error, urllib.parse, urllib.request
import http.cookiejar as cj
import jwt

KC = os.environ.get("KC_URL", "http://localhost:8180")
REALM = os.environ.get("KC_REALM", "zangar-local")
BASE = f"{KC}/realms/{REALM}"
ADMIN = f"{KC}/admin/realms/{REALM}"
# Random per run: a test-only OTP secret for users created by the tests (never a real credential).
OTP_SECRET = secrets.token_hex(10)
REDIRECT = {"zangar-client": "zangar://callback", "zangar-business": "zangar-business://callback",
            "zangar-pro": "zangar-pro://callback", "zangar-control": "zangar-control://callback"}


class _AllowSecure(cj.DefaultCookiePolicy):  # local runs over http; Keycloak marks cookies Secure
    def return_ok_secure(self, cookie, request):
        return True


class _NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *a, **k):
        return None


def new_session():
    jar = cj.CookieJar(policy=_AllowSecure())
    return urllib.request.build_opener(_NoRedirect, urllib.request.HTTPCookieProcessor(jar))


def http(method, url, data=None, headers=None, opener=None, form=False):
    body, headers = None, dict(headers or {})
    if data is not None:
        body = urllib.parse.urlencode(data).encode() if form else json.dumps(data).encode()
        headers["Content-Type"] = "application/x-www-form-urlencoded" if form else "application/json"
    req = urllib.request.Request(url, data=body, headers=headers, method=method)
    try:
        with (opener or urllib.request.build_opener(_NoRedirect)).open(req, timeout=int(os.environ.get("KC_HTTP_TIMEOUT", "30"))) as r:
            return r.status, r.read().decode(), {k.title(): v for k, v in r.headers.items()}   # HTTP/2 proxies (Render) lower-case header names
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode(), {k.title(): v for k, v in e.headers.items()}


def admin_token():
    form = {"grant_type": "password", "client_id": "admin-cli",
            "username": os.environ["KC_ADMIN_USER"], "password": os.environ["KC_ADMIN_PASSWORD"]}
    s, b, _ = http("POST", f"{KC}/realms/master/protocol/openid-connect/token", form, form=True)
    assert s == 200, f"admin login failed {s}"
    return json.loads(b)["access_token"]


def adm(method, path, data=None):
    s, b, h = http(method, ADMIN + path, data, {"Authorization": "Bearer " + admin_token()})
    return s, (json.loads(b) if b and b.lstrip()[:1] in "[{" else b)


RUN_ID = secrets.token_hex(6)   # identifies this test run in logs
ISSUED_PHONES = []              # every number this run generated: the ONLY users a cleanup may delete


def new_phone():
    ph = "+7701" + "".join(secrets.choice("0123456789") for _ in range(7))
    ISSUED_PHONES.append(ph)
    return ph


PRIVILEGED_ROLES = {"admin", "operator", "control", "control-admin", "realm-admin"}


def users_by_phone(phone):
    """Exact match on the verified phone attribute (the admin q= filter is a prefix/contains search, so re-check)."""
    s, b = adm("GET", "/users?exact=false&q=" + urllib.parse.quote(f"phone_number:{phone}"))
    return [u for u in (b if isinstance(b, list) else []) if phone in (u.get("attributes") or {}).get("phone_number", [])]


def cleanup_issued_users():
    """Deletes only users whose phone number THIS run generated, and never a user holding a privileged role. Safe to call twice.
    Returns {"deleted": n, "skipped_privileged": n, "left": n}; `left` must be 0 after a clean run."""
    deleted = skipped = left = 0
    for ph in list(ISSUED_PHONES):
        for u in users_by_phone(ph):
            roles = {r["name"] for r in adm("GET", f"/users/{u['id']}/role-mappings/realm")[1] or []}
            if roles & PRIVILEGED_ROLES:
                skipped += 1
                continue
            adm("DELETE", f"/users/{u['id']}")
            deleted += 1
        left += len(users_by_phone(ph))
    return {"run_id": RUN_ID, "deleted": deleted, "skipped_privileged": skipped, "left": left}


def create_user(prefix, roles=(), otp_secret=None, password=None, phone=True):
    """Admin-provisioned user. Consumers/business/pro sign in by phone OTP (verified number); control uses password + TOTP."""
    password = password or secrets.token_urlsafe(18)
    name = f"{prefix}-{secrets.token_hex(4)}"
    phone_no = new_phone() if phone else None
    cred = [{"type": "password", "value": password, "temporary": False}]
    if otp_secret:
        cred.append({"type": "otp", "secretData": json.dumps({"value": otp_secret}),
                     "credentialData": json.dumps({"subType": "totp", "digits": 6, "period": 30, "algorithm": "HmacSHA1"})})
    attrs = {"phone_number": [phone_no], "phone_number_verified": ["true"]} if phone_no else {}
    s, b = adm("POST", "/users", {"username": name, "enabled": True, "credentials": cred, "attributes": attrs})
    assert s == 201, f"create user {s} {b}"
    uid = adm("GET", f"/users?username={name}&exact=true")[1][0]["id"]
    for r in roles:
        role = adm("GET", f"/roles/{r}")[1]
        assert adm("POST", f"/users/{uid}/role-mappings/realm", [role])[0] == 204
    return {"id": uid, "username": name, "password": password, "otp_secret": otp_secret, "phone": phone_no}


def delete_user(u):
    adm("DELETE", f"/users/{u['id']}")


def totp(secret, at=None):
    """RFC 6238. Keycloak stores the OTP secret as raw text; the authenticator app sees its base32 encoding."""
    key = secret.encode()
    counter = int((at or time.time()) // 30)
    digest = hmac.new(key, struct.pack(">Q", counter), hashlib.sha1).digest()
    off = digest[-1] & 0xF
    return f"{(struct.unpack('>I', digest[off:off + 4])[0] & 0x7FFFFFFF) % 10**6:06d}"


def pkce():
    verifier = secrets.token_urlsafe(48)
    return verifier, base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest()).rstrip(b"=").decode()


def auth_url(client, challenge, redirect=None, state="st", nonce="nn", extra=None):
    q = {"client_id": client, "response_type": "code", "scope": "openid", "redirect_uri": redirect or REDIRECT[client],
         "state": state, "nonce": nonce}
    if challenge:
        q.update({"code_challenge": challenge, "code_challenge_method": "S256"})
    q.update(extra or {})
    return f"{BASE}/protocol/openid-connect/auth?" + urllib.parse.urlencode(q)


class LoginResult:
    def __init__(self, status, headers, body, verifier, opener, client):
        self.status, self.headers, self.body, self.verifier, self.opener, self.client = status, headers, body, verifier, opener, client
        loc = headers.get("Location", "")
        self.redirected = status == 302 and loc.startswith(REDIRECT[client].split("://")[0] + "://")
        q = urllib.parse.parse_qs(urllib.parse.urlparse(loc).query) if self.redirected else {}
        self.code = (q.get("code") or [None])[0]
        self.error = (q.get("error") or [None])[0]
        self.state = (q.get("state") or [None])[0]

    @property
    def text(self):
        t = re.sub(r"<(script|style)[^>]*>.*?</\1>", " ", self.body, flags=re.S)
        return re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", html.unescape(t)))


def form_action(page, must_contain=None):
    """Action URL of the (first) <form> whose markup contains `must_contain` (login pages may carry other forms)."""
    for m in re.finditer(r'<form\b[^>]*action="([^"]+)"[^>]*>(.*?)</form>', page, re.S):
        if must_contain is None or must_contain in m.group(2):
            return html.unescape(m.group(1))
    return None


_last_send = {}


def sms_text(phone):
    """The last fake SMS to the number, or None."""
    s, b, _h = http("GET", f"{BASE}/zangar-test-sms/last?phone={urllib.parse.quote(phone)}", headers={"Authorization": "Bearer " + admin_token()})
    return json.loads(b)["text"] if s == 200 else None


def sms_code(phone, wait=5):
    """Reads the fake SMS through the admin-protected test endpoint (the only place a test OTP is readable)."""
    for _ in range(wait * 4):
        s, b, _h = http("GET", f"{BASE}/zangar-test-sms/last?phone={urllib.parse.quote(phone)}", headers={"Authorization": "Bearer " + admin_token()})
        if s == 200:
            m = re.search(r"(\d{6})", json.loads(b)["text"])
            if m:
                return m.group(1)
        time.sleep(0.25)
    raise AssertionError("no fake SMS for number")


def phone_flow(op, page, phone, code=None, wrong=False):
    """Drives the browser phone-OTP screens. Returns (status, body, headers) after the code form was submitted."""
    action = form_action(page, 'name="phone"')
    gap = 2.3 - (time.time() - _last_send.get(phone, 0))   # honour the LOCAL resend cooldown (2 s)
    if gap > 0:
        time.sleep(gap)
    s, body, h = http("POST", action, {"phone": phone}, opener=op, form=True)
    _last_send[phone] = time.time()
    action = form_action(body, 'name="code"')
    if not action:
        return s, body, h
    value = code or ("000000" if wrong else sms_code(phone))
    return http("POST", action, {"code": value}, opener=op, form=True)


def phone_start(client, phone, opener=None, respect_cooldown=True):
    """Opens the authorization page and submits the phone number. Returns (opener, verifier, status, body, headers)."""
    verifier, ch = pkce()
    op = opener or new_session()
    s, page, h = http("GET", auth_url(client, ch), opener=op)
    action = form_action(page, 'name="phone"')
    assert s == 200 and action, f"no phone form ({s})"
    gap = 2.3 - (time.time() - _last_send.get(phone, 0))
    if gap > 0 and respect_cooldown:
        time.sleep(gap)
    s, body, h = http("POST", action, {"phone": phone}, opener=op, form=True)
    _last_send[phone] = time.time()
    return op, verifier, s, body, h


def submit(op, body, field, value, client="zangar-client", verifier=None):
    """Posts one field of the current form (code / resend / change) and wraps the answer."""
    key = {"code": 'name="code"', "resend": 'name="resend"', "change": 'name="change"', "phone": 'name="phone"'}[field]
    action = form_action(body, key)
    assert action, f"form with {field} not on page"
    s, b, h = http("POST", action, {field: value}, opener=op, form=True)
    return LoginResult(s, h, b, verifier, op, client)


def login(client, user, otp=None, opener=None, challenge_override=None, redirect=None, scope="openid"):
    """Authorization Code + PKCE S256. Returns LoginResult (code present only if Keycloak redirected back with one)."""
    verifier, challenge = pkce()
    op = opener or new_session()
    s, page, h = http("GET", auth_url(client, challenge_override if challenge_override is not None else challenge, redirect, extra={"scope": scope}), opener=op)
    if s == 302:  # SSO: Keycloak answered directly
        return LoginResult(s, h, page, verifier, op, client)
    if s == 200 and form_action(page, 'name="phone"'):   # control shows it only in the DEV-only SMS exception flow
        s, body, h = phone_flow(op, page, user["phone"])
        return LoginResult(s, h, body, verifier, op, client)
    action = form_action(page, 'name="username"')
    if s != 200 or not action:
        return LoginResult(s, h, page, verifier, op, client)
    s, body, h = http("POST", action, {"username": user["username"], "password": user["password"]}, opener=op, form=True)
    if otp and s == 200:
        action = form_action(body, 'name="otp"')
        if action:
            s, body, h = http("POST", action, {"otp": otp}, opener=op, form=True)
    return LoginResult(s, h, body, verifier, op, client)


def token(client, code, verifier, redirect=None):
    return http("POST", f"{BASE}/protocol/openid-connect/token", {"grant_type": "authorization_code", "client_id": client,
                "code": code, "redirect_uri": redirect or REDIRECT[client], "code_verifier": verifier}, form=True)


def refresh(client, rt):
    return http("POST", f"{BASE}/protocol/openid-connect/token", {"grant_type": "refresh_token", "client_id": client, "refresh_token": rt}, form=True)


def tokens(client, user, otp=None, scope="openid"):
    r = login(client, user, otp, scope=scope)
    assert r.code, f"no code for {user['username']} on {client}: {r.status} {r.text[:200]}"
    s, b, _ = token(client, r.code, r.verifier)
    assert s == 200, f"token exchange {s} {b[:200]}"
    return json.loads(b)


def verify(access, audience="zangar-api", leeway=0):
    key = jwt.PyJWKClient(f"{BASE}/protocol/openid-connect/certs").get_signing_key_from_jwt(access).key
    return jwt.decode(access, key, algorithms=["RS256"], issuer=BASE, audience=audience, leeway=leeway)
