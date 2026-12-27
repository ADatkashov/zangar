import unittest
import web_identity as web


class TestWebClient(unittest.TestCase):
    def test_dev_client(self):
        client = web.spec()
        self.assertEqual(["https://zangar-control-dev.onrender.com/login/oauth2/code/control"], client["redirectUris"])
        for flag in ("publicClient", "directAccessGrantsEnabled", "implicitFlowEnabled", "serviceAccountsEnabled", "fullScopeAllowed"):
            self.assertFalse(client[flag])
        self.assertTrue(client["standardFlowEnabled"])
        self.assertEqual("S256", client["attributes"]["pkce.code.challenge.method"])
        self.assertNotIn("zangar.native.otp", client["attributes"])
        self.assertEqual(["control"], client["x-zangar"]["scopeRoles"])
        self.assertEqual("zangar-browser-control-dev-sms", web.kc_realm.flow_spec(client)[0])
        self.assertEqual({"zangar-api", "zangar-control-api"},
                         {m["config"]["included.custom.audience"] for m in client["protocolMappers"]})

    def test_allowlist_is_additive(self):
        original = "zangar-control,zangar-business,another"
        updated = web.allowed_clients(original)
        self.assertEqual(original + ",zangar-control-web", updated)
        self.assertEqual(updated, web.allowed_clients(updated))
        with self.assertRaises(SystemExit):
            web.allowed_clients("")
