import contextlib
import importlib.util
import io
import unittest
from pathlib import Path

spec = importlib.util.spec_from_file_location("beauty_identity_env", "infrastructure/scripts/beauty-identity-env.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

DIGEST = "sha256:" + "a" * 64
SENSITIVE = ["admin-user-x", "admin-pw-x", "edge-value-x", "role-secret-x", "role-id-x", "subject-one", "subject-two"]


class FakeRender:
    def __init__(self, home_env=None, live=True, identity_env=None):
        self.env = {
            "sid-" + m.BEAUTY: {},
            "sid-" + m.HOME_SERVICES: {m.BOOTSTRAP: "subject-one,subject-two"} if home_env is None else home_env,
            "sid-" + m.IDENTITY: identity_env or {"KC_BOOTSTRAP_ADMIN_USERNAME": "admin-user-x",
                                                  "KC_BOOTSTRAP_ADMIN_PASSWORD": "admin-pw-x", "ZANGAR_ADMIN_EDGE_SECRET": "edge-value-x"},
        }
        self.live, self.writes, self.deployed = live, [], []

    def service(self, name):
        return {"id": "sid-" + name, "serviceDetails": {"plan": "free", "url": "https://%s.example.test/" % name}}

    def get(self, sid, key):
        return self.env[sid].get(key, "")

    def put(self, sid, key, value):
        self.writes.append((sid, key))
        self.env[sid][key] = value

    def deploys(self, sid):
        return [{"status": "live", "image": {"ref": m.IMAGE + ":0.1", "sha": DIGEST}}] if self.live else [{"status": "update_failed"}]

    def deploy(self, sid, image):
        self.deployed.append((sid, image))
        return "dep-1"

    def deploy_status(self, sid, deploy_id):
        return "live"


class FakeKeycloak:
    def __init__(self, *args):
        pass

    def wait_ready(self):
        pass

    def role_client_secret(self):
        return "role-secret-x"

    def pro_role_id(self):
        return "role-id-x"

    def test_operator_subject(self):
        return "subject-test-operator"

    def verify_client(self, secret):
        pass


def run(render, mode="copy-from-home-services"):
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        try:
            return m.run(render, FakeKeycloak, mode, sleep=lambda s: None), out.getvalue(), None
        except SystemExit as e:
            return None, out.getvalue(), str(e)


class BeautyIdentityEnvTest(unittest.TestCase):
    def test_sets_only_beauty_and_redeploys_its_live_digest(self):
        render = FakeRender()
        url, out, error = run(render)
        self.assertIsNone(error)
        self.assertEqual("https://%s.example.test" % m.BEAUTY, url)
        env = render.env["sid-" + m.BEAUTY]
        self.assertEqual("https://%s.example.test" % m.IDENTITY, env["KC_BASE_URL"])
        self.assertEqual(("zangar-dev", "zangar-beauty-roles", "role-secret-x", "role-id-x", "edge-value-x"),
                         (env["KC_REALM"], env["KC_ROLE_CLIENT_ID"], env["KC_ROLE_CLIENT_SECRET"], env["KC_PRO_ROLE_ID"], env["KC_EDGE_SECRET"]))
        self.assertEqual("subject-one,subject-two", env[m.BOOTSTRAP])
        self.assertEqual({"sid-" + m.BEAUTY}, {sid for sid, _ in render.writes})
        self.assertEqual([("sid-" + m.BEAUTY, m.IMAGE + "@" + DIGEST)], render.deployed)

    def test_values_appear_only_in_mask_commands(self):
        _, out, _ = run(FakeRender())
        printed = [line for line in out.splitlines() if not line.startswith("::add-mask::")]
        for value in SENSITIVE:
            self.assertNotIn(value, "\n".join(printed))
            self.assertIn("::add-mask::" + value, out)

    def test_unset_bootstrap_fails_before_any_change(self):
        render = FakeRender(home_env={})
        _, _, error = run(render)
        self.assertIn(m.BOOTSTRAP + " is not set on " + m.HOME_SERVICES, error)
        self.assertEqual(([], []), (render.writes, render.deployed))

    def test_dev_test_operator_becomes_the_only_bootstrap_admin_and_is_masked(self):
        render = FakeRender(home_env={})
        _, out, error = run(render, "dev-test-operator")
        self.assertIsNone(error)
        self.assertEqual("subject-test-operator", render.env["sid-" + m.BEAUTY][m.BOOTSTRAP])
        self.assertIn("::add-mask::subject-test-operator", out)
        self.assertNotIn("subject-test-operator", out.replace("::add-mask::subject-test-operator", ""))

    def test_test_operator_matches_the_device_fixtures(self):
        fixtures = Path("services/home-services/ops/dev_device_fixtures.py").read_text()
        self.assertIn('OPERATOR = "%s"' % m.TEST_OPERATOR, fixtures)
        self.assertIn('CONTROL_PHONE = "%s"' % m.TEST_OPERATOR_PHONE, fixtures)

    def test_skip_leaves_bootstrap_alone(self):
        render = FakeRender(home_env={})
        _, _, error = run(render, "skip")
        self.assertIsNone(error)
        self.assertNotIn(m.BOOTSTRAP, render.env["sid-" + m.BEAUTY])

    def test_placeholder_edge_secret_and_missing_live_image_change_nothing(self):
        for render in (FakeRender(identity_env={"KC_BOOTSTRAP_ADMIN_USERNAME": "u1", "KC_BOOTSTRAP_ADMIN_PASSWORD": "p1",
                                                "ZANGAR_ADMIN_EDGE_SECRET": "unset-x"}), FakeRender(live=False)):
            _, _, error = run(render)
            self.assertIsNotNone(error)
            self.assertEqual(([], []), (render.writes, render.deployed))

    def test_variable_names_match_the_service(self):
        config = Path("services/beauty/src/main/resources/application.yml").read_text()
        for key in ("KC_BASE_URL", "KC_REALM", "KC_ROLE_CLIENT_ID", "KC_ROLE_CLIENT_SECRET", "KC_EDGE_SECRET", "KC_PRO_ROLE_ID", m.BOOTSTRAP):
            self.assertIn("${%s:}" % key, config)

    def test_workflow_is_manual_main_only_dev_and_uploads_nothing(self):
        text = Path(".github/workflows/beauty-identity-env.yml").read_text()
        self.assertIn("if: github.ref == 'refs/heads/main'", text)
        self.assertIn("environment: dev", text)
        self.assertNotIn("upload-artifact", text)
        for trigger in ("push:", "pull_request:", "schedule:"):
            self.assertNotIn(trigger, text)


if __name__ == "__main__":
    unittest.main()
