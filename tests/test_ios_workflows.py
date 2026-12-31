"""Static safety rules of the iOS pipelines (PyYAML only, no network)."""
import re
import unittest
from pathlib import Path

import yaml

from scripts.ios import runner_recovery
from scripts.required_ci_workflows import required_workflows, load_workflows

DIR = Path(".github/workflows")
APPLE_SECRETS = re.compile(r"secrets\.(APPLE_|ASC_|IOS_)")
SIGNING = ("ios-testflight-dev.yml", "ios-testflight-prod.yml")


def load(name):
    workflow = yaml.safe_load((DIR / name).read_text())
    workflow["on"] = workflow.pop(True, workflow.get("on"))
    return workflow


class IosWorkflowSafetyTest(unittest.TestCase):
    def test_apple_secrets_only_in_environment_protected_testflight_jobs(self):
        for path in DIR.glob("*.yml"):
            text = path.read_text()
            if path.name not in SIGNING:
                self.assertIsNone(APPLE_SECRETS.search(text), path.name)
                continue
            environment = "testflight-dev" if path.name.endswith("dev.yml") else "testflight-prod"
            for job_name, job in load(path.name)["jobs"].items():
                if APPLE_SECRETS.search(yaml.safe_dump(job)):
                    self.assertEqual(environment, job.get("environment"), f"{path.name}:{job_name}")

    def test_no_app_store_submission_anywhere(self):
        files = [*DIR.glob("ios*.yml"), *Path("scripts/ios").glob("*.*")]
        forbidden = re.compile(r"appStoreVersionSubmissions|reviewSubmissions|appStoreVersions|betaAppReview"
                               r"|submit_for_review|deliver\b|upload_to_app_store", re.I)
        for path in files:
            self.assertIsNone(forbidden.search(path.read_text()), str(path))

    def test_dev_has_fork_guard_and_is_never_triggered_by_pull_requests(self):
        workflow = load("ios-testflight-dev.yml")
        self.assertEqual({"workflow_run", "workflow_dispatch"}, set(workflow["on"]))
        guard = workflow["jobs"]["gate"]["if"]
        for condition in ("conclusion == 'success'", "workflow_run.event == 'push'", "head_branch == 'main'",
                          "head_repository.full_name == github.repository", "github.ref == 'refs/heads/main'"):
            self.assertIn(condition, guard)
        for name, job in workflow["jobs"].items():
            if name != "gate":
                self.assertIn("gate", job["needs"] if isinstance(job["needs"], list) else [job["needs"]])
        names = {load(f"{app}-app.yml")["name"] for app in ("client", "business", "pro", "control")}
        self.assertEqual(names, set(workflow["on"]["workflow_run"]["workflows"]))

    def test_prod_is_manual_and_confirmed(self):
        workflow = load("ios-testflight-prod.yml")
        self.assertEqual({"workflow_dispatch"}, set(workflow["on"]))
        self.assertTrue(workflow["on"]["workflow_dispatch"]["inputs"]["confirm"]["required"])
        text = (DIR / "ios-testflight-prod.yml").read_text()
        self.assertIn('test "$CONFIRM" = UPLOAD-PROD', text)
        self.assertIn("prod_config.py check", text)
        self.assertNotIn("onrender.com", text)

    def test_signed_ipa_is_never_an_artifact(self):
        for name in SIGNING:
            self.assertNotIn("upload-artifact", (DIR / name).read_text())

    def test_cleanup_always_runs(self):
        for name in SIGNING:
            last = load(name)["jobs"]["publish"]["steps"][-1]
            self.assertEqual("always()", last["if"])
            self.assertIn("cleanup", last["run"])

    def test_dev_endpoints_match_the_android_jobs(self):
        # Android reads .github/dev.env; the iOS workflows still write the same values as fallbacks.
        lines = (DIR.parent / "dev.env").read_text().splitlines()
        shared = dict(line.split("=", 1) for line in lines if line and not line.startswith("#"))
        for name in ("ios.yml", "ios-testflight-dev.yml"):
            text = (DIR / name).read_text()
            for key in ("IDENTITY_ISSUER", "HOME_SERVICES_URL"):
                self.assertIn(f"vars.{key} || '{shared[key]}'", text, name)

    def test_only_the_runner_recovery_may_write_actions(self):
        for path in DIR.glob("ios*.yml"):
            workflow = load(path.name)
            grants = [workflow.get("permissions", {}), *(j.get("permissions", {}) for j in workflow["jobs"].values())]
            writes = {k for grant in grants for k, v in grant.items() if v == "write"}
            self.assertEqual({"actions"} if path.name == "ios-runner-recovery.yml" else set(), writes, path.name)

    def test_runner_recovery_follows_only_own_ios_builds(self):
        workflow = load("ios-runner-recovery.yml")
        self.assertEqual({"workflow_run"}, set(workflow["on"]))
        self.assertEqual([load("ios.yml")["name"]], workflow["on"]["workflow_run"]["workflows"])
        guard = workflow["jobs"]["recover"]["if"]
        for condition in ("workflow_run.event == 'push'", "head_branch == 'main'",
                          "workflow_run.event == 'pull_request'", "head_repository.full_name == github.repository"):
            self.assertIn(condition, guard)

    def test_dev_gate_run_title_carries_the_judged_commit(self):
        workflow = load("ios-testflight-dev.yml")
        self.assertIn("github.event.workflow_run.head_sha || github.sha", workflow["run-name"])
        self.assertEqual(runner_recovery.GATE_JOB, workflow["jobs"]["gate"]["name"])

    def test_app_changes_need_ios_only_after_merge(self):
        # Owner decision 2026-12-31. Restore the pull request requirement before TestFlight is set up.
        workflows = load_workflows()
        for path in ("apps/zangar_pro/ios/Runner/Info.plist", "packages/zangar_push/pubspec.yaml"):
            self.assertNotIn("ios.yml", required_workflows(workflows, [path]))
            self.assertIn("ios.yml", required_workflows(workflows, [path], event="push"))
        self.assertNotIn("ios.yml",
                         required_workflows(workflows, ["apps/zangar_pro/android/build.gradle"], event="push"))

    def test_ci_gate_still_requires_ios_build_for_changes_to_the_ios_pipeline(self):
        workflows = load_workflows()
        for path in (".github/workflows/ios.yml", "scripts/ios/affected_apps.py",
                     ".github/actions/ios-flutter-setup/action.yml"):
            self.assertIn("ios.yml", required_workflows(workflows, [path]))


if __name__ == "__main__":
    unittest.main()
