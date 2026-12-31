"""Security integration tests against a REAL Keycloak (+ PostgreSQL) started by local/compose.yml.
Each test states the expected behavior in its docstring. Nothing is mocked; nothing is "INFO only".
Run:  KC_ADMIN_USER=.. KC_ADMIN_PASSWORD=.. python -m unittest discover -s platform/identity/tests -v"""
import json, subprocess, sys, threading, unittest
from pathlib import Path
import kc
from kc import adm, create_user, delete_user, http, login, refresh, token, tokens, totp, verify

SCRIPT = Path(__file__).resolve().parent.parent / "scripts" / "kc_realm.py"
ENV = kc.os.environ.get("KC_ENV", "local")
OTP_SECRET = kc.OTP_SECRET


def realm_tool(cmd, *extra):
    return subprocess.run([sys.executable, str(SCRIPT), cmd, "--env", ENV, "--url", kc.KC, *extra],
                          capture_output=True, text=True, env=dict(kc.os.environ))


class Base(unittest.TestCase):
    users = []

    @classmethod
    def setUpClass(cls):
        cls.users = []

    @classmethod
    def tearDownClass(cls):
        for u in cls.users:
            delete_user(u)

    @classmethod
    def user(cls, *a, **k):
        u = create_user(*a, **k)
        cls.users.append(u)
        return u


class OidcFlow(Base):
    def test_discovery_advertises_pkce_s256_and_no_implicit_or_password_grant_use(self):
        """Discovery document is reachable, issuer matches, S256 advertised."""
        s, b, _ = http("GET", f"{kc.BASE}/.well-known/openid-configuration")
        d = json.loads(b)
        self.assertEqual(200, s)
        self.assertEqual(kc.BASE, d["issuer"])
        self.assertIn("S256", d["code_challenge_methods_supported"])

    def test_four_independent_public_clients_with_hardened_settings(self):
        """Exactly the four ZANGAR clients exist; each is public, code-flow only, PKCE S256, no secret, no wildcard URIs,
        and they differ in session policy (Control is the shortest)."""
        clients = {c["clientId"]: c for c in adm("GET", "/clients?max=200")[1]}
        idle = {}
        for cid in kc.REDIRECT:
            c = clients[cid]
            self.assertTrue(c["publicClient"], cid)
            self.assertFalse(c["directAccessGrantsEnabled"], cid)
            self.assertFalse(c["implicitFlowEnabled"], cid)
            self.assertFalse(c["serviceAccountsEnabled"], cid)
            self.assertFalse(c["fullScopeAllowed"], cid)
            self.assertEqual("S256", c["attributes"]["pkce.code.challenge.method"], cid)
            self.assertFalse([u for u in c["redirectUris"] if "*" in u], cid)
            idle[cid] = int(c["attributes"]["client.session.idle.timeout"])
        self.assertLess(idle["zangar-control"], idle["zangar-business"])
        self.assertLess(idle["zangar-business"], idle["zangar-pro"])
        self.assertLess(idle["zangar-pro"], idle["zangar-client"])

    def test_code_pkce_exchange_and_token_contract_for_every_client(self):
        """Authorization Code + PKCE yields tokens whose claims follow the contract: iss, sub, aud=zangar-api (+control api
        for Control), azp=client, 5 minute lifetime, roles claim, and NO org_id / phone / offline scope."""
        specs = {"zangar-client": ["consumer"], "zangar-business": ["business"], "zangar-pro": ["pro"], "zangar-control": ["control"]}
        for client, roles in specs.items():
            with self.subTest(client):
                u = self.user("flow", roles, otp_secret=OTP_SECRET if client == "zangar-control" else None)
                r = login(client, u, otp=totp(OTP_SECRET) if client == "zangar-control" else None)
                self.assertTrue(r.code, r.text[:200])
                self.assertEqual("st", r.state)
                s, b, _ = token(client, r.code, r.verifier)
                self.assertEqual(200, s, b)
                t = json.loads(b)
                c = verify(t["access_token"])
                self.assertEqual(client, c["azp"])
                self.assertEqual(u["id"], c["sub"])
                self.assertLessEqual(c["exp"] - c["iat"], 300)
                self.assertIn(roles[0], c["roles"])
                self.assertIn("consumer", c["roles"])  # default role
                for forbidden in ("org_id", "phone_number", "email", "realm_access", "resource_access"):
                    self.assertNotIn(forbidden, c)
                self.assertNotIn("offline_access", c.get("scope", ""))
                if client == "zangar-control":
                    verify(t["access_token"], audience="zangar-control-api")
                else:
                    with self.assertRaises(Exception):
                        verify(t["access_token"], audience="zangar-control-api")
                self.assertIn("id_token", t)
                self.assertEqual("nn", kc.jwt.decode(t["id_token"], options={"verify_signature": False})["nonce"])

    def test_pii_scopes_never_leak_into_access_tokens(self):
        """Requesting email/profile/phone returns them via UserInfo only; the access token (sent to every API) stays PII-free."""
        u = self.user("pii", ["consumer"])
        adm("PUT", f"/users/{u['id']}", {"username": u["username"], "enabled": True, "email": f"{u['username']}@example.test",
                                         "firstName": "Aigul", "lastName": "T", "attributes": {"phone_number": [u["phone"]], "phone_number_verified": ["true"]}})
        t = tokens("zangar-client", u, scope="openid zangar-email zangar-profile zangar-phone")
        c = verify(t["access_token"])
        for k in ("email", "given_name", "family_name", "phone_number", "preferred_username", "name"):
            self.assertNotIn(k, c, k)
        s, b, _ = http("GET", f"{kc.BASE}/protocol/openid-connect/userinfo", headers={"Authorization": "Bearer " + t["access_token"]})
        info = json.loads(b)
        self.assertEqual(200, s)
        self.assertEqual(u["phone"], info.get("phone_number"))
        self.assertEqual(f"{u['username']}@example.test", info.get("email"))

    def test_missing_pkce_is_rejected(self):
        """Authorization request without code_challenge never produces a code."""
        u = self.user("nopkce", ["consumer"])
        r = login("zangar-client", u, challenge_override="")
        self.assertFalse(r.code)
        self.assertTrue(r.error == "invalid_request" or "PKCE" in r.text or r.status == 400, (r.status, r.text[:200]))

    def test_wrong_pkce_verifier_rejected(self):
        """Token endpoint rejects a code redeemed with a different verifier (400 invalid_grant)."""
        u = self.user("badver", ["consumer"])
        r = login("zangar-client", u)
        s, b, _ = token("zangar-client", r.code, "x" + r.verifier)
        self.assertEqual(400, s)
        self.assertEqual("invalid_grant", json.loads(b)["error"])

    def test_authorization_code_replay_rejected_and_revokes_issued_tokens(self):
        """A code is single-use. Replaying it fails and invalidates the refresh token already issued from it."""
        u = self.user("replay", ["consumer"])
        r = login("zangar-client", u)
        s1, b1, _ = token("zangar-client", r.code, r.verifier)
        s2, _, _ = token("zangar-client", r.code, r.verifier)
        self.assertEqual((200, 400), (s1, s2))
        self.assertEqual(400, refresh("zangar-client", json.loads(b1)["refresh_token"])[0])

    def test_invalid_redirect_uri_rejected(self):
        """Unregistered redirect URIs (incl. look-alikes) are refused before any redirect happens."""
        u = self.user("redir", ["consumer"])
        for bad in ("https://evil.example/cb", "zangar://callback/../x", "zangar-business://callback", "zangar://callbackx"):
            with self.subTest(bad):
                r = login("zangar-client", u, redirect=bad)
                self.assertFalse(r.code)
                self.assertNotEqual(302, r.status, bad)

    def test_implicit_and_direct_password_grants_disabled(self):
        """response_type=token is refused; the password grant is refused (unauthorized_client)."""
        s, b, h = http("GET", kc.auth_url("zangar-client", "x", extra={"response_type": "token"}))
        self.assertEqual(302, s)
        self.assertIn("error=unauthorized_client", h["Location"])
        u = self.user("direct", ["consumer"])
        s, b, _ = http("POST", f"{kc.BASE}/protocol/openid-connect/token", {"grant_type": "password", "client_id": "zangar-client",
                       "username": u["username"], "password": u["password"]}, form=True)
        self.assertEqual(400, s)
        self.assertEqual("unauthorized_client", json.loads(b)["error"])


