"""The Spring Boot reference service (templates/spring-service) as a real OAuth2 resource server against real Keycloak.
Skipped unless API_URL is set. KC_STOP_CMD (optional) stops Keycloak for the unavailability test."""
import json, os, subprocess, time, unittest
import kc
from kc import adm, create_user, delete_user, http, tokens

API = os.environ.get("API_URL")
OTP = kc.OTP_SECRET


def call(path, access=None):
    h = {"Authorization": f"Bearer {access}"} if access else {}
    return http("GET", API + path, headers=h)


@unittest.skipUnless(API, "set API_URL to the running reference service")
class ResourceServer(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.alice = create_user("rs-alice", ["consumer"])
        cls.op = create_user("rs-op", ["control"], otp_secret=OTP)

    @classmethod
    def tearDownClass(cls):
        delete_user(cls.alice)
        delete_user(cls.op)

    def test_missing_token_is_401(self):
        """No credentials: 401 with the unified error body."""
        s, b, _ = call("/api/v1/whoami")
        self.assertEqual(401, s)
        self.assertEqual("unauthorized", json.loads(b)["code"])

    def test_valid_keycloak_token_is_accepted_and_subject_is_stable_identifier(self):
        """Access token from Keycloak is accepted; the service sees `sub` (issuer+sub is the identity key)."""
        t = tokens("zangar-client", self.alice)
        s, b, _ = call("/api/v1/whoami", t["access_token"])
        self.assertEqual(200, s, b)
        self.assertEqual(self.alice["id"], json.loads(b)["subject"])

    def test_id_token_is_not_accepted_as_access_token(self):
        """Business APIs must refuse ID tokens (wrong audience)."""
        t = tokens("zangar-client", self.alice)
        self.assertEqual(401, call("/api/v1/whoami", t["id_token"])[0])

    def test_consumer_on_control_endpoint_is_403(self):
        """Authenticated but lacking the control role: 403 (not 401)."""
        t = tokens("zangar-client", self.alice)
        s, b, _ = call("/api/v1/admin/ping", t["access_token"])
        self.assertEqual(403, s)
        self.assertEqual("forbidden", json.loads(b)["code"])

    def test_control_operator_with_mfa_is_200(self):
        """Operator with MFA obtains a Control token that the control endpoint accepts."""
        t = tokens("zangar-control", self.op, otp=kc.totp(OTP))
        self.assertEqual(200, call("/api/v1/admin/ping", t["access_token"])[0])

    def test_tampered_signature_is_401(self):
        t = tokens("zangar-client", self.alice)["access_token"]
        forged = t[:-4] + ("AAAA" if not t.endswith("AAAA") else "BBBB")
        self.assertEqual(401, call("/api/v1/whoami", forged)[0])

    def test_expired_access_token_is_401(self):
        """Real expiry: shorten the realm lifetime, mint a token, wait, expect 401; lifetime is restored afterwards."""
        realm = adm("GET", "")[1]
        original = realm["accessTokenLifespan"]
        saved = adm("GET", "/clients?clientId=zangar-client")[1][0]["attributes"].get("access.token.lifespan")
        try:
            realm["accessTokenLifespan"] = 5
            self.assertEqual(204, adm("PUT", "", realm)[0])
            client = adm("GET", "/clients?clientId=zangar-client")[1][0]
            client["attributes"]["access.token.lifespan"] = "5"
            self.assertEqual(204, adm("PUT", f"/clients/{client['id']}", client)[0])
            t = tokens("zangar-client", self.alice)["access_token"]
            self.assertEqual(200, call("/api/v1/whoami", t)[0])
            time.sleep(70)  # default Nimbus/Spring clock skew tolerance is 60 s
            self.assertEqual(401, call("/api/v1/whoami", t)[0])
        finally:
            realm = adm("GET", "")[1]
            realm["accessTokenLifespan"] = original
            adm("PUT", "", realm)
            client = adm("GET", "/clients?clientId=zangar-client")[1][0]
            if saved is None:
                client["attributes"].pop("access.token.lifespan", None)
            else:
                client["attributes"]["access.token.lifespan"] = saved
            adm("PUT", f"/clients/{client['id']}", client)

    @unittest.skipUnless(os.environ.get("KC_STOP_CMD"), "set KC_STOP_CMD/KC_START_CMD to test Keycloak unavailability")
    def test_keycloak_temporary_unavailability_does_not_break_already_cached_validation(self):
        """With keys already cached, the API keeps validating tokens while Keycloak is down; it recovers when Keycloak returns.
        (A restarted API with a cold JWKS cache cannot validate until Keycloak is back: documented failure behavior.)"""
        t = tokens("zangar-client", self.alice)["access_token"]
        self.assertEqual(200, call("/api/v1/whoami", t)[0])
        subprocess.run(os.environ["KC_STOP_CMD"], shell=True, check=True)
        try:
            self.assertEqual(200, call("/api/v1/whoami", t)[0], "cached JWKS must keep validation working during an outage")
            self.assertEqual(401, call("/api/v1/whoami")[0])
        finally:
            subprocess.run(os.environ["KC_START_CMD"], shell=True, check=True)
            for _ in range(90):
                try:
                    if http("GET", f"{kc.BASE}/.well-known/openid-configuration")[0] == 200:
                        break
                except Exception:
                    pass
                time.sleep(2)
        self.assertEqual(200, call("/api/v1/whoami", t)[0])


if __name__ == "__main__":
    unittest.main()
