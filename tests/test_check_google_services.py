import json
import pathlib
import plistlib
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent.parent / "scripts"))
import check_google_services as subject  # noqa: E402


class CheckGoogleServicesTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = pathlib.Path(self.temp.name)

    def android(self, project="dev"):
        path = self.root / "apps/zangar_client/android/app/google-services.json"
        path.parent.mkdir(parents=True)
        client = {"client_info": {"android_client_info": {"package_name": "kz.zangar.zangar_client"}}}
        path.write_text(json.dumps({"project_info": {"project_id": project}, "client": [client]}))

    def ios(self, bundle="kz.zangar.client.dev", project="dev", **extra):
        path = self.root / "apps/zangar_client/ios/Runner/GoogleService-Info.plist"
        path.parent.mkdir(parents=True)
        path.write_bytes(plistlib.dumps({"BUNDLE_ID": bundle, "PROJECT_ID": project, **extra}))

    def test_missing_files_are_not_fatal(self):
        self.assertEqual([], subject.check(self.root))

    def test_matching_android_and_ios_configs_pass(self):
        self.android()
        self.ios()
        self.assertEqual([], subject.check(self.root))

    def test_wrong_bundle_id_fails(self):
        self.ios(bundle="kz.zangar.zangar_client")
        self.assertIn("is not kz.zangar.client.dev", subject.check(self.root)[0])

    def test_ios_project_must_match_android(self):
        self.android()
        self.ios(project="prod")
        self.assertIn("different Firebase projects", subject.check(self.root)[0])

    def test_private_key_fails(self):
        self.ios(private_key="x")
        self.assertIn("service-account material", subject.check(self.root)[0])

    def test_malformed_plist_fails(self):
        path = self.root / "apps/zangar_client/ios/Runner/GoogleService-Info.plist"
        path.parent.mkdir(parents=True)
        path.write_text("not a plist")
        self.assertIn("unreadable", subject.check(self.root)[0])


if __name__ == "__main__":
    unittest.main()