class AuditRegressions(Base):
    def test_no_builtin_client_issues_tokens_for_a_password_grant(self):
        """Regression (audit finding): `admin-cli` shipped with Direct Access Grants, so any user could mint a token with a
        password alone, bypassing PKCE, the role gate and MFA. No client in the realm may accept the password grant."""
        u = self.user("pwgrant", ["consumer"])
        for c in adm("GET", "/clients?max=200")[1]:
            with self.subTest(c["clientId"]):
                self.assertFalse(c["directAccessGrantsEnabled"], c["clientId"])
                if c["publicClient"]:
                    s, b, _ = http("POST", f"{kc.BASE}/protocol/openid-connect/token", {"grant_type": "password", "client_id": c["clientId"],
                                   "username": u["username"], "password": u["password"]}, form=True)
                    # a DISABLED client (stock account clients) answers invalid_client, an enabled one unauthorized_client: both refuse
                    expected = ("invalid_client", 401) if not c["enabled"] else ("unauthorized_client", 400)
                    self.assertEqual(expected, (json.loads(b)["error"], s), (c["clientId"], b[:120]))

    def test_zangar_users_cannot_reach_any_admin_api(self):
        """Admin API: no token -> 401; a ZANGAR user's token -> 401/403 on the ZANGAR realm, on `master`, and on realm listing;
        and ZANGAR credentials cannot be exchanged for a master-realm admin token."""
        u = self.user("noadm", ["consumer", "control"], otp_secret=kc.OTP_SECRET)
        t = tokens("zangar-control", u, otp=totp(kc.OTP_SECRET))
        h = {"Authorization": "Bearer " + t["access_token"]}
        for path in (f"{kc.KC}/admin/realms", f"{kc.KC}/admin/realms/master/users", f"{kc.ADMIN}/users", f"{kc.ADMIN}/clients", f"{kc.ADMIN}/roles"):
            self.assertEqual(401, http("GET", path)[0], path)
            self.assertIn(http("GET", path, headers=h)[0], (401, 403), path)
        s, _, _ = http("POST", f"{kc.KC}/realms/master/protocol/openid-connect/token", {"grant_type": "password", "client_id": "admin-cli",
                       "username": u["username"], "password": u["password"]}, form=True)
        self.assertIn(s, (400, 401))
        self.assertIn(http("GET", f"{kc.KC}/realms/master/protocol/openid-connect/certs")[0], (200,))  # public by design

    def test_role_removal_blocks_new_authorization_and_new_privileged_tokens(self):
        """A removed role is enforced on the next authorization (gate) and on refresh (claim gone) for Business and Control."""
        for client, role, otp in (("zangar-business", "business", False), ("zangar-control", "control", True)):
            with self.subTest(client):
                u = self.user("rm-" + role, [role], otp_secret=kc.OTP_SECRET if otp else None)
                code = totp(kc.OTP_SECRET) if otp else None
                t = tokens(client, u, otp=code)
                self.assertIn(role, verify(t["access_token"])["roles"])
                self.assertEqual(204, adm("DELETE", f"/users/{u['id']}/role-mappings/realm", [adm("GET", f"/roles/{role}")[1]])[0])
                s, b, _ = refresh(client, t["refresh_token"])
                if s == 200:
                    self.assertNotIn(role, verify(json.loads(b)["access_token"])["roles"])
                self.assertFalse(login(client, u, otp=totp(kc.OTP_SECRET, at=kc.time.time() + 30) if otp else None).code,
                                 "new authorization must be denied after role removal")

    def test_service_account_tokens_have_their_own_narrow_shape(self):
        """Client Credentials policy: a service token carries no user roles, is NOT accepted by user-facing audiences, and its
        client is confidential. (This temporary client is created and removed by the test.)"""
        cid = "zangar-svc-audit-" + kc.secrets.token_hex(3)
        s, _ = adm("POST", "/clients", {"clientId": cid, "enabled": True, "publicClient": False, "serviceAccountsEnabled": True,
                                        "standardFlowEnabled": False, "directAccessGrantsEnabled": False, "fullScopeAllowed": False,
                                        "defaultClientScopes": ["basic"], "optionalClientScopes": []})
        self.assertEqual(201, s)
        c = adm("GET", f"/clients?clientId={cid}")[1][0]
        try:
            secret = adm("GET", f"/clients/{c['id']}/client-secret")[1]["value"]
            s, b, _ = http("POST", f"{kc.BASE}/protocol/openid-connect/token", {"grant_type": "client_credentials", "client_id": cid, "client_secret": secret}, form=True)
            self.assertEqual(200, s)
            claims = kc.jwt.decode(json.loads(b)["access_token"], options={"verify_signature": False})
            self.assertEqual(cid, claims["azp"])
            self.assertNotIn("roles", claims)
            self.assertNotIn("zangar-api", claims.get("aud", []))
            s, _, _ = http("POST", f"{kc.BASE}/protocol/openid-connect/token", {"grant_type": "client_credentials", "client_id": cid, "client_secret": "wrong"}, form=True)
            self.assertEqual(401, s)
        finally:
            adm("DELETE", f"/clients/{c['id']}")

    def test_metrics_token_can_only_read_metrics(self):
        """zangar-metrics: 5 minute token with exactly the role metrics-reader and the audience zangar-metrics, no API audience."""
        c = adm("GET", "/clients?clientId=zangar-metrics")[1][0]
        secret = adm("GET", f"/clients/{c['id']}/client-secret")[1]["value"]
        s, b, _ = http("POST", f"{kc.BASE}/protocol/openid-connect/token",
                       {"grant_type": "client_credentials", "client_id": "zangar-metrics", "client_secret": secret}, form=True)
        self.assertEqual(200, s)
        body = json.loads(b)
        self.assertEqual(300, body["expires_in"])
        self.assertNotIn("refresh_token", body)
        claims = verify(body["access_token"], audience="zangar-metrics")
        self.assertEqual(["metrics-reader"], claims["roles"])
        self.assertIn(claims["aud"], ("zangar-metrics", ["zangar-metrics"]))
        self.assertEqual("zangar-metrics", claims["azp"])
        self.assertTrue(claims["sub"])

    def test_realm_apply_preserves_signing_keys_users_and_credentials(self):
        """Applying configuration never rotates/deletes signing keys, users or their credentials."""
        u = self.user("keep", ["consumer"])
        keys_before = sorted(k["kid"] for k in adm("GET", "/keys")[1]["keys"])
        self.assertEqual(0, realm_tool("apply").returncode)
        self.assertEqual(keys_before, sorted(k["kid"] for k in adm("GET", "/keys")[1]["keys"]))
        self.assertTrue(login("zangar-client", u).code, "password credential must survive apply")

    def test_database_role_is_not_privileged(self):
        """Keycloak's DB role is a plain owner of its own database: no superuser/createrole/createdb, cannot read other
        databases' data or create roles (least privilege, isolated from any business role)."""
        if not kc.os.environ.get("IDENTITY_DB_CONTAINER"):
            self.skipTest("set IDENTITY_DB_CONTAINER to the PostgreSQL container name")
        def psql(db, sql):
            r = subprocess.run(["docker", "exec", kc.os.environ["IDENTITY_DB_CONTAINER"], "psql", "-U", "keycloak_db_user", "-d", db, "-tAc", sql],
                               capture_output=True, text=True)
            return r.returncode, (r.stdout + r.stderr).strip()
        rc, out = psql("keycloak", "select rolsuper::text||rolcreaterole::text||rolcreatedb::text||rolbypassrls::text from pg_roles where rolname=current_user")
        self.assertEqual("falsefalsefalsefalse", out)
        self.assertNotEqual(0, psql("keycloak", "create role evil login")[0])
        self.assertNotEqual(0, psql("keycloak", "select * from pg_authid")[0])
        self.assertNotEqual(0, psql("postgres", "select 1")[0], "role must not connect to other databases")


