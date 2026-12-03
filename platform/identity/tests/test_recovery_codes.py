"""Native Keycloak recovery authentication codes as a SECOND factor for control (operators): set up through the native required action,
single use, never a replacement for the password, never accepted without it. Real stack, browser flow driven over HTTP."""
import html, json, re, time, unittest
import kc
from kc import adm, create_user, delete_user, form_action, http, login, new_session, pkce, auth_url, totp

RA = "CONFIGURE_RECOVERY_AUTHN_CODES"


def pw_step(op, user, client="zangar-control"):
    verifier, challenge = pkce()
    s, page, _ = http("GET", auth_url(client, challenge, extra={"ui_locales": "en", "kc_locale": "en"}), opener=op)
    action = form_action(page, 'name="username"')
    assert action, f"no login form: {s} {page[:200]}"
    s, body, h = http("POST", action, {"username": user["username"], "password": user["password"]}, opener=op, form=True)
    return verifier, s, body, h


def hidden(page, name):
    m = re.search(r'name="%s"[^>]*value="([^"]*)"|value="([^"]*)"[^>]*name="%s"' % (name, name), page)
    assert m, f"hidden field {name} missing"
    return html.unescape(m.group(1) if m.group(1) is not None else m.group(2))


def setup_codes(user):
    """Sign in (password + TOTP) with the native required action pending; returns the generated codes."""
    op = new_session()
    _v, s, body, _h = pw_step(op, user)
    action = form_action(body, 'name="otp"')
    assert action, "otp form expected"
    s, body, h = http("POST", action, {"otp": totp(kc.OTP_SECRET)}, opener=op, form=True)
    for _ in range(4):   # the pending required action is reached through a redirect
        if s != 302 or h.get("Location", "").startswith("zangar-control://"):
            break
        s, body, h = http("GET", h["Location"], opener=op)
    assert "kc-recovery-codes-list" in body, f"recovery code page expected: {s} loc={h.get('Location', '')[:200]} {body[:300]}"
    codes = re.findall(r"<li>\s*(?:<span>[^<]*</span>)?\s*([A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4})", body)
    assert len(codes) >= 8, codes
    action = form_action(body, "generatedRecoveryAuthnCodes")
    data = {"generatedRecoveryAuthnCodes": hidden(body, "generatedRecoveryAuthnCodes"), "generatedAt": hidden(body, "generatedAt"),
            "userLabel": hidden(body, "userLabel"), "kcRecoveryCodesConfirmationCheck": "on"}
    s, _b, h = http("POST", action, data, opener=op, form=True)
    assert s in (302, 303, 200), s
    return [c for c in codes]


def login_with_recovery(user, code):
    """password -> (OTP page) -> 'try another way' -> recovery code. Returns (status, location_or_text)."""
    op = new_session()
    verifier, s, body, h = pw_step(op, user)
    if 'name="recoveryCodeInput"' not in body:
        action = form_action(body, "tryAnotherWay") or form_action(body, 'name="otp"')
        s, body, h = http("POST", action, {"tryAnotherWay": "on"}, opener=op, form=True)
        m = re.search(r'name="authenticationExecution"[^>]*value="([^"]+)"[^<]*(?:<[^>]+>\s*){0,6}[^<]*recovery', body, re.I | re.S) \
            or re.search(r'value="([^"]+)"[^>]*name="authenticationExecution"(?:[^<]|<(?!/form))*?recovery', body, re.I | re.S)
        seen = re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", " ", body[body.find("<form"):][:3000])))[:700]
        assert m, "recovery option not offered: " + seen
        action = form_action(body, "authenticationExecution")
        s, body, h = http("POST", action, {"authenticationExecution": m.group(1)}, opener=op, form=True)
    action = form_action(body, 'name="recoveryCodeInput"')
    assert action, f"recovery form expected: {body[:300]}"
    s, body, h = http("POST", action, {"recoveryCodeInput": code}, opener=op, form=True)
    loc = h.get("Location", "")
    return s, loc, body


class RecoveryCodes(unittest.TestCase):
    def setUp(self):
        s, ra = adm("GET", f"/authentication/required-actions/{RA}")
        self.assertEqual(200, s, "native recovery-code required action must exist in the realm")
        self.assertTrue(ra["enabled"], "required action must be enabled by realm configuration")
        self.u = create_user("rc", ["control"], otp_secret=kc.OTP_SECRET)
        self.addCleanup(delete_user, self.u)
        self.assertEqual(204, adm("PUT", f"/users/{self.u['id']}", {"requiredActions": [RA]})[0])
        self.codes = setup_codes(self.u)

    def test_recovery_code_signs_in_once_and_only_once(self):
        s, loc, body = login_with_recovery(self.u, self.codes[0])
        self.assertTrue(loc.startswith("zangar-control://callback") and "code=" in loc, f"first use must succeed: {s} {body[:200]}")
        s, loc, body = login_with_recovery(self.u, self.codes[0])
        self.assertFalse("code=" in loc, "a used recovery code must be rejected")

    def test_wrong_code_is_rejected(self):
        s, loc, body = login_with_recovery(self.u, "AAAA-BBBB-CCCC")
        self.assertFalse("code=" in loc)

    def test_recovery_code_without_password_gives_nothing(self):
        op = new_session()
        _v, challenge = pkce()
        s, page, _ = http("GET", auth_url("zangar-control", challenge), opener=op)
        self.assertIsNone(form_action(page, 'name="recoveryCodeInput"'), "the recovery form is never offered before the password")
        self.assertIsNotNone(form_action(page, 'name="username"'))

    def test_stored_credential_never_holds_clear_codes(self):
        s, creds = adm("GET", f"/users/{self.u['id']}/credentials")
        dump = json.dumps(creds)
        for c in self.codes:
            self.assertNotIn(c, dump)
            self.assertNotIn(c.replace("-", ""), dump)


if __name__ == "__main__":
    unittest.main()
