"""F5, proven against a REAL Keycloak with the admin-plane guard on (compose.guard.yml): the Admin Console, Admin REST API, master realm
(including the admin-cli token endpoint) and management paths answer 404 to anyone without the edge secret header, path tricks do not
bypass it, the right header restores access, and every public OIDC/authentication endpoint of the application realm keeps working.
Skipped unless ADMIN_EDGE_SECRET is set (the same value the container was started with)."""
import http.client, json, os, re, unittest
import kc

SECRET = os.environ.get("ADMIN_EDGE_SECRET")
HOST, PORT = "127.0.0.1", 8180
REALM = os.environ.get("KC_REALM", "zangar-local")
H = "X-Zangar-Edge-Secret"


def raw(method, path, headers=None, body=None):
    """Raw request: the path is sent exactly as given (no client-side normalisation)."""
    c = http.client.HTTPConnection(HOST, PORT, timeout=60)
    c.request(method, path, body=body, headers=headers or {})
    r = c.getresponse()
    data = r.read(3000).decode("utf-8", "replace")
    c.close()
    return r.status, data


@unittest.skipUnless(SECRET, "set ADMIN_EDGE_SECRET")
class AdminPlaneGuard(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        real = kc.http
        def with_header(method, url, data=None, headers=None, opener=None, form=False):
            hd = dict(headers or {})
            if re.search(r"/(admin/|realms/master)", url):
                hd[H] = SECRET
            return real(method, url, data, hd, opener, form)
        kc.http = with_header   # kc's admin helpers must present the secret like the owner's tooling does

    def test_admin_plane_is_404_without_the_secret(self):
        for path in ["/admin/", "/admin/master/console/", "/admin/realms", f"/admin/realms/{REALM}", "/realms/master",
                     "/realms/master/.well-known/openid-configuration", "/realms/master/protocol/openid-connect/auth?client_id=security-admin-console&response_type=code&redirect_uri=x",
                     "/resources/master/admin/en/", "/admin/serverinfo"]:
            self.assertEqual(404, raw("GET", path)[0], path)
        self.assertEqual(404, raw("POST", "/realms/master/protocol/openid-connect/token", {"Content-Type": "application/x-www-form-urlencoded"}, "grant_type=password&client_id=admin-cli&username=a&password=b")[0])

    def test_wrong_secret_is_404_too(self):
        for v in ["", "x", SECRET[:-1], SECRET + "x", SECRET.upper()]:
            self.assertEqual(404, raw("GET", "/admin/realms", {H: v})[0], repr(v[:6]))

    def test_path_tricks_do_not_bypass(self):
        for path in ["//admin/realms", "/./admin/realms", "/ADMIN/realms", "/%61dmin/realms", "/admin;x=1/realms", "/admin%2Frealms",
                     "/realms/%6d?aster", f"/realms/{REALM}/../master/.well-known/openid-configuration", "/realms//master", "/REALMS/master"]:
            code = raw("GET", path)[0]
            self.assertIn(code, (400, 404), f"{path} -> {code}")

    def test_with_the_secret_the_owner_can_administer(self):
        s, b = raw("POST", "/realms/master/protocol/openid-connect/token", {H: SECRET, "Content-Type": "application/x-www-form-urlencoded"},
                   f"grant_type=password&client_id=admin-cli&username={os.environ['KC_ADMIN_USER']}&password={os.environ['KC_ADMIN_PASSWORD']}")
        self.assertEqual(200, s, b[:200])
        tok = json.loads(b)["access_token"]
        self.assertEqual(404, raw("GET", "/admin/realms", {"Authorization": "Bearer " + tok})[0], "a stolen admin token alone is not enough")
        self.assertEqual(200, raw("GET", "/admin/realms", {"Authorization": "Bearer " + tok, H: SECRET})[0])

    def test_public_oidc_and_authentication_still_work(self):
        for path in [f"/realms/{REALM}/.well-known/openid-configuration", f"/realms/{REALM}/protocol/openid-connect/certs", "/health/ready"]:
            self.assertEqual(200, raw("GET", path)[0], path)
        self.assertEqual(400, raw("POST", f"/realms/{REALM}/protocol/openid-connect/token", {"Content-Type": "application/x-www-form-urlencoded"}, "")[0])
        self.assertEqual(400, raw("GET", f"/realms/{REALM}/protocol/openid-connect/auth")[0])
        self.assertEqual(404, raw("GET", "/metrics")[0], "metrics live on the unpublished management port only")
        # a real phone-OTP sign-in end to end (the fake SMS endpoint needs the admin token, which the helper obtains WITH the secret)
        u = kc.create_user("guard", ["consumer"])
        try:
            tk = kc.tokens("zangar-client", u)
            self.assertTrue(kc.verify(tk["access_token"]))
        finally:
            kc.delete_user(u)


if __name__ == "__main__":
    unittest.main()