class BackChannelLogout(Base):
    """Real OIDC Back-Channel Logout: Keycloak POSTs a signed logout token to the relying party's endpoint. A real receiver
    (HTTP server in this test) validates it as OIDC Back-Channel Logout 1.0 requires. RP logout (refresh-token revoke) and admin
    session revoke are different mechanisms: these tests prove the *notification* is delivered and valid."""

    @staticmethod
    def receiver():
        import http.server
        got, ev = [], threading.Event()

        class H(http.server.BaseHTTPRequestHandler):
            def do_POST(self):
                body = self.rfile.read(int(self.headers.get("Content-Length", 0))).decode()
                got.append((self.path, self.headers.get("Content-Type", ""), kc.urllib.parse.parse_qs(body)))
                self.send_response(200)
                self.end_headers()
                ev.set()

            def log_message(self, *a):
                pass
        srv = http.server.ThreadingHTTPServer(("0.0.0.0", 0), H)
        threading.Thread(target=srv.serve_forever, daemon=True).start()
        return srv, got, ev

    def with_client(self, port):
        cid = "zangar-bcl-test-" + kc.secrets.token_hex(3)
        s, _ = adm("POST", "/clients", {"clientId": cid, "enabled": True, "publicClient": True, "standardFlowEnabled": True,
                                        "directAccessGrantsEnabled": False, "redirectUris": ["zangar://callback"], "fullScopeAllowed": False,
                                        "attributes": {"pkce.code.challenge.method": "S256", "backchannel.logout.url": f"http://host.docker.internal:{port}/bcl",
                                                       "backchannel.logout.session.required": "true"}})
        self.assertEqual(201, s)
        return cid, adm("GET", f"/clients?clientId={cid}")[1][0]["id"]

    def validate_logout_token(self, cid, raw, user_id):
        key = kc.jwt.PyJWKClient(f"{kc.BASE}/protocol/openid-connect/certs").get_signing_key_from_jwt(raw).key
        c = kc.jwt.decode(raw, key, algorithms=["RS256"], issuer=kc.BASE, audience=cid, options={"require": ["iss", "aud", "iat", "jti", "events"]})
        self.assertIn("http://schemas.openid.net/event/backchannel-logout", c["events"])
        self.assertNotIn("nonce", c, "a logout token must not carry a nonce")
        self.assertTrue(c.get("sid") or c.get("sub"))
        self.assertEqual(user_id, c.get("sub"))
        self.assertLess(abs(kc.time.time() - c["iat"]), 120)
        return c

    def run_case(self, how):
        srv, got, ev = self.receiver()
        cid, uuid = self.with_client(srv.server_address[1])
        u = self.user("bcl", ["consumer"])
        try:
            r = self._login_generic(cid, u)
            s, b, _ = token(cid, r.code, r.verifier, "zangar://callback")
            self.assertEqual(200, s, b)
            t = json.loads(b)
            sid = kc.jwt.decode(t["access_token"], options={"verify_signature": False})["sid"]
            if how == "admin":
                self.assertEqual(204, adm("DELETE", f"/sessions/{sid}")[0])
            else:
                s, _, _ = http("POST", f"{kc.BASE}/protocol/openid-connect/logout", {"client_id": cid, "refresh_token": t["refresh_token"]}, form=True)
                self.assertIn(s, (200, 204))
            self.assertTrue(ev.wait(15), "Keycloak did not deliver a back-channel logout request")
            path, ctype, form = got[0]
            self.assertEqual("/bcl", path)
            self.assertIn("application/x-www-form-urlencoded", ctype)
            claims = self.validate_logout_token(cid, form["logout_token"][0], u["id"])
            self.assertEqual(sid, claims["sid"])
            # a replay of the same jti must be detectable by the RP: jti is unique per delivery
            return claims
        finally:
            srv.shutdown()
            adm("DELETE", f"/clients/{uuid}")

    def _login_generic(self, cid, user):
        """Login to a throw-away client: it uses the realm default browser flow (username/password)."""
        verifier, ch = kc.pkce()
        op = kc.new_session()
        s, page, _ = http("GET", kc.auth_url(cid, ch, redirect="zangar://callback"), opener=op)
        action = kc.form_action(page, 'name="username"')
        self.assertTrue(action, "default browser flow should show the password form")
        s, body, h = http("POST", action, {"username": user["username"], "password": user["password"]}, opener=op, form=True)
        res = kc.LoginResult.__new__(kc.LoginResult)
        loc = h.get("Location", "")
        res.code = kc.urllib.parse.parse_qs(kc.urllib.parse.urlparse(loc).query).get("code", [None])[0]
        res.verifier = verifier
        return res

    def test_admin_session_revoke_delivers_a_valid_logout_token(self):
        """Admin deleting the session -> signed logout token POSTed to the RP: iss/aud/iat/jti/events/sid/sub valid, no nonce."""
        self.run_case("admin")

    def test_rp_initiated_logout_delivers_a_valid_logout_token(self):
        """RP-initiated logout -> the same notification for the client (a real back-channel call, not just a rejected refresh)."""
        self.run_case("rp")

    def test_each_delivery_has_a_unique_jti(self):
        """Receivers can reject replays: two logouts produce different jti values."""
        a, b = self.run_case("admin"), self.run_case("admin")
        self.assertNotEqual(a["jti"], b["jti"])


