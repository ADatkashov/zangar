import contextlib
import importlib.util
import io
import json
import unittest
from pathlib import Path

spec = importlib.util.spec_from_file_location("global_channel_env", "infrastructure/scripts/global-channel-env.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

DIGEST = "sha256:" + "a" * 64
SECRETS = ["admin-user-x", "admin-pw-x", "edge-value-x", "secret-zangar-svc-home", "secret-zangar-svc-beauty"]
IDENTITY_ENV = {"KC_BOOTSTRAP_ADMIN_USERNAME": "admin-user-x", "KC_BOOTSTRAP_ADMIN_PASSWORD": "admin-pw-x",
                "ZANGAR_ADMIN_EDGE_SECRET": "edge-value-x"}


class FakeRender:
    def __init__(self, broken=None):
        self.env = {name: {} for name in m.IMAGES}
        self.env[m.base.IDENTITY] = dict(IDENTITY_ENV)
        self.writes, self.deployed, self.broken = [], [], broken

    def service(self, name):
        return {"id": name, "serviceDetails": {"plan": "free", "url": "https://%s.example.test/" % name}}

    def get(self, sid, key):
        return self.env[sid].get(key, "")

    def put(self, sid, key, value):
        self.writes.append((sid, key))
        self.env[sid][key] = value

    def deploys(self, sid):
        return [{"status": "live", "image": {"ref": m.IMAGES[sid] + ":0.1", "sha": DIGEST}}]

    def deploy(self, sid, image):
        self.deployed.append((sid, image))
        return "dep-1"

    def deploy_status(self, sid, deploy_id):
        return "update_failed" if sid == self.broken else "live"


class FakeKeycloak:
    audience = m.AUDIENCE

    def __init__(self, *args):
        pass

    def wait_ready(self):
        pass

    def client_secret(self, client):
        return "secret-" + client

    def claims(self, client, secret):
        return {"azp": client, "aud": self.audience}


def run(render, mode, keycloak=FakeKeycloak):
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        m.run(render, keycloak, mode, sleep=lambda seconds: None)
    return out.getvalue()


class GlobalChannelEnvTest(unittest.TestCase):
    def test_status_reads_only_and_hides_the_secret(self):
        render = FakeRender()
        render.env[m.base.BEAUTY][m.SECRET] = "secret-zangar-svc-beauty"
        out = run(render, "status")
        self.assertEqual(([], []), (render.writes, render.deployed))
        self.assertNotIn("secret-zangar-svc-beauty", out)
        self.assertIn(m.SECRET + " is set", out)

    def test_on_switches_the_platform_first_and_masks_secrets(self):
        render = FakeRender()
        out = run(render, "on")
        self.assertEqual(list(m.IMAGES), [sid for sid, _ in render.deployed])
        self.assertTrue(all(image.endswith("@" + DIGEST) for _, image in render.deployed))
        self.assertEqual("zangar-svc-home=home,zangar-svc-beauty=beauty", render.env[m.CORE]["ZANGAR_CORE_CLIENTS"])
        self.assertEqual("secret-zangar-svc-beauty", render.env[m.base.BEAUTY][m.SECRET])
        self.assertEqual("true", render.env[m.base.HOME_SERVICES]["ZANGAR_GLOBAL_IDENTITY_ENABLED"])
        leaked = [line for line in out.splitlines() if not line.startswith("::add-mask::") and any(s in line for s in SECRETS)]
        self.assertEqual([], leaked)

    def test_off_switches_the_senders_first(self):
        render = FakeRender()
        run(render, "off")
        self.assertEqual([m.base.HOME_SERVICES, m.base.BEAUTY, m.CORE], [sid for sid, _ in render.deployed])
        self.assertEqual("false", render.env[m.CORE]["ZANGAR_CORE_IDENTITY_ENABLED"])

    def test_off_tries_every_sender_and_keeps_the_platform_on_after_a_failure(self):
        render = FakeRender(broken=m.base.HOME_SERVICES)
        with self.assertRaises(SystemExit):
            run(render, "off")
        self.assertEqual([m.base.HOME_SERVICES, m.base.BEAUTY], [sid for sid, _ in render.deployed])

    def test_a_token_platform_core_would_refuse_changes_nothing(self):
        class WrongAudience(FakeKeycloak):
            audience = "zangar-api"
        render = FakeRender()
        with self.assertRaises(SystemExit):
            run(render, "on", WrongAudience)
        self.assertEqual([], render.writes)

    def test_a_failed_platform_deploy_leaves_the_domains_untouched(self):
        render = FakeRender(broken=m.CORE)
        with self.assertRaises(SystemExit):
            run(render, "on")
        self.assertEqual({m.CORE}, {sid for sid, _ in render.writes})

    def test_client_names_match_the_realm_and_the_audience_matches_platform_core(self):
        for client, _ in m.DOMAINS.values():
            declared = json.loads(Path("platform/identity/keycloak/realms/clients/%s.json" % client).read_text())
            self.assertEqual(m.AUDIENCE, declared["protocolMappers"][0]["config"]["included.custom.audience"])
        core = Path("services/platform-core/src/main/resources/application.yml").read_text()
        self.assertIn("ZANGAR_CORE_SERVICE_AUDIENCE:%s}" % m.AUDIENCE, core)


if __name__ == "__main__":
    unittest.main()
