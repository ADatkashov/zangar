"""Preparation steps of the Android release workflow: fail closed, no secret echoed, no DEV config in a release."""
import base64
import json
import pathlib
import stat
import tempfile
import unittest

from scripts.android import release


def services(project, package="kz.zangar.zangar_client"):
    return json.dumps({"project_info": {"project_id": project},
                       "client": [{"client_info": {"android_client_info": {"package_name": package}}}]})


class AndroidReleasePreparationTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.dir = pathlib.Path(temp.name)
        self.config = self.dir / "android/app/google-services.json"
        self.config.parent.mkdir(parents=True)
        self.config.write_text(services("zangar-dev"))

    def test_missing_secrets_report_not_configured_and_write_nothing(self):
        out = self.dir / "k"
        found = release.write_keystore({}, out)
        self.assertIn("not configured", found[0])
        self.assertFalse(out.exists())

    def test_keystore_is_private_and_bad_base64_is_refused(self):
        out = self.dir / "k"
        env = {"ANDROID_KEYSTORE_BASE64": base64.b64encode(b"bytes").decode(), "ANDROID_KEYSTORE_PASSWORD": "x"}
        self.assertEqual([], release.write_keystore(env, out))
        self.assertEqual((b"bytes", 0o600), (out.read_bytes(), stat.S_IMODE(out.stat().st_mode)))
        bad = release.write_keystore({**env, "ANDROID_KEYSTORE_BASE64": "%%%"}, self.dir / "bad")
        self.assertIn("base64", bad[0])

    def test_dev_firebase_config_never_ships(self):
        self.assertEqual([], release.prod_firebase(self.dir, "kz.zangar.zangar_client", ""))
        self.assertFalse(self.config.exists())

    def test_prod_firebase_config_is_validated(self):
        package = "kz.zangar.zangar_client"
        for config in (services("zangar-dev"), services("zangar-prod", "other"), "{}", '{"private_key": "x"}'):
            self.assertTrue(release.prod_firebase(self.dir, package, config), config)
        self.assertEqual([], release.prod_firebase(self.dir, package, services("zangar-prod")))
        self.assertIn("zangar-prod", self.config.read_text())


if __name__ == "__main__":
    unittest.main()
