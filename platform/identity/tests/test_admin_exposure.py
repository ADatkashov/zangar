"""F5: the Admin Console, Admin REST API, master realm and management endpoints must not be reachable by an anonymous client on ANY
public path, while every public OIDC/authentication endpoint of the application realm stays reachable.
Skipped unless both URLs are set (it needs the real DEV deployment and, for the edge checks, Cloudflare Access):
  IDENTITY_ORIGIN_URL   the direct Render URL, e.g. https://zangar-identity-dev.onrender.com   (must NOT expose admin paths)
  IDENTITY_PUBLIC_URL   the public hostname behind Cloudflare Access (optional; admin paths must demand Access login)
  IDENTITY_REALM        default zangar-dev
This test never sends credentials and never follows redirects, so it only observes what an anonymous attacker would see."""
import os, ssl, unittest, urllib.error, urllib.request

ORIGIN = (os.environ.get("IDENTITY_ORIGIN_URL") or "").rstrip("/")
PUBLIC = (os.environ.get("IDENTITY_PUBLIC_URL") or "").rstrip("/")
REALM = os.environ.get("IDENTITY_REALM", "zangar-dev")


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *a, **k):
        return None


def get(url, method="GET"):
    op = urllib.request.build_opener(NoRedirect, urllib.request.HTTPSHandler(context=ssl.create_default_context()))
    try:
        r = op.open(urllib.request.Request(url, method=method), timeout=25)
        return r.status, dict(r.headers), r.read(2000).decode("utf-8", "replace")
    except urllib.error.HTTPError as e:
        return e.code, dict(e.headers), e.read(2000).decode("utf-8", "replace")


# Everything an anonymous visitor must never reach on the origin (no admin login page either: nothing to brute force).
ADMIN_PATHS = ["/admin/", "/admin/master/console/", f"/admin/realms/{'{r}'}", "/admin/realms", "/realms/master", "/realms/master/protocol/openid-connect/auth?client_id=security-admin-console&response_type=code&redirect_uri=x",
               "/metrics", "/q/metrics", "/resources/master/admin/en/", "/admin/serverinfo"]
PUBLIC_OK = ["/realms/{r}/.well-known/openid-configuration", "/realms/{r}/protocol/openid-connect/certs"]


@unittest.skipUnless(ORIGIN, "set IDENTITY_ORIGIN_URL (direct origin hostname of the DEV deployment)")
class OriginDoesNotExposeAdministration(unittest.TestCase):
    def test_admin_and_management_paths_are_denied_on_the_direct_origin(self):
        for path in ADMIN_PATHS:
            code, _, body = get(ORIGIN + path.format(r=REALM))
            self.assertIn(code, (401, 403, 404), f"{path} answered {code} on the origin (anonymous)")
            self.assertNotIn("Keycloak Administration Console", body)

    def test_health_endpoints_leak_no_connection_details(self):
        # /health, /health/live, /health/ready share the public port (Render needs a DB-aware readiness check there). They list
        # check NAMES only (finding F11, accepted); /metrics and the full management interface stay unpublished (404 above).
        code, _, body = get(ORIGIN + "/health/ready")
        self.assertIn(code, (200, 503))
        for extra in ("/health", "/health/live"):
            c, _, b = get(ORIGIN + extra)
            self.assertIn(c, (200, 404, 503))
            for needle in ("jdbc", "password", "neon.tech", "keycloak_app", "postgres://"):
                self.assertNotIn(needle, b.lower(), extra)
        # F11 residual (accepted, documented): readiness lists check NAMES. It must never leak connection details or credentials.
        for needle in ("jdbc", "password", "neon.tech", "keycloak_app", "postgres://"):
            self.assertNotIn(needle, body.lower())

    def test_public_oidc_endpoints_stay_reachable_on_the_origin(self):
        for path in PUBLIC_OK:
            self.assertEqual(200, get(ORIGIN + path.format(r=REALM))[0], path)
        self.assertEqual(400, get(ORIGIN + f"/realms/{REALM}/protocol/openid-connect/token", "POST")[0])   # reachable, rejects an empty request
        self.assertEqual(400, get(ORIGIN + f"/realms/{REALM}/protocol/openid-connect/auth")[0])   # missing client_id
        self.assertIn(get(ORIGIN + f"/realms/{REALM}/protocol/openid-connect/logout")[0], (200, 302, 400))


@unittest.skipUnless(PUBLIC, "set IDENTITY_PUBLIC_URL (hostname behind Cloudflare Access)")
class EdgeProtectsAdministration(unittest.TestCase):
    def test_admin_paths_require_cloudflare_access_login(self):
        for path in ("/admin/", "/admin/master/console/", "/admin/realms", "/realms/master"):
            code, headers, _ = get(PUBLIC + path)
            loc = headers.get("Location", headers.get("location", ""))
            self.assertTrue(code in (401, 403) or (code in (301, 302, 303) and "cloudflareaccess.com" in loc), f"{path} -> {code} {loc[:80]}")

    def test_public_oidc_flows_are_not_blocked_by_access(self):
        for path in PUBLIC_OK:
            self.assertEqual(200, get(PUBLIC + path.format(r=REALM))[0], path)


if __name__ == "__main__":
    unittest.main()
