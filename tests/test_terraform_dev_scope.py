import importlib.util
import pathlib
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parent.parent / "infrastructure" / "scripts" / "terraform_dev_scope.py"
spec = importlib.util.spec_from_file_location("terraform_dev_scope", SCRIPT)
scope = importlib.util.module_from_spec(spec)
spec.loader.exec_module(scope)

HS_STATE = ['module.neon.neon_project.this', 'module.render["home-services"].render_web_service.this']
BOTH_STATE = HS_STATE + ['module.render["beauty"].render_web_service.this']
TAG = "sha-" + "a" * 40


def change(address, *actions):
    return {"address": address, "change": {"actions": list(actions)}}


class DeployedBackendsTest(unittest.TestCase):
    def test_existing_services_are_kept_when_inputs_are_off(self):
        self.assertEqual(["home-services"], list(scope.deployed_backends(HS_STATE, {})))
        self.assertEqual(["home-services", "beauty"], list(scope.deployed_backends(BOTH_STATE, {})))

    def test_enabling_beauty_keeps_home_services(self):
        got = scope.deployed_backends(HS_STATE, {"BEAUTY_FREE": "true", "BEAUTY_TAG": TAG})
        self.assertEqual(TAG, got["beauty"]["image_tag"])
        self.assertIn("home-services", got)

    def test_nothing_is_added_when_nothing_exists_or_is_requested(self):
        self.assertEqual({}, scope.deployed_backends([], {"HS_FREE": "false", "BEAUTY_FREE": "false"}))

    def test_a_new_beauty_service_needs_a_published_tag(self):
        with self.assertRaises(ValueError):
            scope.deployed_backends(HS_STATE, {"BEAUTY_FREE": "true", "BEAUTY_TAG": "bootstrap"})

    def test_enabling_feature_flags_keeps_the_existing_services(self):
        got = scope.deployed_backends(BOTH_STATE, {"FLAGS_FREE": "true", "FLAGS_TAG": TAG})
        self.assertEqual(["home-services", "beauty", "feature-flags"], list(got))
        self.assertEqual("ghcr.io/adatkashov/zangar-feature-flags", got["feature-flags"]["image_url"])

    def test_a_new_feature_flags_service_needs_a_published_tag(self):
        with self.assertRaises(ValueError):
            scope.deployed_backends(BOTH_STATE, {"FLAGS_FREE": "true"})

    def test_platform_core_is_added_only_on_request_and_needs_a_published_tag(self):
        self.assertNotIn("platform-core", scope.deployed_backends(BOTH_STATE, {"CORE_FREE": "false"}))
        with self.assertRaises(ValueError):
            scope.deployed_backends(BOTH_STATE, {"CORE_FREE": "true"})
        got = scope.deployed_backends(BOTH_STATE, {"CORE_FREE": "true", "CORE_TAG": TAG})
        self.assertEqual("ghcr.io/adatkashov/zangar-platform-core", got["platform-core"]["image_url"])
        plan = {"resource_changes": [change('module.render["platform-core"].render_web_service.this', "create")]}
        self.assertEqual([], scope.violations(plan, {"CORE_FREE": "true"}))
        self.assertEqual(1, len(scope.violations(plan, {})))

    def test_unknown_service_in_state_fails_closed(self):
        with self.assertRaises(ValueError):
            scope.deployed_backends(['module.render["other"].render_web_service.this'], {})


class GuardTest(unittest.TestCase):
    ON = {"BEAUTY_FREE": "true"}

    def test_creating_beauty_resources_is_allowed(self):
        plan = {"resource_changes": [
            change('module.render["beauty"].render_web_service.this', "create"),
            change('module.database["beauty"].neon_database.this', "create"),
            change('module.neon_isolated["beauty"].neon_project.this', "create"),
            change('module.render["home-services"].render_web_service.this', "no-op")]}
        self.assertEqual([], scope.violations(plan, self.ON))

    def test_destroy_update_replace_and_foreign_resources_are_refused(self):
        for item in (change('module.render["home-services"].render_web_service.this', "delete"),
                     change('module.render["beauty"].render_web_service.this', "delete"),
                     change('module.render["beauty"].render_web_service.this', "delete", "create"),
                     change('module.neon_isolated["beauty"].neon_project.this', "update"),
                     change('module.neon.neon_project.this', "create"),
                     change('module.render["home-services"].render_web_service.this', "create")):
            self.assertEqual(1, len(scope.violations({"resource_changes": [item]}, self.ON)), item)

    def test_creating_feature_flags_and_platform_db_is_allowed(self):
        plan = {"resource_changes": [
            change('module.render["feature-flags"].render_web_service.this', "create"),
            change('module.database["platform"].neon_role.migration_owner', "create"),
            change('module.neon_isolated["platform"].neon_project.this', "create")]}
        self.assertEqual([], scope.violations(plan, {"FLAGS_FREE": "true"}))
        self.assertEqual(1, len(scope.violations(plan, {})))

    def test_a_separate_feature_flags_database_is_refused(self):
        for module in ("database", "neon_isolated"):
            plan = {"resource_changes": [change(f'module.{module}["feature-flags"].neon_database.this', "create")]}
            self.assertEqual(1, len(scope.violations(plan, {"FLAGS_FREE": "true"})), module)

    def test_render_creation_needs_its_input(self):
        plan = {"resource_changes": [change('module.render["beauty"].render_web_service.this', "create")]}
        self.assertEqual(1, len(scope.violations(plan, {})))


if __name__ == "__main__":
    unittest.main()
