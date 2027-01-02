"""The required CI gate trusts workflow path filters; these tests prove them against the derived dependency graph."""
import fnmatch
import unittest
from pathlib import Path

from scripts.ci import graph
from scripts.ci.graph import pull_request_filter
from scripts.required_ci_workflows import load_workflows, path_matches, required_workflows

# Real gaps in workflows owned by other CI streams (app and iOS pipelines). Each entry is a fix that is still owed;
# delete it when the filter covers the path (test_known_gaps_are_still_gaps fails until then).
KNOWN_GAPS = {
    "control-app.yml": {
        "services/home-services/gradlew",  # the web job builds the BFF with this wrapper
        "services/home-services/gradle/wrapper/*",
        "services/feature-flags/api/openapi.yaml",  # lib/config.dart consumes feature flags
        "docs/control/captures/ctrl-access-denied-light.png",  # golden read by access_golden_test.dart
    },
}
REPO = graph.Repo()
WORKFLOWS = load_workflows()
GAPS = graph.missing_inputs(REPO, WORKFLOWS)
INPUTS = {name: graph.workflow_inputs(REPO, name, wf) for name, wf in graph.filtered_workflows(WORKFLOWS).items()}


def known(name, path):
    return any(fnmatch.fnmatch(path, pattern) for pattern in KNOWN_GAPS.get(name, ()))


def required(*paths):
    return set(required_workflows(WORKFLOWS, list(paths)))


class PathFilterCompletenessTest(unittest.TestCase):
    def test_every_filter_covers_what_its_workflow_reads(self):
        missing = {f"{n}: {p} ({why})" for n, gaps in GAPS.items() for p, why in gaps.items() if not known(n, p)}
        self.assertEqual(set(), missing, "add the path to the workflow filter (python scripts/ci/graph.py check)")

    def test_known_gaps_are_still_gaps(self):
        stale = {(n, pattern) for n, patterns in KNOWN_GAPS.items() for pattern in patterns
                 if not any(fnmatch.fnmatch(p, pattern) for p in GAPS.get(n, {}))}
        self.assertEqual(set(), stale, "fixed: remove from KNOWN_GAPS")

    def test_push_and_pull_request_filters_agree(self):
        different = []
        for name, workflow in graph.filtered_workflows(WORKFLOWS).items():
            push = (workflow.get(True, workflow.get("on")) or {}).get("push")
            if name == "ios.yml":  # owner decision 2026-12-31: app changes are built on main only, not before merge
                self.assertLess(set(pull_request_filter(workflow)["paths"]), set(push["paths"]))
                continue
            if push and push.get("paths") != pull_request_filter(workflow)["paths"]:
                different.append(name)
        self.assertEqual([], different)


class GraphDerivationTest(unittest.TestCase):
    """The analysis itself must keep seeing the edges it exists for."""

    def assert_reads(self, workflow, *paths):
        for path in paths:
            self.assertIn(path, INPUTS[workflow], f"{workflow} no longer derives {path}")

    def test_transitive_pubspec_dependencies(self):
        self.assertIn("packages/zangar_identity", REPO.transitive_deps("apps/zangar_client"))
        self.assertIn("packages/zangar_realtime", REPO.transitive_deps("packages/zangar_chat"))
        self.assert_reads("app-lock-package.yml", "packages/zangar_design/pubspec.yaml",
                          "packages/zangar_identity/pubspec.yaml")

    def test_gradle_and_relative_references(self):
        self.assert_reads("client-app.yml", "scripts/android/release-signing.gradle", "scripts/emulator-smoke.sh",
                          ".github/dev.env", "packages/zangar_chat/test/support/fake_chat_api.dart")
        self.assert_reads("home-services.yml", "docs/database/PARTITIONING.md")

    def test_dockerfile_copy_and_composite_actions(self):
        self.assert_reads("identity-image.yml", "platform/identity/keycloak/Dockerfile",
                          "platform/identity/.dockerignore")
        self.assertNotIn("platform/identity/keycloak/realms/realm.json", INPUTS["identity-image.yml"])
        self.assert_reads("identity-extended.yml", "platform/identity/scripts/local-up.sh",
                          "platform/identity/local/compose.yml", "templates/spring-service/build.gradle")

    def test_contracts_and_declared_inputs(self):
        self.assert_reads("business-app.yml", "services/beauty/api/openapi.yaml",
                          "services/home-services/api/openapi.yaml")
        self.assert_reads("control-web-identity.yml", "platform/identity/keycloak/realms/realm.json")
        self.assert_reads("database-dr.yml", "services/beauty/src/main/resources/ops/runtime-grants.sql")

    def test_declared_and_exempt_entries_point_at_real_files(self):
        for path in graph.DECLARED:
            self.assertIn(path, REPO.files)
        for (workflow, pattern), reason in graph.EXEMPT.items():
            self.assertIn(workflow, WORKFLOWS)
            self.assertTrue(reason)
            self.assertTrue(any(fnmatch.fnmatch(f, pattern) for f in REPO.files), pattern)


