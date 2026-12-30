import importlib.util
import unittest
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("workflow_policy", ROOT / "scripts/ci/workflow_policy.py")
policy = importlib.util.module_from_spec(spec)
spec.loader.exec_module(policy)

SHA = "a" * 40


def rules(text):
    return {rule for rule, _ in policy.check_workflow(yaml.safe_load(text))}


def workflow(step="{run: echo ok}", on="pull_request", job="", permissions="{contents: read}"):
    return f"""
on: {on}
permissions: {permissions}
jobs:
  j:
    runs-on: ubuntu-latest
    timeout-minutes: 5
{job}
    steps:
      - {step}
"""


class SecretScanWorkflowTest(unittest.TestCase):
    def test_required_check_name_full_history_and_scheduled_audit(self):
        workflow = yaml.safe_load((ROOT / ".github/workflows/secret-scan.yml").read_text())
        triggers = workflow[True]
        self.assertIn("schedule", triggers)
        self.assertIsNone(triggers["pull_request"], "the scan must not be path or branch filtered")
        job = workflow["jobs"]["gitleaks"]
        self.assertNotIn("name", job)
        self.assertNotIn("if", job)
        self.assertEqual(0, job["steps"][0]["with"]["fetch-depth"])
        self.assertIn("--mode pr", job["steps"][-1]["run"])


class PolicyTest(unittest.TestCase):
    def test_the_repository_complies(self):
        violations, _ = policy.check(ROOT)
        self.assertEqual([], violations)

    def test_a_clean_workflow_passes(self):
        self.assertEqual(set(), rules(workflow(f"{{uses: 'actions/checkout@{SHA}'}}")))

    def test_unpinned_actions(self):
        for reference in ("actions/checkout@v4", "a/b@main", "docker://alpine:3", "a/b@abc1234"):
            self.assertEqual({"pinned"}, rules(workflow(f"{{uses: '{reference}'}}")), reference)

    def test_permissions(self):
        self.assertIn("permissions", rules(workflow(permissions="write-all")))
        self.assertIn("permissions", rules(workflow(permissions="{contents: write}", on="push")))
        missing = workflow().replace("permissions: {contents: read}\n", "")
        self.assertIn("permissions", rules(missing))

    def test_untrusted_expansion_in_scripts(self):
        for expression in ("github.head_ref", "github.event.pull_request.title", "github.event.comment.body",
                           "format('{0}', github.event.pull_request.head.ref)"):
            step = f"{{run: 'echo ${{{{ {expression.replace(chr(39), chr(39) * 2)} }}}}'}}"
            self.assertIn("injection", rules(workflow(step)), expression)
        dispatch = "{workflow_dispatch: {inputs: {tag: {type: string}, app: {type: choice}}}}"
        self.assertIn("injection", rules(workflow("{run: 'echo ${{ inputs.tag }}'}", on=dispatch)))
        self.assertEqual(set(), rules(workflow("{run: 'echo ${{ inputs.app }}'}", on=dispatch)))
        self.assertEqual(set(), rules(workflow("{run: 'echo \"$T\"', env: {T: '${{ github.head_ref }}'}}")))

    def test_composite_action_inputs_are_untrusted(self):
        action = {"inputs": {"cmd": {}}, "runs": {"steps": [{"run": "${{ inputs.cmd }}", "shell": "bash"}]}}
        self.assertEqual(["injection"], [rule for rule, _ in policy.check_action(action)])

    def test_privileged_triggers(self):
        checkout = f"{{uses: 'actions/checkout@{SHA}', with: {{ref: '${{{{ github.event.pull_request.head.sha }}}}'}}}}"
        self.assertIn("target", rules(workflow(checkout, on="pull_request_target")))
        head = checkout.replace("pull_request.head.sha", "workflow_run.head_sha")
        self.assertIn("target", rules(workflow(head, on="workflow_run")))

    def test_secrets_stay_out_of_pull_request_jobs(self):
        step = "{run: x, env: {K: '${{ secrets.RENDER_API_KEY }}'}}"
        self.assertIn("pr-secrets", rules(workflow(step)))
        self.assertEqual(set(), rules(workflow(step, job="    if: github.event_name == 'workflow_dispatch'")))
        self.assertEqual(set(), rules(workflow(step, on="push")))
        self.assertEqual(set(), rules(workflow("{run: x, env: {K: '${{ secrets.GITHUB_TOKEN }}'}}")))
        self.assertIn("pr-secrets", rules(workflow(job="    permissions: {packages: write}")))

    def test_timeouts_and_soft_failures(self):
        self.assertIn("timeout", rules(workflow().replace("    timeout-minutes: 5\n", "")))
        self.assertIn("soft-fail", rules(workflow("{run: x, continue-on-error: true}")))
        self.assertIn("soft-fail", rules(workflow(job="    continue-on-error: true")))


if __name__ == "__main__":
    unittest.main()
