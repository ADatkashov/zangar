import json
import os
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(__file__))
import firebase_defines as fd  # noqa: E402

DOC = {
    "project_info": {"project_number": "1234567890", "project_id": "demo-dev"},
    "client": [
        {"client_info": {"mobilesdk_app_id": "1:1:android:aa", "android_client_info": {"package_name": "kz.zangar.zangar_client"}}, "api_key": [{"current_key": "KEY-A"}]},
        {"client_info": {"mobilesdk_app_id": "1:1:android:bb", "android_client_info": {"package_name": "kz.zangar.zangar_pro"}}, "api_key": [{"current_key": "KEY-B"}]},
    ],
}


class FirebaseDefinesTest(unittest.TestCase):
    def test_extracts_the_client_of_the_requested_package(self):
        d, why = fd.extract(json.dumps(DOC), "kz.zangar.zangar_pro")
        self.assertEqual(why, "ok")
        self.assertEqual(d["ZANGAR_FIREBASE_APP_ID"], "1:1:android:bb")
        self.assertEqual(d["ZANGAR_FIREBASE_API_KEY"], "KEY-B")
        self.assertEqual(d["ZANGAR_FIREBASE_PROJECT_ID"], "demo-dev")
        self.assertEqual(d["ZANGAR_FIREBASE_SENDER_ID"], "1234567890")

    def test_wrong_package_missing_or_broken_secret_leaves_push_off(self):
        self.assertIsNone(fd.extract(json.dumps(DOC), "kz.zangar.zangar_control")[0])
        self.assertIsNone(fd.extract("", "kz.zangar.zangar_pro")[0])
        self.assertIsNone(fd.extract("not json", "kz.zangar.zangar_pro")[0])
        self.assertIsNone(fd.extract("{}", "kz.zangar.zangar_pro")[0])

    def test_cli_writes_defines_to_the_env_file_and_masks_values_on_stdout(self):
        with tempfile.NamedTemporaryFile("r+", suffix=".env") as env:
            r = subprocess.run([sys.executable, "-I", fd.__file__, "kz.zangar.zangar_client", env.name], capture_output=True, text=True,
                               env={"GOOGLE_SERVICES_JSON": json.dumps(DOC), "PATH": os.environ.get("PATH", "")})
            self.assertEqual(r.returncode, 0)
            self.assertIn("::add-mask::KEY-A", r.stdout)
            self.assertNotIn("KEY-A", env.read().replace("--dart-define=ZANGAR_FIREBASE_API_KEY=KEY-A", ""))
            env.seek(0)
            self.assertIn("--dart-define=ZANGAR_FIREBASE_APP_ID=1:1:android:aa", env.read())

    def test_cli_never_fails_the_build_when_the_secret_is_absent(self):
        with tempfile.NamedTemporaryFile("r+", suffix=".env") as env:
            r = subprocess.run([sys.executable, "-I", fd.__file__, "kz.zangar.zangar_client", env.name], capture_output=True, text=True,
                               env={"PATH": os.environ.get("PATH", "")})
            self.assertEqual(r.returncode, 0)
            self.assertIn("::warning::", r.stdout)
            self.assertEqual(env.read(), "FIREBASE_DEFINES=\n")


if __name__ == "__main__":
    unittest.main()
