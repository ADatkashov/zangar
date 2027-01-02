"""Static policy validator unit tests: unsafe configurations must be refused before any apply (no Keycloak needed)."""
import copy, re, sys, unittest
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))
import kc_realm


class PolicyTest(unittest.TestCase):
    def setUp(self):
        self.realm, self.clients = kc_realm.desired_state("dev")

    def bad(self, env, realm=None, clients=None):
        with self.assertRaises(SystemExit):
            kc_realm.validate(env, realm or self.realm, clients or self.clients)

    def test_declared_dev_and_local_are_valid(self):
        kc_realm.desired_state("local")
        kc_realm.desired_state("dev")

    def test_domain_service_clients_stay_narrow(self):
        changes = (lambda c: c.update(publicClient=True), lambda c: c.update(fullScopeAllowed=True),
                   lambda c: c["x-zangar"].update(scopeRoles=["control"]), lambda c: c.update(defaultClientScopes=["basic", "roles"]),
                   lambda c: c["protocolMappers"][0]["config"].update({"included.custom.audience": "zangar-api"}),
                   lambda c: c["attributes"].update({"zangar.service-account.realm-roles": "manage-users"}),
                   lambda c: c["protocolMappers"][0]["config"].update({"included.client.audience": "zangar-client"}),
                   lambda c: c["protocolMappers"][0].update(protocolMapper="oidc-hardcoded-claim-mapper"))
        for change in changes:
            clients = copy.deepcopy(self.clients)
            change(next(c for c in clients if c["clientId"] == "zangar-svc-beauty"))
            self.bad("dev", clients=clients)

    def test_differs_treats_keycloak_empty_as_missing(self):
        """Keycloak returns null for an empty redirectUris and drops empty-string attributes (service clients):
        an empty want must match missing, a non-empty want must not."""
        self.assertFalse(kc_realm.differs({"redirectUris": []}, {"redirectUris": None}))
        self.assertFalse(kc_realm.differs({"attributes": {"post.logout.redirect.uris": ""}}, {"attributes": {}}))
        self.assertTrue(kc_realm.differs({"redirectUris": ["https://app.example/cb"]}, {"redirectUris": None}))
        self.assertTrue(kc_realm.differs({"rootUrl": "https://app.example"}, {}))

    def test_wildcard_redirect_rejected(self):
        c = copy.deepcopy(self.clients)
        c[0]["redirectUris"].append("https://app.example/*")
        self.bad("dev", clients=c)

    def test_prod_requires_https_app_links_and_ssl_all(self):
        self.bad("prod")  # custom-scheme redirects + sslRequired=external are not production-grade

    def test_metrics_client_can_only_read_metrics(self):
        for change in (
            lambda c: c.update(publicClient=True),
            lambda c: c.update(fullScopeAllowed=True),
            lambda c: c["x-zangar"].update(scopeRoles=["metrics-reader", "control"]),
            lambda c: c["attributes"].update({"zangar.service-account.platform-roles": "control"}),
            lambda c: c["attributes"].update({"access.token.lifespan": "3600"}),
            lambda c: c["defaultClientScopes"].append("roles"),
            lambda c: c["protocolMappers"][0]["config"].update({"included.custom.audience": "zangar-api"}),
        ):
            clients = copy.deepcopy(self.clients)
            change(next(c for c in clients if c["clientId"] == "zangar-metrics"))
            self.bad("dev", clients=clients)
        clients = copy.deepcopy(self.clients)
        next(c for c in clients if c["clientId"] == "zangar-api-admin")["attributes"][
            "zangar.service-account.platform-roles"] = "metrics-reader"
        self.bad("dev", clients=clients)

    def test_direct_grants_and_implicit_rejected(self):
        for key in ("directAccessGrantsEnabled", "implicitFlowEnabled", "serviceAccountsEnabled"):
            c = copy.deepcopy(self.clients)
            next(x for x in c if x["clientId"] == "zangar-business")[key] = True
            self.bad("dev", clients=c)

    def test_native_phone_sign_in_scope_and_role_gate(self):
        """Native sign-in: consumer, and business/pro WITH the role gate attribute. Control only in the DEV exception; never anywhere else."""
        by = {c["clientId"]: c for c in self.clients}
        self.assertEqual(by["zangar-client"]["attributes"].get("zangar.native.otp"), "true")
        for app, role in (("zangar-business", "business"), ("zangar-pro", "pro")):
            self.assertEqual(by[app]["attributes"].get("zangar.native.otp"), "true", app)
            self.assertEqual(by[app]["attributes"].get("zangar.required.role"), role, app)
            c = copy.deepcopy(self.clients)
            for x in c:
                if x["clientId"] == app:
                    del x["attributes"]["zangar.required.role"]
            self.bad("dev", clients=c)   # native without the role gate would let any consumer account mint a code for this app
        # control: native only through the DEV-only SMS exception (declared in dev.json), with its role gate
        self.assertEqual(by["zangar-control"]["attributes"].get("zangar.native.otp"), "true")
        self.assertEqual(by["zangar-control"]["attributes"].get("zangar.required.role"), "control")
        kc_realm.desired_state("local")
        try:
            local = {c["clientId"]: c for c in kc_realm.desired_state("local")[1]}
            self.assertNotEqual(local["zangar-control"]["attributes"].get("zangar.native.otp"), "true")
            c = copy.deepcopy(self.clients)   # dev-shaped control (native on) must be refused when the exception is not declared
            kc_realm.CONTROL_DEV_SMS = False
            with self.assertRaises(SystemExit):
                kc_realm.validate("dev", self.realm, c)
        finally:
            kc_realm.desired_state("dev")

    def test_business_enrollment_is_dev_only_and_uses_an_isolated_flow(self):
        _, clients = kc_realm.desired_state("dev")
        business = next(c for c in clients if c["clientId"] == "zangar-business")
        alias, spec = kc_realm.flow_spec(business)
        self.assertEqual("zangar-browser-business-enrollment-v2", alias)
        self.assertIn("'otp.allow.registration': 'true'", repr(spec))
        self.assertNotIn("deny-access-authenticator", repr(spec))
        self.assertIn("webauthn-authenticator-passwordless", repr(spec))
        try:
            _, local = kc_realm.desired_state("local")
            old = next(c for c in local if c["clientId"] == "zangar-business")
            self.assertNotEqual(alias, kc_realm.flow_spec(old)[0])
            self.assertEqual("false", old["attributes"]["zangar.business.enrollment"])
        finally:
            kc_realm.desired_state("dev")

    def test_control_flow_has_no_passkey_path_and_others_have_one(self):
        """Operators (control) sign in with password + TOTP or recovery code only; the passkey alternative exists for the other apps."""
        def flow(role):
            return repr(kc_realm.flow_spec({"x-zangar": {"requiredRole": role}}))
        self.assertNotIn("webauthn", flow("control"))
        for role in ("consumer", "business", "pro"):
            self.assertIn("webauthn-authenticator-passwordless", flow(role), role)
            self.assertIn("zangar-passkey-entry", flow(role), role)
        self.assertNotIn("zangar-passkey-entry", flow("control"))
        by = {c["clientId"]: c["attributes"] for c in self.clients}
        for app in ("zangar-client", "zangar-business", "zangar-pro"):
            self.assertEqual("true", by[app].get("zangar.passkey"), app)
        self.assertNotIn("zangar.passkey", by["zangar-control"])
        c = copy.deepcopy(self.clients)
        next(x for x in c if x["clientId"] == "zangar-control")["attributes"]["zangar.passkey"] = "true"
        self.bad("dev", clients=c)

    def test_control_sms_exception_is_dev_only(self):
        """ADR-007 amendment: control may sign in by phone OTP in DEV only; every other environment keeps password + TOTP."""
        try:
            kc_realm.desired_state("dev")
            self.assertTrue(kc_realm.CONTROL_DEV_SMS)
            alias, items = kc_realm.flow_spec({"x-zangar": {"requiredRole": "control"}})
            self.assertEqual(alias, "zangar-browser-control-dev-sms")
            text = repr(items)
            self.assertIn("zangar-phone-otp", text)
            self.assertIn("'otp.allow.registration': 'false'", text)
            for forbidden in ("auth-cookie", "webauthn"):
                self.assertNotIn(forbidden, text)
            with self.assertRaises(SystemExit) as refused:
                kc_realm.validate("prod", self.realm, self.clients)
            self.assertIn("controlDevSmsException", str(refused.exception))
            kc_realm.desired_state("local")
            self.assertFalse(kc_realm.CONTROL_DEV_SMS)
            alias, items = kc_realm.flow_spec({"x-zangar": {"requiredRole": "control"}})
            self.assertEqual(alias, "zangar-browser-control")
            self.assertIn("auth-username-password-form", repr(items))
            self.assertNotIn("zangar-phone-otp", repr(items))
        finally:
            kc_realm.desired_state("dev")

    def test_base_otp_limit_is_five_per_phone_in_every_declaration(self):
        for f in sorted((kc_realm.ROOT / "environments").glob("*.json")):
            declared = kc_realm.load_json(f).get("otp", {})
            self.assertLessEqual(int(declared.get("otp.rate.phone.hour", 5)), 5, f.name)
            self.assertFalse(set(declared) & set(kc_realm.ELEVATION_KEYS), f.name)
        self.assertEqual(kc_realm.desired_state("dev") and kc_realm.OTP_CONFIG["otp.rate.phone.hour"], "5")
        for bad in ({"otp.rate.phone.hour": "6"}, {"otp.rate.phone.hour": "0"}, {"otp.elevated.until": "1"}):
            kc_realm.desired_state("dev")
            kc_realm.OTP_CONFIG.update(bad)
            self.bad("dev")
        kc_realm.desired_state("dev")

    def test_pkce_mandatory(self):
        c = copy.deepcopy(self.clients)
        c[2]["attributes"]["pkce.code.challenge.method"] = "plain"
        self.bad("dev", clients=c)

    def test_registration_and_non_rotating_refresh_rejected(self):
        r = copy.deepcopy(self.realm)
        r["registrationAllowed"] = True
        self.bad("dev", realm=r)
        r = copy.deepcopy(self.realm)
        r["refreshTokenMaxReuse"] = 1
        self.bad("dev", realm=r)

    def test_master_realm_is_never_a_user_realm(self):
        r = copy.deepcopy(self.realm)
        r["realm"] = "master"
        self.bad("dev", realm=r)

    def test_full_scope_rejected(self):
        c = copy.deepcopy(self.clients)
        c[3]["fullScopeAllowed"] = True
        self.bad("dev", clients=c)

    def test_role_granting_service_client_stays_minimal(self):
        def mutated(change):
            clients = copy.deepcopy(self.clients)
            change(next(c for c in clients if c["clientId"] == "zangar-beauty-roles"))
            return clients

        for change in (
            lambda c: c.update(publicClient=True),
            lambda c: c.update(standardFlowEnabled=True),
            lambda c: c.update(fullScopeAllowed=True),
            lambda c: c.update(redirectUris=["https://example.test/cb"]),
            lambda c: c.update(defaultClientScopes=["basic", "roles", "kc-admin-api"]),
            lambda c: c["attributes"].update({"zangar.service-account.grantable-realm-roles": "pro,control"}),
            lambda c: c["attributes"].update({"zangar.service-account.realm-roles": "manage-users"}),
        ):
            self.bad("dev", clients=mutated(change))
        clients = copy.deepcopy(self.clients)
        next(c for c in clients if c["clientId"] == "zangar-api-admin")["attributes"][
            "zangar.service-account.grantable-realm-roles"] = "pro"
        self.bad("dev", clients=clients)
        realm = copy.deepcopy(self.realm)
        del realm["adminPermissionsEnabled"]
        self.bad("dev", realm=realm)

    def test_session_policy_differs_per_application(self):
        # Browser clients only: the service-account client (zangar-api-admin) has no user session policy.
        idle = {c["clientId"]: int(c["attributes"]["client.session.idle.timeout"]) for c in self.clients if "client.session.idle.timeout" in c["attributes"]}
        self.assertEqual(4, len(set(idle.values())))
        self.assertEqual("zangar-control", min(idle, key=idle.get))

    def test_passkey_clients_need_the_handoff_restriction(self):
        c = copy.deepcopy(self.clients)
        target = next(x for x in c if x["attributes"].get("zangar.passkey") == "true")
        target["protocolMappers"] = [m for m in target["protocolMappers"] if m["protocolMapper"] != "zangar-passkey-handoff-mapper"]
        self.bad("dev", clients=c)

    def test_consumer_and_partner_flows_only_authenticate_by_sms_or_passkey(self):
        """Removing a passkey trusts a recent sign-in in these flows, so no weaker method may appear in them."""
        def authenticators(items):
            for kind, name, _, rest in items:
                yield from ([name] if kind == "ex" else authenticators(rest))

        allowed = {"zangar-passkey-entry", "auth-cookie", "zangar-phone-otp", "webauthn-authenticator-passwordless",
                   "conditional-user-role", "deny-access-authenticator"}
        for c in self.clients:
            if c["attributes"].get("zangar.passkey") == "true":
                self.assertLessEqual(set(authenticators(kc_realm.flow_spec(c)[1])), allowed, c["clientId"])

    def test_provided_dependencies_match_the_pinned_keycloak_image(self):
        """Read from /opt/keycloak/lib of the image; re-read them there when the Keycloak version moves."""
        runtime = {"26.8.4": {"io.micrometer:micrometer-core": "1.17.1", "jakarta.annotation:jakarta.annotation-api": "3.0.0",
                              "jakarta.ws.rs:jakarta.ws.rs-api": "3.1.0", "org.jboss.logging:jboss-logging": "3.6.3.Final"}}
        root = Path(__file__).resolve().parent.parent
        gradle = (root / "sms-otp" / "build.gradle").read_text()
        kc = re.search(r"def kc = '([^']+)'", gradle).group(1)
        self.assertIn(f"keycloak:{kc}@sha256:", (root / "keycloak" / "Dockerfile").read_text())
        for artifact, version in runtime[kc].items():
            declared = set(re.findall(rf"'{re.escape(artifact)}:([^'$]+)'", gradle))
            self.assertEqual({version}, declared, artifact)


if __name__ == "__main__":
    unittest.main()