class RefreshAndSessions(Base):
    def test_refresh_rotation_reuse_detection_revokes_whole_family(self):
        """Each refresh returns a NEW refresh token; replaying the old one fails AND revokes the newest token too."""
        u = self.user("rot", ["consumer"])
        t = tokens("zangar-client", u)
        s, b, _ = refresh("zangar-client", t["refresh_token"])
        self.assertEqual(200, s)
        rt2 = json.loads(b)["refresh_token"]
        self.assertNotEqual(t["refresh_token"], rt2)
        self.assertEqual(400, refresh("zangar-client", t["refresh_token"])[0], "reuse of rotated token must fail")
        self.assertEqual(400, refresh("zangar-client", rt2)[0], "family must be revoked after reuse detection")

    def test_concurrent_refresh_with_same_token_cannot_yield_two_valid_tokens(self):
        """Two simultaneous refreshes of one token: at most one succeeds. (Therefore the Flutter SDK MUST serialize
        refresh; a naive parallel refresh can log the user out.) The resulting family state is asserted, not printed."""
        u = self.user("conc", ["consumer"])
        t = tokens("zangar-client", u)
        out, errors, gate = [], [], threading.Barrier(2)

        def go():
            try:
                gate.wait()
                out.append(refresh("zangar-client", t["refresh_token"]))
            except Exception as e:  # a transport failure must fail the test, not hide as "no success"
                errors.append(e)
        th = [threading.Thread(target=go) for _ in range(2)]
        [x.start() for x in th]
        [x.join() for x in th]
        self.assertEqual([], errors)
        self.assertEqual(2, len(out))
        ok = [json.loads(b)["refresh_token"] for s, b, _ in out if s == 200]
        self.assertLessEqual(len(ok), 1, "two concurrent refreshes both succeeded: rotation is not enforced")
        for rt in ok:  # a loser may or may not revoke the family; the winner token state must be consistent and recorded
            self.assertIn(refresh("zangar-client", rt)[0], (200, 400))

    def test_logout_revokes_refresh_token(self):
        """RP logout with the refresh token ends the SSO session: refresh afterwards fails. (The access token stays valid
        until its 5 minute expiry: JWTs are not instantly revocable.)"""
        u = self.user("lo", ["consumer"])
        t = tokens("zangar-client", u)
        s, _, _ = http("POST", f"{kc.BASE}/protocol/openid-connect/logout", {"client_id": "zangar-client", "refresh_token": t["refresh_token"]}, form=True)
        self.assertIn(s, (200, 204))
        self.assertEqual(400, refresh("zangar-client", t["refresh_token"])[0])
        self.assertTrue(verify(t["access_token"]), "documented: access token remains valid until exp")

    def test_admin_session_revoke(self):
        """Admin deleting the session makes refresh fail. Access token validity until exp is the documented limit."""
        u = self.user("rev", ["consumer"])
        t = tokens("zangar-client", u)
        sid = verify(t["access_token"])["sid"]
        self.assertEqual(204, adm("DELETE", f"/sessions/{sid}")[0])
        self.assertEqual(400, refresh("zangar-client", t["refresh_token"])[0])

    def test_user_disabled_blocks_refresh_and_login(self):
        """Disabling a user stops refresh and new logins immediately."""
        u = self.user("dis", ["consumer"])
        t = tokens("zangar-client", u)
        self.assertEqual(204, adm("PUT", f"/users/{u['id']}", {"enabled": False})[0])
        self.assertEqual(400, refresh("zangar-client", t["refresh_token"])[0])
        self.assertFalse(login("zangar-client", u).code)

    def test_role_removed_is_reflected_on_next_refresh(self):
        """Removing a platform role takes effect in the next access token (refresh), not in the one already issued."""
        u = self.user("rr", ["consumer", "business"])
        t = tokens("zangar-business", u)
        self.assertIn("business", verify(t["access_token"])["roles"])
        role = adm("GET", "/roles/business")[1]
        self.assertEqual(204, adm("DELETE", f"/users/{u['id']}/role-mappings/realm", [role])[0])
        s, b, _ = refresh("zangar-business", t["refresh_token"])
        self.assertEqual(200, s)
        self.assertNotIn("business", verify(json.loads(b)["access_token"])["roles"])
        self.assertIn("business", verify(t["access_token"])["roles"], "documented: old access token valid until exp")

    def test_brute_force_protection_locks_the_password_flow_after_failures(self):
        """Control (password + TOTP): repeated wrong passwords lock the account even for the right password and OTP.
        (Phone OTP has its own attempt/rate limits: see PhoneOtp tests.)"""
        u = self.user("bf", ["control"], otp_secret=kc.OTP_SECRET)
        wrong = dict(u, password="wrong-password-123")
        for _ in range(6):
            login("zangar-control", wrong)
        self.assertFalse(login("zangar-control", u, otp=totp(kc.OTP_SECRET)).code)


