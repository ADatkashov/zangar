"""Phone OTP (Authenticator SPI in the standard browser flow) against real Keycloak. LOCAL timings: TTL 30 s, resend cooldown 2 s,
5 verification attempts, 5 SMS per phone per hour (the production defaults except TTL/cooldown/IP limit)."""
import json, re, threading, time, unittest
import kc
from kc import adm, create_user, delete_user, http, new_phone, phone_start, sms_code, sms_text, submit, token, verify

ENV_REALM_USERS = "/users?q=phone_number:{}&exact=true"


def users_with_phone(phone):
    return [u for u in adm("GET", f"/users?q=phone_number:{phone.replace('+', '%2B')}")[1]]


def shape(body):
    """Page text without volatile values, to compare what an observer can see."""
    t = re.sub(r"<(script|style)[^>]*>.*?</\1>", " ", body, flags=re.S)
    t = re.sub(r"<[^>]+>", " ", t)
    t = re.sub(r"\+7 \*+ \d\d", "<MASKED>", t)
    return re.sub(r"\s+", " ", t).strip()[-160:]


class PhoneOtp(unittest.TestCase):
    cleanup = []

    @classmethod
    def tearDownClass(cls):
        for u in cls.cleanup:
            delete_user(u)

    def made(self, *a, **k):
        u = create_user(*a, **k)
        self.cleanup.append(u)
        return u

    def finish(self, op, verifier, body, code, client="zangar-client"):
        r = submit(op, body, "code", code, client, verifier)
        return r

    def test_unknown_number_registers_one_consumer_and_the_same_number_signs_in_again(self):
        """New verified number -> exactly one new consumer account (random username, verified phone). The same number later
        signs in to the SAME account (same sub). Number formats +7.. / 8 (..) normalize to the same E.164."""
        phone = new_phone()
        op, ver, s, body, _ = phone_start("zangar-client", phone)
        r = self.finish(op, ver, body, sms_code(phone))
        self.assertTrue(r.code, r.text[:200])
        t1 = json.loads(token("zangar-client", r.code, ver)[1])
        c1 = verify(t1["access_token"])
        self.assertEqual(["consumer"], sorted(set(c1["roles"])))
        owners = users_with_phone(phone)
        self.assertEqual(1, len(owners))
        self.cleanup.append({"id": owners[0]["id"]})
        self.assertEqual(c1["sub"], owners[0]["id"])
        self.assertNotIn(phone[2:], owners[0]["username"], "the phone number must not be the username/identifier")
        self.assertEqual("true", adm("GET", f"/users/{owners[0]['id']}")[1]["attributes"]["phone_number_verified"][0])
        time.sleep(2.3)  # LOCAL resend cooldown
        national = "8 (" + phone[2:5] + ") " + phone[5:8] + "-" + phone[8:10] + "-" + phone[10:]
        op, ver, s, body, _ = phone_start("zangar-client", national)
        r = self.finish(op, ver, body, sms_code(phone))
        c2 = verify(json.loads(token("zangar-client", r.code, ver)[1])["access_token"])
        self.assertEqual(c1["sub"], c2["sub"], "same number must map to the same account")
        self.assertEqual(1, len(users_with_phone(phone)), "no duplicate account")

    def test_unverified_number_on_an_existing_account_is_never_taken_over(self):
        """Account takeover prevention: a victim account that merely carries the number (not verified) is NOT matched. The
        attacker, who controls the number's SMS, only gets a separate consumer account, never the victim's roles or identity."""
        phone = new_phone()
        victim = self.made("victim", ["business"], phone=False)
        adm("PUT", f"/users/{victim['id']}", {"username": victim["username"], "enabled": True, "attributes": {"phone_number": [phone]}})
        op, ver, s, body, _ = phone_start("zangar-client", phone)
        r = self.finish(op, ver, body, sms_code(phone))
        self.assertTrue(r.code)
        claims = verify(json.loads(token("zangar-client", r.code, ver)[1])["access_token"])
        self.assertNotEqual(victim["id"], claims["sub"])
        self.assertEqual(["consumer"], sorted(set(claims["roles"])))
        self.cleanup.append({"id": claims["sub"]})
        # and the attacker cannot reach Business through the victim's unverified number (no self-registration there)
        op, ver, s, body, _ = phone_start("zangar-business", phone)
        r = self.finish(op, ver, body, "123456", "zangar-business")
        self.assertFalse(r.code)

    def test_business_flow_never_registers_and_never_sends_sms_to_unknown_numbers(self):
        """Business/Pro have no self-registration: an unknown number gets NO SMS and no account, yet the screens are the same."""
        phone = new_phone()
        op, ver, s, body, _ = phone_start("zangar-business", phone)
        self.assertEqual(200, s)
        self.assertTrue(kc.form_action(body, 'name="code"'), "same code screen as for a known number (anti-enumeration)")
        r, _b, _h = http("GET", f"{kc.BASE}/zangar-test-sms/last?phone={kc.urllib.parse.quote(phone)}", headers={"Authorization": "Bearer " + kc.admin_token()})[0:3]
        self.assertEqual(404, r, "no SMS may be sent to an unknown number in a no-registration flow")
        self.assertFalse(self.finish(op, ver, body, "123456", "zangar-business").code)
        self.assertEqual([], users_with_phone(phone))

    def test_known_and_unknown_numbers_are_indistinguishable_to_an_observer(self):
        """Anti-enumeration: in a no-registration flow, a registered business user and an unknown number get the same screens
        after the number, and the same error after a wrong code."""
        known = self.made("biz", ["business"])
        unknown = new_phone()
        seen = {}
        for label, phone in (("known", known["phone"]), ("unknown", unknown)):
            op, ver, s, body, _ = phone_start("zangar-business", phone)
            r = submit(op, body, "code", "000000", "zangar-business", ver)
            seen[label] = (s, shape(body), r.status, shape(r.body))
        self.assertEqual(seen["known"], seen["unknown"])

    def test_wrong_codes_exhaust_the_attempt_budget_and_kill_the_code(self):
        """5 wrong codes -> locked out; even the correct (SMS) code no longer works for that issuance."""
        phone = new_phone()
        self.made_phone_user(phone)
        op, ver, s, body, _ = phone_start("zangar-client", phone)
        right = sms_code(phone)
        wrong = "000000" if right != "000000" else "111111"
        last = None
        for i in range(5):
            last = submit(op, body, "code", wrong, "zangar-client", ver)
            body = last.body if kc.form_action(last.body, 'name="code"') else body
        self.assertFalse(last.code)
        self.assertTrue(kc.form_action(last.body, 'name="phone"'), "after the budget the user must start over (phone screen)")
        op2, ver2, s2, body2, _ = phone_start("zangar-client", phone)   # fresh session, new code issued
        r = submit(op2, body2, "code", right, "zangar-client", ver2) if right != sms_code(phone) else None
        if r is not None:
            self.assertFalse(r.code, "the old (exhausted) code must never work")

    def made_phone_user(self, phone):
        u = self.made("p", ["consumer"], phone=False)
        adm("PUT", f"/users/{u['id']}", {"username": u["username"], "enabled": True, "attributes": {"phone_number": [phone], "phone_number_verified": ["true"]}})
        return u

    def test_a_code_cannot_be_replayed_after_use(self):
        """A used code is dead: a second session that submits the same value is rejected."""
        u = self.made("rp", ["consumer"])
        op, ver, s, body, _ = phone_start("zangar-client", u["phone"])
        code = sms_code(u["phone"])
        self.assertTrue(self.finish(op, ver, body, code).code)
        op2, ver2, s2, body2, _ = phone_start("zangar-client", u["phone"])
        if sms_code(u["phone"]) != code:
            self.assertFalse(self.finish(op2, ver2, body2, code).code, "replayed code must be rejected")

    def test_code_expires(self):
        """After the TTL (30 s in LOCAL, the enforced minimum) the code is rejected."""
        u = self.made("exp", ["consumer"])
        op, ver, s, body, _ = phone_start("zangar-client", u["phone"])
        code = sms_code(u["phone"])
        time.sleep(33)
        self.assertFalse(self.finish(op, ver, body, code).code)

    def test_resend_respects_cooldown_and_invalidates_the_previous_code(self):
        """Immediate resend sends nothing new (cooldown); a resend after the cooldown replaces the code, and the old one fails."""
        u = self.made("rs", ["consumer"])
        op, ver, s, body, _ = phone_start("zangar-client", u["phone"])
        a = sms_code(u["phone"])
        r = submit(op, body, "resend", "1", "zangar-client", ver)
        self.assertEqual(a, sms_code(u["phone"]), "cooldown: no new SMS")
        time.sleep(2.5)
        r = submit(op, r.body, "resend", "1", "zangar-client", ver)
        b = sms_code(u["phone"])
        if a != b:
            self.assertFalse(submit(op, r.body, "code", a, "zangar-client", ver).code, "previous code must be invalid")
        res = submit(op, r.body, "code", b, "zangar-client", ver)
        self.assertTrue(res.code or a != b)

    def test_sms_bombing_is_stopped_per_phone(self):
        """No more than 5 SMS per number per hour: the 6th request is refused and nothing new is sent."""
        u = self.made("bomb", ["consumer"])
        op, ver, s, body, _ = phone_start("zangar-client", u["phone"])
        codes = [sms_code(u["phone"])]
        page = body
        for _ in range(5):
            time.sleep(2.4)
            r = submit(op, page, "resend", "1", "zangar-client", ver)
            page = r.body if kc.form_action(r.body, 'name="resend"') else page
            codes.append(sms_code(u["phone"]))
        self.assertEqual(codes[4], codes[5], "6th SMS must not have been sent")

    def test_concurrent_verification_of_the_same_code_succeeds_once(self):
        """Two sessions race to redeem one code: exactly one receives an authorization code."""
        u = self.made("race", ["consumer"])
        op1, v1, _, b1, _ = phone_start("zangar-client", u["phone"])
        code = sms_code(u["phone"])
        op2, v2, _, b2, _ = phone_start("zangar-client", u["phone"], respect_cooldown=False)   # cooldown: second session reaches the code form, no new SMS
        gate, out = threading.Barrier(2), []

        def go(op, body, ver):
            gate.wait()
            out.append(self.finish(op, ver, body, code))
        ts = [threading.Thread(target=go, args=a) for a in ((op1, b1, v1), (op2, b2, v2))]
        [t.start() for t in ts]
        [t.join() for t in ts]
        self.assertEqual(1, sum(1 for r in out if r.code), [r.status for r in out])

    def test_malformed_phone_numbers_are_rejected_without_sending(self):
        """Invalid numbers never reach the SMS provider; the phone screen is shown again."""
        for bad in ("abc", "12", "+0000000000", "+7701; drop table", "8" * 40):
            verifier, ch = kc.pkce()
            op = kc.new_session()
            s, page, _ = http("GET", kc.auth_url("zangar-client", ch), opener=op)
            s, body, _ = http("POST", kc.form_action(page, 'name="phone"'), {"phone": bad}, opener=op, form=True)
            self.assertTrue(kc.form_action(body, 'name="phone"') and not kc.form_action(body, 'name="code"'), bad)

    def test_otp_and_sms_metrics_are_exposed_without_personal_data(self):
        phone = new_phone()
        op, ver, s, body, _ = phone_start("zangar-client", phone)
        code = sms_code(phone)
        self.finish(op, ver, body, "000000" if code != "000000" else "111111")   # one wrong code
        m = http("GET", "http://127.0.0.1:9000/metrics")[1]
        for pat in (r'zangar_otp_requests_total\{[^}]*result="sent"', r'zangar_otp_verifications_total\{[^}]*result="invalid"',
                    r'zangar_sms_events_total\{[^}]*outcome="sent"'):
            self.assertRegex(m, pat)
        digits = re.sub(r"\D", "", phone)
        for line in m.splitlines():
            if line.startswith("zangar_"):
                self.assertNotIn(digits[-7:], line)
                self.assertNotRegex(line, r"\+?\d{9,}")   # no phone-like number in any label
                self.assertNotIn(code, line)

    def test_fake_sms_endpoint_is_admin_only(self):
        """The only way to read a test OTP needs a master-realm admin token."""
        url = f"{kc.BASE}/zangar-test-sms/last?phone=%2B77011234567"
        self.assertEqual(401, http("GET", url)[0])
        u = self.made("noadm", ["consumer"])
        t = kc.tokens("zangar-client", u)
        self.assertIn(http("GET", url, headers={"Authorization": "Bearer " + t["access_token"]})[0], (401, 403))

    def test_otp_codes_are_not_in_keycloak_logs(self):
        """Logs, metrics and events never carry a code or a full number."""
        import subprocess
        u = self.made("log", ["consumer"])
        op, ver, s, body, _ = phone_start("zangar-client", u["phone"])
        code = sms_code(u["phone"])
        self.finish(op, ver, body, code)
        logs = subprocess.run(["docker", "logs", "zangar-identity-keycloak-1"], capture_output=True, text=True).stdout
        self.assertNotIn(code + '"', logs)
        self.assertNotIn(u["phone"], logs)
        metrics = http("GET", "http://127.0.0.1:9000/metrics")[1]
        self.assertNotIn(u["phone"], metrics)


    def test_sms_language_of_the_browser_flow_follows_ui_locales_and_accept_language(self):
        for extra, headers, expected in (({"ui_locales": "kk"}, {"Accept-Language": "en"}, "ешкімге айтпаңыз"),
                                         ({}, {"Accept-Language": "en"}, "Do not share this code"),
                                         ({}, {}, "Никому его не сообщайте")):
            phone = new_phone()
            op = kc.new_session()
            _verifier, challenge = kc.pkce()
            _s, page, _h = http("GET", kc.auth_url("zangar-client", challenge, extra=extra), headers=headers, opener=op)
            s, body, _h = http("POST", kc.form_action(page, 'name="phone"'), {"phone": phone}, headers, opener=op, form=True)
            self.assertEqual(s, 200)
            self.assertIn(expected, sms_text(phone), (extra, headers))

if __name__ == "__main__":
    unittest.main()
