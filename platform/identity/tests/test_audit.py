"""Audit trail through Keycloak's own event store: OTP request / verification outcomes are recorded with a keyed pseudonymous phone
reference, and NO phone number, OTP code, token or password ever appears in the stored events."""
import json, time, unittest
import kc
from kc import adm, new_phone, phone_start, sms_code, submit


def audit_events(what):
    s, b = adm("GET", "/events?type=CUSTOM_REQUIRED_ACTION&max=200")
    assert s == 200, s
    return [e for e in b if (e.get("details") or {}).get("zangar_audit") == what], b


class AuditEvents(unittest.TestCase):
    @classmethod
    def tearDownClass(cls):
        kc.cleanup_issued_users()

    def test_otp_request_and_verification_are_audited_without_secrets(self):
        phone = new_phone()
        before_req = len(audit_events("otp_requested")[0])
        before_bad = len(audit_events("otp_verify_invalid")[0])
        op, ver, _s, body, _ = phone_start("zangar-client", phone)
        code = sms_code(phone)
        wrong = "000000" if code != "000000" else "111111"
        submit(op, body, "code", wrong, "zangar-client", ver)
        time.sleep(1)
        req, everything = audit_events("otp_requested")
        bad, _ = audit_events("otp_verify_invalid")
        self.assertEqual(before_req + 1, len(req), "one OTP request -> one audit event")
        self.assertEqual(before_bad + 1, len(bad), "one wrong code -> one audit event")
        ref = req[0]["details"]["phone_ref"]
        self.assertEqual(12, len(ref))
        dump = json.dumps(everything)
        for secret in (phone, phone[2:], code, wrong if wrong not in ("000000",) else "x-none"):
            self.assertNotIn(secret, dump, "audit events must not contain the number or any OTP code")
        self.assertNotIn("access_token", dump); self.assertNotIn("refresh_token", dump); self.assertNotIn("password", dump.lower().replace("update_password", ""))

    def test_events_record_the_edge_address_not_the_client_written_one(self):
        """X-Forwarded-For is writable by the client, so sign-in events take the address from the edge's header."""
        phone, edge, forged = new_phone(), "203.0.113.41", "198.51.100.66"
        headers = {"X-Zangar-Test-Client-IP": edge, "X-Forwarded-For": forged}
        op = kc.new_session()
        verifier, challenge = kc.pkce()
        _s, page, _h = kc.http("GET", kc.auth_url("zangar-client", challenge), opener=op)
        _s, body, _h = kc.http("POST", kc.form_action(page, 'name="phone"'), {"phone": phone}, headers=headers, opener=op, form=True)
        status, _b, _h = kc.http("POST", kc.form_action(body, 'name="code"'), {"code": sms_code(phone)}, headers=headers, opener=op, form=True)
        self.assertEqual(302, status)
        time.sleep(1)
        _s, logins = adm("GET", "/events?type=LOGIN&max=1")
        self.assertEqual(edge, logins[0]["ipAddress"])
        self.assertEqual(edge, audit_events("otp_requested")[0][0]["ipAddress"])
        self.assertEqual(edge, audit_events("otp_verify_ok")[0][0]["ipAddress"])

    def test_security_relevant_event_types_are_enabled(self):
        s, realm = adm("GET", "")
        self.assertEqual(200, s)
        enabled = set(realm["enabledEventTypes"])
        for t in ("LOGIN", "LOGIN_ERROR", "LOGOUT", "CUSTOM_REQUIRED_ACTION", "UPDATE_CREDENTIAL", "REMOVE_CREDENTIAL", "REVOKE_GRANT",
                  "USER_DISABLED_BY_TEMPORARY_LOCKOUT", "RESET_PASSWORD", "IMPERSONATE", "REMOVE_TOTP", "UPDATE_TOTP"):
            self.assertIn(t, enabled, t)
        self.assertTrue(realm["eventsEnabled"]); self.assertTrue(realm["adminEventsEnabled"])
        self.assertFalse(realm.get("adminEventsDetailsEnabled"), "admin event representations may contain credentials: keep details off")


if __name__ == "__main__":
    unittest.main()