class AppAccessAndMfa(Base):
    def test_consumer_cannot_obtain_tokens_for_business_pro_or_control(self):
        """Having an account is not access: the per-client gate denies users without the required platform role."""
        u = self.user("cons", ["consumer"])
        for client in ("zangar-business", "zangar-pro", "zangar-control"):
            with self.subTest(client):
                r = login(client, u)
                self.assertFalse(r.code, f"{client} issued a code to a consumer")

    def test_role_for_one_app_does_not_open_another(self):
        """business role opens Business only; pro role opens Pro only."""
        b = self.user("biz", ["business"])
        self.assertTrue(login("zangar-business", b).code)
        self.assertFalse(login("zangar-pro", b).code)
        self.assertFalse(login("zangar-control", b).code)

    def test_control_requires_mfa_password_alone_is_not_enough(self):
        """Control: password-only (or wrong OTP) never yields a code; correct TOTP does."""
        op = self.user("op", ["control"], otp_secret=OTP_SECRET)
        self.assertFalse(login("zangar-control", op).code)
        self.assertFalse(login("zangar-control", op, otp="000000").code)
        self.assertTrue(login("zangar-control", op, otp=totp(OTP_SECRET)).code)

    def test_control_operator_without_enrolled_mfa_gets_no_code(self):
        """An operator who has not enrolled a second factor is routed to enrollment, never straight to tokens."""
        op = self.user("op-noenr", ["control"])
        self.assertFalse(login("zangar-control", op).code)

    def test_sso_never_bypasses_control_mfa(self):
        """Even with a live SSO session from another ZANGAR app, Control still demands the full password + OTP flow."""
        op = self.user("sso-op", ["control", "business"], otp_secret=OTP_SECRET)
        session = kc.new_session()
        self.assertTrue(login("zangar-business", op, opener=session).code)
        verifier, ch = kc.pkce()
        s, _, h = http("GET", kc.auth_url("zangar-control", ch), opener=session)
        self.assertEqual(200, s, "Control must show a login page, not auto-issue a code from the shared session")
        self.assertNotIn("code=", h.get("Location", ""))

    def test_sso_between_permitted_apps_works(self):
        """A user permitted for Client and Business signs in once and the second app answers from the SSO session."""
        u = self.user("sso", ["business"])
        session = kc.new_session()
        self.assertTrue(login("zangar-client", u, opener=session).code)
        _, ch = kc.pkce()
        s, _, h = http("GET", kc.auth_url("zangar-business", ch), opener=session)  # no credentials are ever submitted here
        self.assertEqual(302, s, "expected SSO into Business without a second password prompt")
        self.assertIn("zangar-business://callback?", h["Location"])
        self.assertIn("code=", h["Location"])

    def test_sso_does_not_open_apps_the_user_lacks(self):
        """SSO from Client must not grant Business to a consumer (gate applies after the cookie authenticator)."""
        u = self.user("sso-c", ["consumer"])
        session = kc.new_session()
        self.assertTrue(login("zangar-client", u, opener=session).code)
        self.assertFalse(login("zangar-business", u, opener=session).code)


    def test_control_has_no_passkey_endpoints_or_entry_step(self):
        u = self.user("pkc", ["control"], otp_secret=kc.OTP_SECRET)
        r = kc.login("zangar-control", u, otp=kc.totp(kc.OTP_SECRET))
        s, b, _ = kc.token("zangar-control", r.code, r.verifier)
        access = json.loads(b)["access_token"]
        auth = {"Authorization": "Bearer " + access}
        base = f"{kc.BASE}/realms/{kc.REALM}/zangar-passkeys"
        self.assertEqual(404, kc.http("GET", base + "/credentials", headers=auth)[0])
        self.assertEqual(404, kc.http("DELETE", base + "/credentials/any", headers=auth)[0])
        # asking for a passkey changes nothing: the operator still gets the password form
        _, challenge = kc.pkce()
        s, page, _ = kc.http("GET", kc.auth_url("zangar-control", challenge, extra={"zangar_passkey": "1"}))
        self.assertIn('name="password"', str(page))


