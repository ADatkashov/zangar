"""The macOS matrix is sharded to save runners without losing any app or check."""
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

import yaml

from scripts.ios.affected_apps import APPS, PACKAGE_USERS, affected, shards

ROOT = Path(__file__).resolve().parents[1]


class ShardTest(unittest.TestCase):
    def test_every_app_is_in_exactly_one_shard_of_at_most_two(self):
        for count in range(len(APPS) + 1):
            apps = list(APPS[:count])
            result = shards(apps, 2)
            self.assertEqual(apps, [app for shard in result for app in shard.split()])
            self.assertLessEqual(len(result), 2)
            self.assertTrue(all(1 <= len(shard.split()) <= 2 for shard in result))

    def test_recovery_script_is_not_a_build_input(self):
        self.assertEqual([], affected(["scripts/ios/runner_recovery.py"]))
        self.assertEqual(list(APPS), affected(["scripts/ios/build_app.sh"]))

    def test_package_selection_matches_the_pubspecs(self):
        def path_dependencies(directory, seen):
            spec = yaml.safe_load((directory / "pubspec.yaml").read_text())
            for section in ("dependencies", "dependency_overrides"):
                for value in (spec.get(section) or {}).values():
                    if isinstance(value, dict) and "path" in value:
                        child = (directory / value["path"]).resolve()
                        if child.name not in seen:
                            seen.add(child.name)
                            path_dependencies(child, seen)
            return seen

        used = {app: path_dependencies(ROOT / "apps" / f"zangar_{app}", set()) for app in APPS}
        for package in sorted(set().union(*used.values())):
            users = [app for app in APPS if package in used[app]]
            self.assertEqual(users, affected([f"packages/{package}/lib/a.dart"]), package)
        self.assertLessEqual(set(PACKAGE_USERS), set().union(*used.values()))

    def test_files_the_ios_build_never_reads(self):
        self.assertEqual([], affected(["packages/zangar_push/test/a_test.dart",
                                       "packages/zangar_design/example/lib/main.dart",
                                       "packages/zangar_app_lock/android/build.gradle",
                                       "services/home-services/api/openapi.yaml"]))
        self.assertEqual(list(APPS), affected(["packages/zangar_design/fonts/a.ttf"]))

    def test_workflow_runs_every_mandatory_check_for_each_app(self):
        workflow = (ROOT / ".github/workflows/ios.yml").read_text()
        self.assertIn('bash scripts/ios/build_app.sh "$app"', workflow)
        self.assertIn("--shard-size 2", workflow)
        self.assertNotIn("continue-on-error", workflow)
        script = (ROOT / "scripts/ios/build_app.sh").read_text()
        for check in ("--release --no-codesign", "CFBundleIdentifier", "--simulator --debug", "sim_smoke.sh"):
            self.assertIn(check, script)

    def test_a_failing_app_fails_the_job_but_the_other_is_still_built(self):
        workflow = (ROOT / ".github/workflows/ios.yml").read_text()
        step = workflow.split("          SHARD: ${{ matrix.shard }}\n        run: |\n")[1].split("      - uses:")[0]
        with tempfile.TemporaryDirectory() as tmp:
            fake = Path(tmp, "scripts/ios/build_app.sh")
            fake.parent.mkdir(parents=True)
            fake.write_text('echo "built $1"; test "$1" != client\n')
            done = subprocess.run(["bash", "-eo", "pipefail", "-c", step], cwd=tmp, capture_output=True, text=True,
                                  env={**os.environ, "SHARD": "client business"})
        self.assertEqual(1, done.returncode)
        self.assertIn("built business", done.stdout)


if __name__ == "__main__":
    unittest.main()
