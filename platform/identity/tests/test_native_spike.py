"""SPIKE evidence (CI only): can a custom endpoint mint a STANDARD authorization code without a browser, and does everything after it
(token endpoint with PKCE, refresh rotation, logout, claims, cookies, gates) behave exactly like the browser flow?
Runs against the throwaway spike image (platform/identity/spikes/native-code). The phone proof is skipped on purpose: the spike
endpoint takes a user id from a master-realm admin. Prints one NATIVE_SPIKE_RESULT json line."""
import json, unittest, urllib.parse
import kc
from kc import BASE, REALM, KC, adm, admin_token, create_user, delete_user, http, pkce, refresh, token, verify

RESULT = {}


def spike(body):
    return http("POST", f"{KC}/realms/{REALM}/zangar-native-spike/code", body, {"Authorization": "Bearer " + admin_token()})


def native(user, client="zangar-client", redirect="zangar://callback", challenge=None, state="s-native", nonce="n-native", scope="openid"):
    verifier, ch = pkce()
    s, b, h = spike({"client_id": client, "redirect_uri": redirect, "code_challenge": challenge or ch, "state": state, "nonce": nonce,
                     "scope": scope, "user_id": user["id"]})
    return s, (json.loads(b) if b.lstrip()[:1] == "{" else b), h, verifier


def claims(access):
    return verify(access)