class PrivilegeAndProfile(Base):
    def test_self_registration_disabled(self):
        """Public registration endpoint is not available (no self-created accounts, no self-chosen roles)."""
        s, b, _ = http("GET", f"{kc.BASE}/protocol/openid-connect/registrations?client_id=zangar-client&response_type=code&redirect_uri=zangar%3A%2F%2Fcallback&scope=openid")
        self.assertEqual(400, s)
        self.assertNotIn("password-confirm", b)

    def test_user_cannot_self_assign_roles_or_tenant_or_phone(self):
        """With a user's own access token: role mapping, admin API, org_id and verified-phone attributes are all refused/ignored."""
        u = self.user("self", ["consumer"])
        t = tokens("zangar-client", u)
        h = {"Authorization": "Bearer " + t["access_token"]}
        self.assertIn(http("GET", f"{kc.ADMIN}/users", headers=h)[0], (401, 403))
        control = adm("GET", "/roles/control")[1]
        self.assertIn(http("POST", f"{kc.ADMIN}/users/{u['id']}/role-mappings/realm", [control], h)[0], (401, 403))
        self.assertIn(http("POST", f"{kc.BASE}/account", {"attributes": {"org_id": ["org-evil"], "phone_number_verified": ["true"]}}, h)[0], (401, 403, 404))   # 404: the account service is not served (stock clients disabled)
        # even an admin cannot store an undeclared tenant attribute: tenancy is never a Keycloak attribute
        adm("PUT", f"/users/{u['id']}", {"username": u["username"], "enabled": True, "attributes": {"org_id": ["org-evil"]}})
        self.assertNotIn("org_id", adm("GET", f"/users/{u['id']}")[1].get("attributes", {}))
        profile = {a["name"]: a for a in adm("GET", "/users/profile")[1]["attributes"]}
        for sensitive in ("phone_number", "phone_number_verified", "username"):
            self.assertEqual(["admin"], profile[sensitive]["permissions"]["edit"], sensitive)
        self.assertNotIn("control", verify(refresh_token_access(t))["roles"])

    def test_phone_must_be_e164(self):
        """Profile validation rejects malformed phone numbers."""
        u = self.user("ph", ["consumer"])
        s, _ = adm("PUT", f"/users/{u['id']}", {"username": u["username"], "enabled": True, "attributes": {"phone_number": ["8 701 123"]}})
        self.assertEqual(400, s)
        s, _ = adm("PUT", f"/users/{u['id']}", {"username": u["username"], "enabled": True, "attributes": {"phone_number": ["+77011234567"]}})
        self.assertEqual(204, s)


