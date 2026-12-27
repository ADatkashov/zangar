"""Native in-app phone sign-in (ADR-009) against real Keycloak: same OTP rules as the browser flow, standard authorization code out.
LOCAL timings (see environments/local.json): code lifetime 30 s, resend cooldown 2 s, 5 attempts, 5 SMS per phone per hour."""
import json, time, unittest, urllib.parse
import kc
from kc import BASE, REALM, KC, adm, create_user, delete_user, http, new_phone, pkce, refresh, sms_code, sms_text, token, verify

NATIVE = f"{KC}/realms/{REALM}/zangar-native-auth/otp"
REDIRECT = "zangar://callback"


def post(path, body):
    s, b, h = http("POST", f"{NATIVE}/{path}", body)
    return s, (json.loads(b) if b.lstrip()[:1] == "{" else b), h


def request(phone, client="zangar-client", redirect=REDIRECT, challenge=None, state="st-n", nonce="no-n", scope="openid", **extra):
    verifier, ch = pkce()
    s, out, h = post("request", {"client_id": client, "redirect_uri": redirect, "phone": phone, "code_challenge": challenge or ch,
                                 "state": state, "nonce": nonce, "scope": scope, **extra})
    return s, out, h, verifier


def fresh_code(phone):
    """Waits for the LOCAL resend cooldown (2 s) so back-to-back requests in one test never hit it by accident."""
    time.sleep(2.3)
    return sms_code(phone)


