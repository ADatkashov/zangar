"""The stock Account Console clients ignore the per-client browser flows (they use the realm default flow), so until a ZANGAR
account experience with its own flow binding exists they are DISABLED in realm-as-code. Proves that neither the console nor the
account REST API is reachable, even for a control user holding a valid password and authenticator code."""
import json, unittest
import kc
from kc import adm, create_user, delete_user, http


class AccountConsoleDisabled(unittest.TestCase):
    def test_builtin_clients_are_disabled(self):
        for cid in ("account-console", "account"):
            s, b = adm("GET", f"/clients?clientId={cid}")
            self.assertEqual(200, s)
            self.assertEqual(1, len(b), cid)
            self.assertFalse(b[0]["enabled"], f"{cid} must stay disabled until it has its own reviewed flow")

    def test_console_authorization_request_is_refused(self):
        _, challenge = kc.pkce()
        url = kc.auth_url("account-console", challenge, redirect=f"{kc.BASE}/account/")
        s, body, _ = http("GET", url)
        self.assertNotIn('name="password"', str(body))
        self.assertNotIn('name="username"', str(body))
        self.assertGreaterEqual(s, 300 if s == 302 else 400, "a disabled client is an error, never a login page")

    def test_account_rest_api_needs_a_token_even_with_a_valid_session(self):
        u = create_user("acct", ["control"], otp_secret=kc.OTP_SECRET)
        self.addCleanup(delete_user, u)
        r = kc.login("zangar-control", u, otp=kc.totp(kc.OTP_SECRET))
        self.assertTrue(r.code)
        s, b, _ = kc.token("zangar-control", r.code, r.verifier)
        access = json.loads(b)["access_token"]
        # a control API token carries the wrong audience for the account service and the account client is disabled
        s, _, _ = http("GET", f"{kc.BASE}/account", headers={"Authorization": "Bearer " + access, "Accept": "application/json"})
        self.assertIn(s, (401, 403, 404))


if __name__ == "__main__":
    unittest.main()