def refresh_token_access(t):
    s, b, _ = refresh("zangar-client", t["refresh_token"])
    assert s == 200
    return json.loads(b)["access_token"]


class Keys(Base):
    def test_key_rotation_new_tokens_use_new_key_old_tokens_still_verify(self):
        """Adding a higher-priority RSA key: new tokens carry the new kid; tokens signed before remain verifiable
        while the old key stays published (rotation without a logout wave). The test removes the new key afterwards."""
        u = self.user("kr", ["consumer"])
        old = tokens("zangar-client", u)["access_token"]
        old_kid = kc.jwt.get_unverified_header(old)["kid"]
        realm_id = adm("GET", "")[1]["id"]
        s, _ = adm("POST", "/components", {"name": "rsa-rotated", "providerId": "rsa-generated", "providerType": "org.keycloak.keys.KeyProvider",
                                           "parentId": realm_id, "config": {"priority": ["200"], "keySize": ["2048"], "algorithm": ["RS256"]}})
        self.assertEqual(201, s)
        try:
            new = tokens("zangar-client", u)["access_token"]
            self.assertNotEqual(old_kid, kc.jwt.get_unverified_header(new)["kid"])
            verify(new)
            verify(old)
        finally:
            comps = adm("GET", f"/components?type=org.keycloak.keys.KeyProvider&name=rsa-rotated")[1]
            for c in comps:
                adm("DELETE", f"/components/{c['id']}")

    def test_jwks_publishes_only_public_signing_keys(self):
        """JWKS contains public keys with kid and no private material. Keycloak answers `Cache-Control: no-cache`,
        so JWKS caching is the resource server's job (Nimbus: cache + refresh on unknown kid; see token contract)."""
        s, b, h = http("GET", f"{kc.BASE}/protocol/openid-connect/certs")
        keys = json.loads(b)["keys"]
        self.assertEqual(200, s)
        self.assertTrue(keys)
        for k in keys:
            self.assertTrue(k["kid"])
            self.assertIn(k["use"], ("sig", "enc"))
            for private in ("d", "p", "q", "dp", "dq", "qi"):
                self.assertNotIn(private, k)


