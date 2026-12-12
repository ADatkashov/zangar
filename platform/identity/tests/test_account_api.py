"""User-scoped account API (lane D Phase 1) on the real stack: own sessions list/revoke and
passkey metadata through /realms/{realm}/zangar-account/*, authenticated by the caller's own
Bearer token. Proves cross-user sessions are indistinguishable from missing ones (404),
unauthenticated calls are 401, and no secrets/personal data leak in responses."""
import json, time, unittest
import kc
from kc import create_user, delete_user, login, refresh, totp


def signins(user):
    """Two independent sign-ins (TOTP windows t and t+30) -> [(access, refresh, sid), ...]."""
    out = []
    for step in (0, 30):
        r = login("zangar-control", user, otp=totp(kc.OTP_SECRET, at=time.time() + step))
        assert r.code, f"sign-in failed {r.status} {r.text[:120]}"
        s, b, _ = kc.token("zangar-control", r.code, r.verifier)
        assert s == 200, b[:120]
        body = json.loads(b)
        sid = kc.jwt.decode(body["access_token"], options={"verify_signature": False})["sid"]
        out.append((body["access_token"], body["refresh_token"], sid))
    return out


def account(method, path, token=None):
    headers = {"Authorization": f"Bearer {token}"} if token else None
    s, b, _ = kc.http(method, f"{kc.BASE}/zangar-account{path}", headers=headers)
    try:
        return s, json.loads(b) if b else None
    except (ValueError, TypeError):
        return s, None


class AccountApi(unittest.TestCase):
    def setUp(self):
        self.u = create_user("acctapi", ["control"], otp_secret=kc.OTP_SECRET)
        self.addCleanup(delete_user, self.u)

    def test_unauthenticated_is_401(self):
        s, _ = account("GET", "/sessions")
        self.assertEqual(401, s)

    def test_list_own_sessions_and_passkeys_without_secrets(self):
        (at_a, _, sid_a), _ = signins(self.u)
        s, listed = account("GET", "/sessions", at_a)
        self.assertEqual(200, s)
        self.assertEqual(1, len(listed))
        self.assertEqual(sid_a, listed[0]["id"])
        self.assertTrue(listed[0]["current"])
        self.assertIn("zangar-control", listed[0]["clients"])
        dump = json.dumps(listed)
        self.assertNotIn(self.u["password"], dump)
        self.assertNotIn("refresh_token", dump)
        s, passkeys = account("GET", "/passkeys", at_a)
        self.assertEqual(200, s)
        self.assertEqual([], passkeys)  # password+TOTP user has no WebAuthn credentials

    def test_delete_other_own_session_only(self):
        (at_a, rt_a, sid_a), (_, rt_b, sid_b) = signins(self.u)
        s, _ = account("DELETE", f"/sessions/{sid_b}", at_a)
        self.assertEqual(204, s)
        self.assertNotEqual(200, refresh("zangar-control", rt_b)[0], "ended session must not refresh")
        self.assertEqual(200, refresh("zangar-control", rt_a)[0], "current session stays valid")
        s, listed = account("GET", "/sessions", at_a)
        self.assertEqual([sid_a], [x["id"] for x in listed])

    def test_revoke_others_keeps_current(self):
        (at_a, rt_a, sid_a), (_, rt_b, sid_b) = signins(self.u)
        s, body = account("POST", "/sessions/revoke-others", at_a)
        self.assertEqual(200, s)
        self.assertEqual(1, body["revoked"])
        self.assertNotEqual(200, refresh("zangar-control", rt_b)[0])
        self.assertEqual(200, refresh("zangar-control", rt_a)[0])

    def test_other_users_session_is_404(self):
        other = create_user("acctother", ["control"], otp_secret=kc.OTP_SECRET)
        self.addCleanup(delete_user, other)
        (at_a, _, sid_a), _ = signins(self.u)
        (at_o, _, _), _ = signins(other)
        s, _ = account("DELETE", f"/sessions/{sid_a}", at_o)
        self.assertEqual(404, s, "another user's session must look missing")
        s, listed = account("GET", "/sessions", at_a)
        self.assertEqual(200, s)
        self.assertIn(sid_a, [x["id"] for x in listed])


if __name__ == "__main__":
    unittest.main()
