import datetime
import re
import unittest
from pathlib import Path

import yaml

WORKFLOWS = sorted(Path(".github/workflows").glob("*.yml"))
# Values anyone with dispatch or pull-request rights can shape freely. `choice` and `boolean` inputs are constrained by GitHub.
UNTRUSTED_EVENT = re.compile(
    r"github\.(?:head_ref|event\.(?:issue|comment|review|discussion|head_commit|commits)|"
    r"event\.pull_request\.(?:title|body|head\.ref|head\.label))")


def load(path):
    return yaml.safe_load(path.read_text())


def scripts(workflow):
    for job in (workflow.get("jobs") or {}).values():
        for step in job.get("steps") or []:
            for text in (step.get("run"), (step.get("with") or {}).get("script")):
                if isinstance(text, str):
                    yield text


class WorkflowSecurityTest(unittest.TestCase):
    def test_free_text_values_never_reach_a_shell_by_interpolation(self):
        bad = []
        for path in WORKFLOWS:
            workflow = load(path)
            triggers = workflow.get(True, workflow.get("on")) or {}
            dispatch = (triggers.get("workflow_dispatch") if isinstance(triggers, dict) else None) or {}
            free = [name for name, spec in (dispatch.get("inputs") or {}).items()
                    if (spec or {}).get("type", "string") == "string"]
            for script in scripts(workflow):
                for expression in re.findall(r"\$\{\{(.*?)\}\}", script, re.S):
                    if UNTRUSTED_EVENT.search(expression) or any(
                            re.search(rf"\binputs\.{re.escape(name)}\b", expression) for name in free):
                        bad.append(f"{path.name}: {expression.strip()}")
        self.assertEqual([], bad, "pass the value through `env:` and use the shell variable")

    def test_variables_that_replaced_an_interpolation_are_defined(self):
        for name, variable in (("identity-realm-apply", "RESET_CONFIRM"), ("identity-deploy", "SCHEMA_COMPATIBILITY"),
                               ("home-services-deploy", "SCHEMA_COMPATIBILITY"), ("identity-image-audit", "DIGEST")):
            text = Path(f".github/workflows/{name}.yml").read_text()
            self.assertIn(f"${variable}", text, name)
            self.assertRegex(text, rf"(?m)^\s+{variable}: \$\{{\{{ inputs\.", name)

    def test_deploy_and_database_jobs_accept_only_images_signed_from_main_or_a_release_tag(self):
        bad = []
        for path in WORKFLOWS:
            if not path.stem.endswith(("-deploy", "-db")):
                continue
            for match in re.findall(r'--certificate-identity-regexp "([^\n]*?)"(?:\s|$)', path.read_text()):
                if "@refs/(heads/main|tags/" not in match or not match.endswith("$"):
                    bad.append(f"{path.name}: {match}")
        self.assertEqual([], bad)

    def test_no_workflow_runs_untrusted_code_with_secrets(self):
        for path in WORKFLOWS:
            triggers = load(path).get(True) or {}
            self.assertNotIn("pull_request_target", triggers, path.name)


    def test_every_accepted_vulnerability_has_an_owner_reason_and_near_expiry(self):
        entries = load(Path(".trivyignore.yaml")) or {}
        limit = datetime.date.today() + datetime.timedelta(days=90)
        for kind, items in entries.items():
            for item in items or []:
                self.assertTrue(item.get("id") and item.get("statement"), f"{kind}: {item}")
                self.assertIsInstance(item.get("expired_at"), datetime.date, f"{kind}: {item['id']}")
                self.assertLessEqual(item["expired_at"], limit, item["id"])

if __name__ == "__main__":
    unittest.main()
