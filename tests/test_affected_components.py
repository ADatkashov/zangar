from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

from scripts.affected_components import affected, affected_for_diff

SERVICES = {"identity":{"dependencies":[]}, "taxi":{"dependencies":["identity"]}, "food":{"dependencies":["identity"]}}

class AffectedTest(unittest.TestCase):
    def test_taxi_does_not_select_food(self):
        result = affected(["services/taxi/src/Main.java"], SERVICES)
        self.assertIn("taxi", result)
        self.assertNotIn("food", result)
    def test_identity_selects_consumers(self):
        self.assertTrue(set(SERVICES).issubset(affected(["services/identity/src/Main.java"], SERVICES)))
    def test_unknown_path_fails_broad(self):
        self.assertTrue(set(SERVICES).issubset(affected(["unknown.txt"], SERVICES)))
    def test_app_only(self):
        self.assertEqual(["app:client"], affected(["apps/client/lib/main.dart"], SERVICES))
        for app in ("client", "business", "pro", "control"):
            with self.subTest(app=app):
                self.assertEqual([f"app:{app}"], affected([f"apps/zangar_{app}/lib/main.dart"], SERVICES))

    def test_shared_design_selects_all_apps(self):
        self.assertEqual(
            ["app:business", "app:client", "app:control", "app:pro"],
            affected(["packages/zangar_design/lib/src/theme.dart"], SERVICES),
        )
    def test_docs_only(self):
        self.assertEqual([], affected(["README.md"], SERVICES))
    def test_multiple_changes(self):
        result = affected(["services/taxi/a", "services/food/b"], SERVICES)
        self.assertIn("taxi", result)
        self.assertIn("food", result)


class GitDiffTest(unittest.TestCase):
    def test_push_pr_and_missing_history(self):
        with TemporaryDirectory() as directory:
            def git(*args):
                return subprocess.check_output(
                    ["git", "-C", directory, *args], text=True, stderr=subprocess.PIPE
                ).strip()

            def commit(path):
                file = Path(directory, path)
                file.parent.mkdir(parents=True, exist_ok=True)
                file.write_text(path, encoding="utf-8")
                git("add", path)
                git("commit", "-m", path)
                return git("rev-parse", "HEAD")

            git("init")
            git("config", "user.name", "ZANGAR Tests")
            git("config", "user.email", "tests@example.invalid")
            root = commit("README.md")
            base = commit("services/food/source")
            git("checkout", "--detach", root)
            head = commit("services/taxi/source")
            real_run = subprocess.run

            def run_in_repo(*args, **kwargs):
                return real_run(*args, cwd=directory, **kwargs)

            with patch("scripts.affected_components.subprocess.run", side_effect=run_in_repo):
                self.assertEqual(
                    affected(["services/taxi/source"], SERVICES),
                    affected_for_diff(base, head, SERVICES, merge_base=True),
                )
                self.assertEqual(
                    affected(["services/taxi/source", "services/food/source"], SERVICES),
                    affected_for_diff(base, head, SERVICES),
                )
                self.assertEqual(
                    affected(["unknown"], SERVICES),
                    affected_for_diff("0" * 40, head, SERVICES),
                )


class PlatformIdentityTest(unittest.TestCase):
    S = {"identity": {"kind": "platform", "dependencies": []},
         "taxi": {"kind": "business", "dependencies": ["identity"]},
         "food": {"kind": "business", "dependencies": []}}

    def test_identity_change_is_isolated(self):
        self.assertEqual(["identity"], affected(["platform/identity/keycloak/Dockerfile"], self.S))

    def test_identity_contract_change_selects_consumers_and_apps(self):
        result = affected(["platform/identity/contract/token-contract.md"], self.S)
        self.assertIn("taxi", result)
        self.assertIn("app:client", result)

    def test_business_change_does_not_select_identity(self):
        self.assertNotIn("identity", affected(["services/food/src/Main.java"], self.S))

    def test_unlisted_platform_path_stays_conservative(self):
        self.assertIn("taxi", affected(["platform/other/x"], self.S))


class PlatformLibraryTest(unittest.TestCase):
    S = {"feature-flags": {"dependencies": []}, "beauty": {"dependencies": ["feature-flags"]},
         "food": {"dependencies": []}}

    def test_routing_library_selects_itself_and_its_compiling_service(self):
        result = affected(["platform/db-routing/src/main/java/X.java"], self.S)
        self.assertLessEqual({"db-routing", "feature-flags", "beauty"}, set(result))
        self.assertNotIn("food", result)


class SharedSdkTest(unittest.TestCase):
    def test_identity_sdk_selects_the_four_apps_only(self):
        S = {"identity": {"kind": "platform", "dependencies": []}, "taxi": {"kind": "business", "dependencies": []}}
        r = affected(["packages/zangar_identity/lib/src/session.dart"], S)
        self.assertEqual(["app:business", "app:client", "app:control", "app:pro"], r)
