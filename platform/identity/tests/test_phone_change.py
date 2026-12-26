"""Safe phone change (native required action ZANGAR_CHANGE_PHONE) on the real stack: proof of possession of the NEW number, no takeover of a
number owned by another account, no probing, concurrency, notification of the old number, other sessions ended, audit without secrets."""
import json, threading, time, unittest, urllib.parse
import kc
from kc import adm, create_user, delete_user, form_action, http, new_phone, new_session, pkce, auth_url, phone_flow, refresh, sms_code, token, users_by_phone

RA = "ZANGAR_CHANGE_PHONE"


def follow(op, s, body, h, limit=5):
    for _ in range(limit):
        loc = h.get("Location", "")
        if s != 302 or loc.startswith("zangar://"):
            break
        s, body, h = http("GET", loc, opener=op)
    return s, body, h


def sign_in_with_pending_change(user, client="zangar-client"):
    """Phone OTP sign-in of `user` (required action pending) -> the page asking for the NEW number."""
    op = new_session()
    verifier, challenge = pkce()
    s, page, _ = http("GET", auth_url(client, challenge), opener=op)
    s, body, h = phone_flow(op, page, user["phone"])
    s, body, h = follow(op, s, body, h)
    assert form_action(body, 'name="phone"'), f"new-number form expected: {s} {body[:200]}"
    return op, verifier, body


def submit_new_number(op, body, number):
    s, b, h = http("POST", form_action(body, 'name="phone"'), {"phone": number}, opener=op, form=True)
    return follow(op, s, b, h)


def last_sms(phone):
    s, b, _ = http("GET", f"{kc.BASE}/zangar-test-sms/last?phone={urllib.parse.quote(phone)}", headers={"Authorization": "Bearer " + kc.admin_token()})
    return json.loads(b)["text"] if s == 200 else None


def page_text(body, n=500):
    return kc.re.sub(r"\s+", " ", kc.html.unescape(kc.re.sub(r"<(script|style)[^>]*>.*?</\1>|<[^>]+>", " ", body, flags=kc.re.S)))[:n]


def attr(u, name):
    return (adm("GET", f"/users/{u['id']}")[1].get("attributes") or {}).get(name, [None])[0]