class NativeOtp(unittest.TestCase):
    users = []

    @classmethod
    def tearDownClass(cls):
        for u in cls.users:
            delete_user(u)
        kc.cleanup_issued_users()

    def sign_in(self, phone):
        s, out, h, verifier = request(phone)
        self.assertEqual(s, 200, out)
        code = sms_code(phone)
        s, res, h = post("verify", {"txn": out["txn"], "code": code})
        self.assertEqual(s, 200, res)
        return res, verifier, h

    def test_01_full_flow_creates_the_account_and_returns_a_standard_code(self):
        phone = new_phone()
        s, out, h, verifier = request(phone)
        self.assertEqual(s, 200, out)
        self.assertEqual(out["code_length"], 6)
        self.assertEqual(out["resend_after"], 2)
        self.assertEqual(len(out["txn"]), 43)
        self.assertNotIn("Set-Cookie", h)
        self.assertIn("no-store", h.get("Cache-Control", ""))
        code = sms_code(phone)
        s, res, h = post("verify", {"txn": out["txn"], "code": code})
        self.assertEqual(s, 200, res)
        self.assertEqual(res["state"], "st-n")
        self.assertNotIn("Set-Cookie", h, "a native response must carry no browser session cookie")
        s, b, _ = token("zangar-client", res["code"], verifier, REDIRECT)
        self.assertEqual(s, 200, b)
        t = json.loads(b)
        c = verify(t["access_token"])
        self.assertEqual(c["azp"], "zangar-client")
        self.assertIn("consumer", c["roles"])
        self.assertEqual(kc.jwt.decode(t["id_token"], options={"verify_signature": False})["nonce"], "no-n")
        owners = kc.users_by_phone(phone)
        self.assertEqual(len(owners), 1, "exactly one account is created for a new number")
        self.assertTrue(owners[0]["username"].startswith("u-"), "the number is not an identifier")

    def test_02_existing_account_signs_in_and_claims_equal_the_browser_flow(self):
        u = create_user("nat", roles=("consumer",))
        self.users.append(u)
        res, verifier, _ = self.sign_in(u["phone"])
        native = json.loads(token("zangar-client", res["code"], verifier, REDIRECT)[1])
        time.sleep(2.5)  # the browser flow shares the number's resend cooldown (2 s locally); wait it out so a fresh code is sent
        browser = kc.tokens("zangar-client", u)
        a, b = verify(native["access_token"]), verify(browser["access_token"])
        for k in ("iss", "azp", "aud", "roles", "typ", "scope", "sub"):
            self.assertEqual(a.get(k), b.get(k), k)
        self.assertEqual(sorted(a), sorted(b))
        self.assertEqual(len(kc.users_by_phone(u["phone"])), 1, "no duplicate account")

    def test_03_wrong_code_then_right_code_works_and_the_budget_is_enforced(self):
        phone = new_phone()
        s, out, h, verifier = request(phone)
        sms_code(phone)
        for _ in range(2):
            s, res, _ = post("verify", {"txn": out["txn"], "code": "000000"})
            self.assertEqual((s, res["error"]), (401, "invalid"))
        s, res, _ = post("verify", {"txn": out["txn"], "code": sms_code(phone)})
        self.assertEqual(s, 200, "wrong guesses keep the attempt alive")
        s, res2, _ = post("verify", {"txn": out["txn"], "code": sms_code(phone)})
        self.assertEqual((s, res2["error"]), (410, "expired"), "a finished attempt cannot be replayed")

    def test_04_attempt_limit_kills_the_code(self):
        phone = new_phone()
        s, out, h, verifier = request(phone)
        right = sms_code(phone)
        results = [post("verify", {"txn": out["txn"], "code": "000000" if right != "000000" else "000001"}) for _ in range(5)]
        self.assertEqual([r[0] for r in results[:4]], [401] * 4)
        self.assertEqual((results[4][0], results[4][1]["error"]), (429, "too_many_attempts"))
        s, res, _ = post("verify", {"txn": out["txn"], "code": right})
        self.assertEqual(s, 410, "even the right code is dead after the limit")

    def test_05_code_is_single_use_and_expires(self):
        phone = new_phone()
        s, out, h, verifier = request(phone)
        code = sms_code(phone)
        s, res, _ = post("verify", {"txn": out["txn"], "code": code})
        self.assertEqual(s, 200)
        s, res, _ = post("verify", {"txn": out["txn"], "code": code})
        self.assertEqual(s, 410)
        phone2 = new_phone()
        s, out2, _, _ = request(phone2)
        code2 = sms_code(phone2)
        time.sleep(32)   # LOCAL code lifetime is 30 s
        s, res, _ = post("verify", {"txn": out2["txn"], "code": code2})
        self.assertEqual((s, res["error"]), (410, "expired"))

    def test_06_resend_cooldown_and_per_phone_limit(self):
        phone = new_phone()
        s, first, _, _ = request(phone)
        self.assertEqual(s, 200)
        s, again, _, _ = request(phone)
        self.assertEqual((s, again.get("notice")), (200, "cooldown"), "the answer shape stays the same during the cooldown")
        for _ in range(5):
            time.sleep(2.3)
            s, out, _, _ = request(phone)
        self.assertEqual((s, out.get("error")), (429, "rate_limited"), "5 SMS per phone per hour")

    def test_07_a_handle_cannot_be_used_with_another_number_or_client(self):
        a, b = new_phone(), new_phone()
        s, out_a, _, _ = request(a)
        s, out_b, _, _ = request(b)
        code_b = sms_code(b)
        s, res, _ = post("verify", {"txn": out_a["txn"], "code": code_b})
        self.assertEqual(s, 401, "the code of another number must not complete this attempt")
        s, res, _ = post("verify", {"txn": "A" * 43, "code": code_b})
        self.assertEqual(s, 410)
        s, res, _ = post("verify", {"txn": "short", "code": code_b})
        self.assertEqual(s, 410)

    def test_08_pkce_binds_the_code_to_the_app(self):
        res, verifier, _ = self.sign_in(new_phone())
        self.assertEqual(token("zangar-client", res["code"], "x" * 50, REDIRECT)[0], 400, "another verifier must fail")
        res2, verifier2, _ = self.sign_in(new_phone())
        self.assertEqual(token("zangar-client", res2["code"], verifier2, "zangar-dev://callback")[0], 400, "another redirect_uri must fail")

    def test_09_other_clients_and_bad_input_are_refused(self):
        phone = new_phone()
        for client, redir in (("zangar-control", "zangar-control://callback"), ("nope", REDIRECT)):
            s, out, _, _ = request(phone, client=client, redirect=redir)
            self.assertEqual(s, 404, f"{client}: the endpoint must not exist for it (control only in the DEV exception)")
        self.assertEqual(request(phone, redirect="https://evil.example/cb")[0], 400)
        self.assertEqual(request(phone, challenge="short")[0], 400)
        self.assertEqual(request("12ab")[0], 400)
        self.assertEqual(request(phone, state="x" * 300)[0], 400)
        self.assertEqual(post("request", {})[0], 404)
        self.assertFalse(kc.users_by_phone(phone), "refused requests must not create accounts")

    def test_10_disabled_user_gets_no_code(self):
        u = create_user("natoff", roles=("consumer",))
        self.users.append(u)
        self.assertEqual(adm("PUT", f"/users/{u['id']}", {"enabled": False})[0], 204)
        s, out, _, _ = request(u["phone"])
        self.assertEqual(s, 200, "same answer as for any number")
        s, res, _ = post("verify", {"txn": out["txn"], "code": "000000"})
        self.assertEqual(s, 401)
        self.assertNotIn("code", res)

    def test_11_pending_required_action_means_use_browser(self):
        u = create_user("natra", roles=("consumer",))
        self.users.append(u)
        self.assertEqual(adm("PUT", f"/users/{u['id']}", {"requiredActions": ["CONFIGURE_TOTP"]})[0], 204)
        s, out, _, _ = request(u["phone"])
        code = sms_code(u["phone"])
        s, res, h = post("verify", {"txn": out["txn"], "code": code})
        self.assertEqual((s, res["error"]), (409, "use_browser"))
        self.assertNotIn("Set-Cookie", h)

    def test_12_refresh_rotation_and_logout_are_the_standard_ones(self):
        res, verifier, _ = self.sign_in(new_phone())
        t = json.loads(token("zangar-client", res["code"], verifier, REDIRECT)[1])
        s, b, _ = refresh("zangar-client", t["refresh_token"])
        self.assertEqual(s, 200)
        t2 = json.loads(b)
        self.assertNotEqual(t2["refresh_token"], t["refresh_token"])
        self.assertEqual(refresh("zangar-client", t["refresh_token"])[0], 400, "reuse is refused")
        res, verifier, _ = self.sign_in(new_phone())
        t3 = json.loads(token("zangar-client", res["code"], verifier, REDIRECT)[1])
        s, b, _ = http("POST", f"{BASE}/protocol/openid-connect/logout", {"client_id": "zangar-client", "refresh_token": t3["refresh_token"]}, form=True)
        self.assertIn(s, (200, 204))
        self.assertEqual(refresh("zangar-client", t3["refresh_token"])[0], 400)

    def test_13_audit_events_carry_no_number_and_no_code(self):
        phone = new_phone()
        s, out, _, _ = request(phone)
        code = sms_code(phone)
        post("verify", {"txn": out["txn"], "code": code})
        s, evs = adm("GET", "/events?max=200")
        text = json.dumps(evs)
        self.assertNotIn(phone, text)
        self.assertTrue(any((e.get("details") or {}).get("zangar_audit", "").startswith("native_otp_") for e in evs), "native audit events must exist")
        self.assertTrue(any((e.get("details") or {}).get("zangar_native") == "otp" for e in evs), "LOGIN event must be marked native")



    def test_14_business_and_pro_native_sign_in_needs_the_role_and_never_creates_accounts(self):
        for client, role in (("zangar-business", "business"), ("zangar-pro", "pro")):
            redir = kc.REDIRECT[client]
            holder = create_user("nat" + role, roles=(role,))
            consumer = create_user("natcons", roles=("consumer",))
            self.users += [holder, consumer]
            # a holder of the role gets a standard code that exchanges for a token carrying the role
            s, out, _, verifier = request(holder["phone"], client=client, redirect=redir)
            self.assertEqual(s, 200, out)
            s, res, h = post("verify", {"txn": out["txn"], "code": fresh_code(holder["phone"])})
            self.assertEqual(s, 200, res)
            self.assertNotIn("Set-Cookie", h)
            s, b, _ = token(client, res["code"], verifier, redir)
            self.assertEqual(s, 200, b)
            self.assertIn(role, verify(json.loads(b)["access_token"])["roles"])
            # an account without the role is refused exactly like a wrong code (no account oracle)
            s, out, _, _ = request(consumer["phone"], client=client, redirect=redir)
            self.assertEqual(s, 200, out)
            s, res, _ = post("verify", {"txn": out["txn"], "code": fresh_code(consumer["phone"])})
            self.assertEqual(s, 401, res)
            self.assertNotIn("code", res)
            # an unknown number never registers an account on these clients
            stranger = new_phone()
            s, out, _, _ = request(stranger, client=client, redirect=redir)
            self.assertEqual(s, 200, out)
            self.assertFalse(kc.users_by_phone(stranger), "no account may be created for an unknown number")

    def test_14_the_sms_language_follows_ui_locales_then_accept_language_then_the_realm_default(self):
        for extra, headers, expected in ((dict(ui_locales="kk"), {"Accept-Language": "en"}, "ешкімге айтпаңыз"),
                                         ({}, {"Accept-Language": "en-US,en;q=0.9"}, "Do not share this code"),
                                         (dict(ui_locales="fr"), {}, "Никому его не сообщайте"),
                                         (dict(ui_locales="ru-KZ"), {"Accept-Language": "en"}, "Никому его не сообщайте")):
            phone = new_phone()
            _verifier, ch = pkce()
            s, out, _ = http("POST", f"{NATIVE}/request",
                             {"client_id": "zangar-client", "redirect_uri": REDIRECT, "phone": phone, "code_challenge": ch,
                              "state": "st", "nonce": "no", "scope": "openid", **extra}, headers)
            self.assertEqual(s, 200, out)
            self.assertIn(expected, sms_text(phone), (extra, headers))

if __name__ == "__main__":
    unittest.main()
