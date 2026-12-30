"""The GitLab example must stay inactive, self-consistent and in step with the GitHub workflows."""
import os
import re
import subprocess
import unittest
from pathlib import Path

import yaml

ROOT = Path("infrastructure/gitlab")
TEMPLATE = ROOT / "example.gitlab-ci.yml"
RESERVED = {"workflow", "stages", "default", "variables", "include"}


def read(path):
    return Path(path).read_text()


class TemplateTest(unittest.TestCase):
    def setUp(self):
        self.config = yaml.safe_load(read(TEMPLATE))
        self.jobs = {k: v for k, v in self.config.items() if k not in RESERVED and not k.startswith(".")}

    def test_nothing_is_switched_on(self):
        self.assertFalse(Path(".gitlab-ci.yml").exists())

    def test_jobs_stages_needs_and_extends_are_consistent(self):
        stages = self.config["stages"]
        self.assertEqual("gate", stages[-1])
        for name, job in self.jobs.items():
            merged = {**self.config.get(job.get("extends"), {}), **job}
            self.assertIn(merged["stage"], stages, name)
            self.assertTrue(merged["script"], name)
            for need in merged.get("needs", []):
                self.assertIn(need, self.jobs, name)

    def test_gate_cannot_be_bypassed_and_failures_are_not_hidden(self):
        gate = self.jobs["ci-gate"]
        self.assertEqual("gate", gate["stage"])
        for key in ("allow_failure", "rules", "needs", "when"):
            self.assertNotIn(key, gate)
        self.assertFalse(any("allow_failure" in job for job in self.jobs.values()))
        self.assertNotIn("script_failure", self.config["default"]["retry"]["when"])

    def test_every_referenced_entrypoint_exists_and_is_executable(self):
        referenced = set(re.findall(r"infrastructure/gitlab/entrypoints/[\w-]+\.sh", read(TEMPLATE)))
        self.assertEqual({str(p) for p in (ROOT / "entrypoints").glob("*.sh")}, referenced)
        for path in referenced:
            self.assertTrue(os.access(path, os.X_OK), path)
            subprocess.run(["bash", "-n", path], check=True)

    def test_components_exist(self):
        for name, job in self.jobs.items():
            component = job.get("variables", {}).get("COMPONENT")
            if component:
                self.assertTrue(Path(component, "pubspec.yaml").is_file(), name)


class ParityTest(unittest.TestCase):
    def test_gitleaks_pin_matches_the_github_workflow(self):
        workflow, script = read(".github/workflows/secret-scan.yml"), read(ROOT / "entrypoints/secret-scan.sh")
        version = re.search(r"download/v([\d.]+)/", workflow).group(1)
        sha = re.search(r'echo "([0-9a-f]{64})  (?:\$RUNNER_TEMP/)?gitleaks', workflow).group(1)
        self.assertIn(f"version={version}\n", script)
        self.assertIn(f"sha={sha}\n", script)

    def test_tool_versions_match_the_github_workflows(self):
        template = read(TEMPLATE)
        flutter = re.search(r"FLUTTER_VERSION: '([\d.]+)'", read(".github/workflows/client-app.yml")).group(1)
        self.assertIn(f"flutter:{flutter}", template)
        for package in re.findall(r"(?:PyYAML|tree-sitter[\w-]*)==[\d.]+",
                                  read(".github/workflows/architecture.yml")):
            self.assertIn(package, template)

    def test_entrypoints_reject_unknown_components(self):
        for script, argument in (("flutter-component.sh", "../etc"), ("service-component.sh", "nope"),
                                 ("android-dev-apk.sh", "nope")):
            done = subprocess.run([str(ROOT / "entrypoints" / script), argument], capture_output=True, text=True)
            self.assertEqual(2, done.returncode, script)


if __name__ == "__main__":
    unittest.main()