class SmartSelectionTest(unittest.TestCase):
    APPS = {"client-app.yml", "business-app.yml", "pro-app.yml", "control-app.yml"}

    def test_docs_only_changes_start_no_app_or_native_build(self):
        # Markdown inside apps/ still starts that app's Android pipeline (app workflows belong to another stream).
        native = self.APPS | {"ios.yml", "identity-image.yml", "home-services-image.yml", "beauty-image.yml"}
        for path in ("README.md", "docs/ci-cd/SMART_CI.md", "services/home-services/README.md",
                     "services/beauty/README.md", "platform/identity/docs/runbooks.md"):
            self.assertFalse(required(path) & native, path)
        self.assertNotIn("ios.yml", required("apps/zangar_client/README.md"))

    def test_identity_and_security_changes_fan_out(self):
        self.assertIn("identity.yml", required("platform/identity/contract/token-contract.md"))
        self.assertTrue({"identity.yml", "identity-extended.yml", "template.yml"} <= required(
            "templates/spring-service/src/main/java/com/zangar/reference/security/JwtValidation.java"))
        self.assertTrue({"identity.yml", "identity-image.yml", "identity-extended.yml"} <= required(
            "platform/identity/sms-otp/build.gradle"))
        self.assertTrue({"client-app.yml", "business-app.yml", "pro-app.yml", "control-app.yml", "identity.yml",
                         "app-lock-package.yml", "phone-signin-package.yml"}
                        <= required("packages/zangar_identity/lib/zangar_identity.dart"))

    def test_impact_falls_back_to_everything_for_unknown_paths(self):
        result = graph.impact(REPO, WORKFLOWS, ["brand-new-component/main.rs"])
        self.assertTrue(result["full"])
        self.assertEqual(sorted(n for n, wf in WORKFLOWS.items() if pull_request_filter(wf) is not None),
                         result["workflows"])
        self.assertTrue(graph.impact(REPO, WORKFLOWS, [])["full"])

    def test_impact_of_a_known_change_is_selective(self):
        result = graph.impact(REPO, WORKFLOWS, ["services/beauty/src/main/resources/application.yml"])
        self.assertFalse(result["full"])
        self.assertIn("beauty.yml", result["workflows"])
        self.assertNotIn("home-services.yml", result["workflows"])


class ConcurrencyAndCacheTest(unittest.TestCase):
    APP_PIPELINES = {"client-app.yml", "business-app.yml", "pro-app.yml", "control-app.yml", "ios.yml"}
    # Cancel by ref: a newer drill on the same ref supersedes the older one (owned by the database workstream).
    OTHER_OWNERS = APP_PIPELINES | {"architecture.yml", "secret-scan.yml", "database-dr.yml"}

    def test_superseded_pr_runs_are_cancelled_and_other_runs_never_are(self):
        for name, workflow in WORKFLOWS.items():
            if pull_request_filter(workflow) is None or name in self.OTHER_OWNERS or "paths" not in (
                    pull_request_filter(workflow) or {}):
                continue
            concurrency = workflow.get("concurrency") or {}
            self.assertIn("github.run_id", concurrency.get("group", ""), name)
            self.assertEqual("${{ github.event_name == 'pull_request' }}", concurrency.get("cancel-in-progress"), name)

    def test_publish_jobs_read_no_build_cache(self):
        for path in Path(".github/workflows").glob("*-image.yml"):
            publish = WORKFLOWS[path.name]["jobs"]["publish"]
            for step in publish["steps"]:
                self.assertFalse({"cache-from", "cache-to"} & set(step.get("with") or {}), path.name)
                self.assertNotIn("actions/cache", step.get("uses", ""), path.name)


if __name__ == "__main__":
    unittest.main()
