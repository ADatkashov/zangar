"""Pull requests build the DEV APK only for Android, dependency and pipeline changes."""
import unittest
from pathlib import Path

import yaml

from scripts.ci.needs_apk import needed


class NeedsApkTest(unittest.TestCase):
    def test_dart_only_changes_wait_for_main(self):
        self.assertFalse(needed(["apps/zangar_pro/lib/main.dart", "packages/zangar_design/lib/x.dart",
                                 "services/beauty/api/openapi.yaml"]))

    def test_android_dependency_and_pipeline_changes_still_build(self):
        for path in ("apps/zangar_client/android/app/build.gradle", "apps/zangar_pro/pubspec.lock",
                     "packages/zangar_push/pubspec.yaml", "packages/zangar_device/android/build.gradle",
                     ".github/workflows/control-app.yml", "scripts/emulator-smoke.sh", "scripts/ci/needs_apk.py"):
            self.assertTrue(needed(["apps/zangar_pro/lib/main.dart", path]), path)

    def test_every_app_pipeline_gates_only_the_apk_on_it(self):
        for app in ("client", "business", "pro", "control"):
            jobs = yaml.safe_load(Path(f".github/workflows/{app}-app.yml").read_text())["jobs"]
            self.assertEqual("needs.test.outputs.apk == 'true'", jobs["apk"]["if"], app)
            self.assertEqual("apk", jobs["emulator"]["needs"], app)
            self.assertNotIn("if", jobs["test"], app)


if __name__ == "__main__":
    unittest.main()