class PhoneChange(unittest.TestCase):
    def setUp(self):
        s, ra = adm("GET", f"/authentication/required-actions/{RA}")
        self.assertEqual(200, s, "required action must be registered by realm reconciliation")
        self.assertTrue(ra["enabled"])
        self.u = create_user("pc", ["consumer"])
        self.addCleanup(delete_user, self.u)
        self.old = self.u["phone"]
        self.assertEqual(204, adm("PUT", f"/users/{self.u['id']}", {"requiredActions": [RA]})[0])

    @classmethod
    def tearDownClass(cls):
        kc.cleanup_issued_users()

    def test_change_completes_only_with_the_code_of_the_new_number(self):
        new = new_phone()
        op, verifier, body = sign_in_with_pending_change(self.u)
        s, body, h = submit_new_number(op, body, new)
        self.assertTrue(form_action(body, 'name="code"'), "code form expected after the new number: " + page_text(body))
        self.assertEqual(self.old, attr(self.u, "phone_number"), "nothing changes before the code is verified")
        s, b, h = http("POST", form_action(body, 'name="code"'), {"code": "000000" if sms_code(new) != "000000" else "111111"}, opener=op, form=True)
        self.assertEqual(self.old, attr(self.u, "phone_number"), "a wrong code changes nothing")
        s, b, h = http("POST", form_action(b, 'name="code"'), {"code": sms_code(new)}, opener=op, form=True)
        s, b, h = follow(op, s, b, h)
        self.assertTrue(h.get("Location", "").startswith("zangar://callback") and "code=" in h["Location"], f"sign-in completes: {s} {b[:200]}")
        self.assertEqual(new, attr(self.u, "phone_number"))
        self.assertEqual("true", attr(self.u, "phone_number_verified"))
        self.assertEqual([self.u["id"]], [x["id"] for x in users_by_phone(new)])
        self.assertEqual([], [x for x in users_by_phone(self.old) if x["id"] == self.u["id"]], "the old number no longer maps to the account")

    def test_old_number_is_told_and_other_sessions_end(self):
        self.assertEqual(204, adm("PUT", f"/users/{self.u['id']}", {"requiredActions": []})[0])
        r = kc.login("zangar-client", self.u)   # the user signs in once before (this session must be ended by the change)
        self.assertTrue(r.code)
        s, b, _ = token("zangar-client", r.code, r.verifier)
        self.assertEqual(200, s)
        other_rt = json.loads(b)["refresh_token"]
        self.assertEqual(204, adm("PUT", f"/users/{self.u['id']}", {"requiredActions": [RA]})[0])   # now the change is demanded
        new = new_phone()
        op, verifier, body = sign_in_with_pending_change(self.u)
        s, body, h = submit_new_number(op, body, new)
        s, b, h = http("POST", form_action(body, 'name="code"'), {"code": sms_code(new)}, opener=op, form=True)
        s, b, h = follow(op, s, b, h)
        self.assertIn("code=", h.get("Location", ""))
        self.assertNotEqual(200, refresh("zangar-client", other_rt)[0], "sessions started before the change are ended")
        notice = last_sms(self.old) or ""
        self.assertIn("номер вашего аккаунта", notice, "the previous number is informed, in the realm default language")
        self.assertNotIn(new, notice)

    def test_number_of_another_account_cannot_be_taken_and_is_not_revealed(self):
        victim = create_user("victim", ["consumer"])
        self.addCleanup(delete_user, victim)
        op, verifier, body = sign_in_with_pending_change(self.u)
        s, body, h = submit_new_number(op, body, victim["phone"])
        self.assertTrue(form_action(body, 'name="code"'), "identical screen: nobody learns that the number is taken: " + page_text(body))
        self.assertNotIn("already", kc.html.unescape(body).lower())
        before = last_sms(victim["phone"])
        s, b, h = http("POST", form_action(body, 'name="code"'), {"code": "123456"}, opener=op, form=True)
        self.assertEqual(self.old, attr(self.u, "phone_number"))
        self.assertEqual(victim["phone"], attr(victim, "phone_number"))
        self.assertEqual(before, last_sms(victim["phone"]), "no SMS is sent for a number the account does not own")

    def test_invalid_number_is_rejected_without_state(self):
        op, verifier, body = sign_in_with_pending_change(self.u)
        s, body, h = submit_new_number(op, body, "not-a-number")
        self.assertTrue(form_action(body, 'name="phone"'))
        self.assertEqual(self.old, attr(self.u, "phone_number"))

    def test_two_accounts_cannot_both_end_up_with_the_same_new_number(self):
        other = create_user("pc2", ["consumer"])
        self.addCleanup(delete_user, other)
        self.assertEqual(204, adm("PUT", f"/users/{other['id']}", {"requiredActions": [RA]})[0])
        new = new_phone()
        flows = [(self.u, sign_in_with_pending_change(self.u)), (other, sign_in_with_pending_change(other))]
        # the first account to request the number gets the SMS; the second request is a decoy only when the number is already owned,
        # so both may reach the code form: the SECOND completion must be refused.
        outs = []
        def run(user, flow):
            op, verifier, body = flow
            s, b, h = submit_new_number(op, body, new)
            action = form_action(b, 'name="code"')
            if not action:
                outs.append("nocode"); return
            try:
                code = sms_code(new)
            except AssertionError:
                outs.append("nosms"); return
            s, b, h = http("POST", action, {"code": code}, opener=op, form=True)
            s, b, h = follow(op, s, b, h)
            outs.append("done" if "code=" in h.get("Location", "") else "refused")
        th = [threading.Thread(target=run, args=a) for a in flows]
        [t.start() for t in th]; [t.join() for t in th]
        owners = users_by_phone(new)
        self.assertLessEqual(len(owners), 1, f"never two accounts with one verified number: {outs}")

    def test_audit_events_exist_and_hold_no_number_or_code(self):
        new = new_phone()
        op, verifier, body = sign_in_with_pending_change(self.u)
        s, body, h = submit_new_number(op, body, new)
        code = sms_code(new)
        s, b, h = http("POST", form_action(body, 'name="code"'), {"code": code}, opener=op, form=True)
        time.sleep(1)
        s, events = adm("GET", "/events?type=CUSTOM_REQUIRED_ACTION&max=300")
        whats = {(e.get("details") or {}).get("zangar_audit") for e in events}
        self.assertIn("phone_change_requested", whats)
        self.assertIn("phone_change_completed", whats)
        dump = json.dumps(events)
        for secret in (new, new.lstrip("+"), self.old, code):
            self.assertNotIn(secret, dump)


if __name__ == "__main__":
    unittest.main()
