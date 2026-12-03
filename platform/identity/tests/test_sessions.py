"""Session management on the real stack: list a user's sessions, end ONE session, end all, forced logout, refresh-token revocation.
Control users are used because two sign-ins of one user are possible without the SMS cooldown (TOTP window t and t+30).
A trusted/remembered device is never proof of identity: a second sign-in on a control client always demands the second factor again."""
import json, time, unittest
import kc
from kc import adm, create_user, delete_user, login, refresh, totp


def two_sessions(user):
    """Two independent sign-ins (different browser jars) for the same user -> two refresh tokens."""
    out = []
    for step in (0, 30):
        r = login("zangar-control", user, otp=totp(kc.OTP_SECRET, at=time.time() + step))
        assert r.code, f"sign-in failed {r.status} {r.text[:120]}"
        s, b, _ = kc.token("zangar-control", r.code, r.verifier)
        assert s == 200, b[:120]
        out.append(json.loads(b)["refresh_token"])
    return out


class SessionManagement(unittest.TestCase):
    def setUp(self):
        self.u = create_user("sess", ["control"], otp_secret=kc.OTP_SECRET)
        self.addCleanup(delete_user, self.u)

    def sessions(self):
        s, b = adm("GET", f"/users/{self.u['id']}/sessions")
        self.assertEqual(200, s)
        return b

    def test_list_shows_device_data_without_secrets(self):
        two_sessions(self.u)
        listed = self.sessions()
        self.assertEqual(2, len(listed), "each sign-in is its own session")
        for s in listed:
            self.assertTrue(s["id"] and s["start"] and s["lastAccess"], "start and last activity are available for the UI")
            self.assertTrue(s.get("ipAddress"), "origin address is available")
            self.assertIn("zangar-control", s["clients"].values())
        dump = json.dumps(listed)
        self.assertNotIn(self.u["password"], dump)
        self.assertNotIn("refresh_token", dump)

    def test_end_one_session_revokes_only_that_refresh_token(self):
        rt_a, rt_b = two_sessions(self.u)
        victim = kc.jwt.decode(rt_a, options={"verify_signature": False})["sid"]   # the session this refresh token belongs to
        self.assertIn(victim, [s["id"] for s in self.sessions()])
        self.assertEqual(204, adm("DELETE", f"/sessions/{victim}")[0])
        self.assertEqual(1, len(self.sessions()))
        self.assertNotEqual(200, refresh("zangar-control", rt_a)[0], "the ended session must not refresh")
        self.assertEqual(200, refresh("zangar-control", rt_b)[0], "the other session stays valid")

    def test_logout_everywhere_revokes_every_refresh_token(self):
        rt_a, rt_b = two_sessions(self.u)
        self.assertEqual(204, adm("POST", f"/users/{self.u['id']}/logout")[0])
        self.assertEqual([], self.sessions())
        for rt in (rt_a, rt_b):
            self.assertNotEqual(200, refresh("zangar-control", rt)[0])

    def test_disabled_user_cannot_refresh_forced_logout(self):
        rt_a, _ = two_sessions(self.u)
        self.assertEqual(204, adm("PUT", f"/users/{self.u['id']}", {"enabled": False})[0])
        self.assertNotEqual(200, refresh("zangar-control", rt_a)[0], "disabling an account must cut existing refresh tokens")

    def test_second_sign_in_still_requires_second_factor(self):
        two_sessions(self.u)
        self.assertFalse(login("zangar-control", self.u).code, "an existing session/device never replaces MFA")


if __name__ == "__main__":
    unittest.main()