class NativeCodeSpike(unittest.TestCase):
    users = []

    @classmethod
    def setUpClass(cls):
        cls.u = create_user("nsp", roles=("consumer",))
        cls.users.append(cls.u)

    @classmethod
    def tearDownClass(cls):
        for u in cls.users:
            delete_user(u)
        print("NATIVE_SPIKE_RESULT " + json.dumps(RESULT))

    def exchange(self, code, verifier, client="zangar-client", redirect="zangar://callback"):
        return token(client, code, verifier, redirect)

    def test_01_code_without_browser_and_no_cookies(self):
        s, out, h, verifier = native(self.u)
        self.assertEqual(s, 200, out)
        self.assertIn("code", out, out)
        self.assertEqual(out.get("state"), "s-native")
        self.assertNotIn("Set-Cookie", h, "a native response must carry no browser session cookie")
        RESULT["code_issued"] = True
        RESULT["response_keys"] = sorted(out)
        s, b, _ = self.exchange(out["code"], verifier)
        self.assertEqual(s, 200, b)
        t = json.loads(b)
        self.assertTrue(t.get("refresh_token") and t.get("id_token"))
        c = claims(t["access_token"])
        self.assertEqual(c["azp"], "zangar-client")
        self.assertIn("consumer", c["roles"])
        idc = kc.jwt.decode(t["id_token"], options={"verify_signature": False})
        self.assertEqual(idc["nonce"], "n-native", "nonce must reach the ID token (the SDK validates it)")
        RESULT["token_exchange"] = True
        RESULT["native_claims"] = sorted(c)

    def test_02_claims_match_the_browser_flow(self):
        s, out, _, verifier = native(self.u)
        t_native = json.loads(self.exchange(out["code"], verifier)[1])
        t_browser = kc.tokens("zangar-client", self.u)   # real browser flow with the fake SMS
        a, b = claims(t_native["access_token"]), claims(t_browser["access_token"])
        for k in ("iss", "azp", "aud", "roles", "typ", "scope", "sub"):
            self.assertEqual(a.get(k), b.get(k), f"claim {k} differs between native and browser")
        self.assertEqual(sorted(a), sorted(b), "claim sets differ")
        RESULT["claims_equal_browser"] = True

    def test_03_code_is_single_use_and_pkce_bound(self):
        s, out, _, verifier = native(self.u)
        self.assertEqual(self.exchange(out["code"], "x" * 50)[0], 400, "wrong verifier must be refused")
        s2, out2, _, verifier2 = native(self.u)
        self.assertEqual(self.exchange(out2["code"], verifier2)[0], 200)
        self.assertEqual(self.exchange(out2["code"], verifier2)[0], 400, "replay must be refused")
        RESULT["pkce_and_single_use"] = True

    def test_04_refresh_rotation_and_reuse_detection(self):
        s, out, _, verifier = native(self.u)
        t = json.loads(self.exchange(out["code"], verifier)[1])
        s1, b1, _ = refresh("zangar-client", t["refresh_token"])
        self.assertEqual(s1, 200, b1)
        t2 = json.loads(b1)
        self.assertNotEqual(t2["refresh_token"], t["refresh_token"], "refresh token must rotate")
        self.assertEqual(refresh("zangar-client", t["refresh_token"])[0], 400, "old refresh token must be refused")
        self.assertEqual(refresh("zangar-client", t2["refresh_token"])[0], 400, "reuse must revoke the whole family")
        RESULT["rotation_and_reuse_detection"] = True

    def test_05_logout_revokes_the_session(self):
        s, out, _, verifier = native(self.u)
        t = json.loads(self.exchange(out["code"], verifier)[1])
        s1, b1, _ = http("POST", f"{BASE}/protocol/openid-connect/logout", {"client_id": "zangar-client", "refresh_token": t["refresh_token"]}, form=True)
        self.assertIn(s1, (200, 204), b1)
        self.assertEqual(refresh("zangar-client", t["refresh_token"])[0], 400, "refresh after logout must fail")
        RESULT["logout_revokes"] = True

    def test_06_other_clients_and_bad_requests_refused(self):
        for client, redir in (("zangar-business", "zangar-business://callback"), ("zangar-pro", "zangar-pro://callback"), ("zangar-control", "zangar-control://callback")):
            s, out, _, _ = native(self.u, client=client, redirect=redir)
            self.assertEqual(out.get("error"), "invalid_client", f"{client}: {out}")
        self.assertEqual(native(self.u, redirect="https://evil.example/cb")[1].get("error"), "invalid_redirect_uri")
        self.assertEqual(native(self.u, redirect="zangar://callback/../x")[1].get("error"), "invalid_redirect_uri")
        self.assertEqual(native(self.u, challenge="short")[1].get("error"), "invalid_code_challenge")
        s, out, _, _ = native({"id": "00000000-0000-0000-0000-000000000000"})
        self.assertEqual(out.get("error"), "invalid_user")
        RESULT["gates"] = True

    def test_07_endpoint_needs_a_master_admin(self):
        s, b, _ = http("POST", f"{KC}/realms/{REALM}/zangar-native-spike/code", {"client_id": "zangar-client"})
        self.assertIn(s, (401, 403), "the spike endpoint must not be public")
        RESULT["admin_only"] = True

    def test_08_disabled_user_gets_no_code(self):
        u = create_user("nsp-off", roles=("consumer",))
        self.users.append(u)
        self.assertEqual(adm("PUT", f"/users/{u['id']}", {"enabled": False})[0], 204)
        s, out, _, _ = native(u)
        self.assertNotIn("code", out, "a disabled account must never receive a code")
        RESULT["disabled_user_refused"] = True

    def test_09_pending_required_action_means_use_browser(self):
        u = create_user("nsp-ra", roles=("consumer",))
        self.users.append(u)
        self.assertEqual(adm("PUT", f"/users/{u['id']}", {"requiredActions": ["CONFIGURE_TOTP"]})[0], 204)
        s, out, _, _ = native(u)
        self.assertEqual(out.get("error"), "use_browser", out)
        RESULT["required_action_falls_back"] = True

    def test_10_events_record_the_login(self):
        s, evs = adm("GET", "/events?type=LOGIN&max=20")
        self.assertEqual(s, 200)
        self.assertTrue(any((e.get("details") or {}).get("zangar_native") == "spike" for e in evs), "native login must be audited as a LOGIN event")
        RESULT["login_event_written"] = True


if __name__ == "__main__":
    unittest.main()