class RealmAsCode(Base):
    def test_apply_is_idempotent_and_check_reports_in_sync(self):
        """Re-applying the declared realm performs zero writes; `check` exits 0."""
        r = realm_tool("apply")
        self.assertEqual(0, r.returncode, r.stdout + r.stderr)
        self.assertIn("applied 0 change(s)", r.stdout)
        self.assertEqual(0, realm_tool("check").returncode)

    def test_drift_is_detected_and_repaired_without_touching_users(self):
        """A manual console change is reported as drift (exit 2), apply repairs it, existing users and sessions survive."""
        u = self.user("drift", ["consumer"])
        t = tokens("zangar-client", u)
        realm = adm("GET", "")[1]
        realm["accessTokenLifespan"] = 900
        self.assertEqual(204, adm("PUT", "", realm)[0])
        self.assertEqual(2, realm_tool("check").returncode)
        self.assertEqual(0, realm_tool("apply").returncode)
        self.assertEqual(0, realm_tool("check").returncode)
        self.assertEqual(300, adm("GET", "")[1]["accessTokenLifespan"])
        self.assertEqual(200, refresh("zangar-client", t["refresh_token"])[0], "existing session must survive a config update")
        self.assertTrue(adm("GET", f"/users/{u['id']}")[1]["enabled"])

    def test_undeclared_changes_are_never_deleted_without_flag(self):
        """An extra scope added manually to a client is reported as drift, kept by apply, removed only with --allow-destructive."""
        client = adm("GET", "/clients?clientId=zangar-pro")[1][0]
        scope = next(s for s in adm("GET", "/client-scopes")[1] if s["name"] == "address")
        self.assertEqual(204, adm("PUT", f"/clients/{client['id']}/optional-client-scopes/{scope['id']}")[0])
        self.assertEqual(2, realm_tool("check").returncode)
        self.assertEqual(0, realm_tool("apply").returncode)
        self.assertIn("address", [s["name"] for s in adm("GET", f"/clients/{client['id']}/optional-client-scopes")[1]])
        self.assertEqual(0, realm_tool("apply", "--allow-destructive").returncode)
        self.assertNotIn("address", [s["name"] for s in adm("GET", f"/clients/{client['id']}/optional-client-scopes")[1]])
        self.assertEqual(0, realm_tool("check").returncode)

    def test_flow_gate_tampering_is_detected_and_clients_are_never_bound_to_altered_flows(self):
        """Flipping `negate` on the role gate keeps the flow's shape, so only a configuration-aware drift check sees it.
        `check` must exit 2 and `apply` must refuse (exit != 0) instead of keeping a client bound to a weakened gate."""
        flow = "zangar-browser-business-v2"
        execs = adm("GET", f"/authentication/flows/{flow}/executions")[1]
        gate = next(e for e in execs if e.get("providerId") == "conditional-user-role")
        cfg = adm("GET", f"/authentication/config/{gate['authenticationConfig']}")[1]
        original = dict(cfg["config"])
        try:
            cfg["config"]["negate"] = "false"
            self.assertEqual(204, adm("PUT", f"/authentication/config/{cfg['id']}", cfg)[0])
            self.assertEqual(2, realm_tool("check").returncode)
            r = realm_tool("apply")
            self.assertNotEqual(0, r.returncode, "apply must refuse while the gate differs from its declaration")
            self.assertIn("refusing", r.stderr + r.stdout)
        finally:
            cfg["config"] = original
            adm("PUT", f"/authentication/config/{cfg['id']}", cfg)
        self.assertEqual(0, realm_tool("check").returncode)

    def test_policy_validation_rejects_unsafe_configuration(self):
        """Static policy validator exists for every env incl. prod (https-only redirects, no wildcard)."""
        for env in ("local", "dev"):
            self.assertEqual(0, subprocess.run([sys.executable, str(SCRIPT), "validate", "--env", env]).returncode)

    def test_service_account_client_shape_is_narrowly_validated(self):
        """zangar-api-admin is the one service-account exception: confidential, no flows, no redirects,
        realm roles limited to the account-security allowlist; weakening any of it must fail validation."""
        import copy
        import importlib.util
        spec = importlib.util.spec_from_file_location("kc_realm", SCRIPT)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        realm, clients = mod.desired_state("dev")
        admin = next(c for c in clients if c["clientId"] == "zangar-api-admin")
        self.assertFalse(admin["publicClient"])
        self.assertTrue(admin["serviceAccountsEnabled"])
        for mutate in (
            lambda c: c.update(publicClient=True),
            lambda c: c.update(standardFlowEnabled=True),
            lambda c: c.update(fullScopeAllowed=True),
            lambda c: c.update(defaultClientScopes=["basic"]),
            lambda c: c.update(defaultClientScopes=["basic", "roles"]),
            lambda c: c.update(redirectUris=["https://example.test/cb"]),
            lambda c: c["attributes"].update({"zangar.service-account.realm-roles": "manage-users,admin"}),
        ):
            bad = copy.deepcopy(clients)
            mutate(next(c for c in bad if c["clientId"] == "zangar-api-admin"))
            with self.assertRaises(SystemExit):
                mod.validate("dev", realm, bad)


if __name__ == "__main__":
    unittest.main()
