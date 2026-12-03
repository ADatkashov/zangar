"""Test-data hygiene: the per-run cleanup removes ONLY users whose phone this run generated, never a privileged user, and leaves nothing behind."""
import unittest
import kc


class CleanupHygiene(unittest.TestCase):
    def test_cleanup_deletes_own_users_and_spares_privileged_and_foreign(self):
        mine = kc.create_user("hyg-mine", roles=("consumer",))
        priv = kc.create_user("hyg-priv", roles=("control",))
        foreign_phone = "+7702" + "0000001"          # NOT issued by new_phone(): must never be touched
        s, _ = kc.adm("POST", "/users", {"username": "hyg-foreign", "enabled": True,
                                         "attributes": {"phone_number": [foreign_phone]}})
        self.assertEqual(201, s)
        fid = kc.adm("GET", "/users?username=hyg-foreign&exact=true")[1][0]["id"]
        try:
            res = kc.cleanup_issued_users()
            self.assertGreaterEqual(res["deleted"], 1)
            self.assertEqual(1, res["skipped_privileged"], "the control user must be skipped")
            self.assertEqual(1, res["left"], "only the skipped privileged user remains")
            self.assertEqual(404, kc.adm("GET", f"/users/{mine['id']}")[0], "own user deleted")
            self.assertEqual(200, kc.adm("GET", f"/users/{priv['id']}")[0], "privileged user kept")
            self.assertEqual(200, kc.adm("GET", f"/users/{fid}")[0], "user not issued by this run kept")
            self.assertEqual(0, kc.cleanup_issued_users()["deleted"], "idempotent")
        finally:
            kc.adm("DELETE", f"/users/{priv['id']}")
            kc.adm("DELETE", f"/users/{fid}")
            kc.ISSUED_PHONES[:] = []


if __name__ == "__main__":
    unittest.main()
