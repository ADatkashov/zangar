"""Home Services runs its tests and its image checks as two parallel jobs; neither may become optional."""
import unittest
from pathlib import Path

import yaml

WORKFLOW = Path(__file__).resolve().parents[1] / ".github/workflows/home-services.yml"


class HomeServicesJobsTest(unittest.TestCase):
    def setUp(self):
        self.jobs = yaml.safe_load(WORKFLOW.read_text())["jobs"]

    def text(self, job):
        return yaml.safe_dump(self.jobs[job], width=10000)

    def test_both_jobs_always_run_and_fail_the_workflow(self):
        self.assertEqual({"home-services", "home-services-image"}, set(self.jobs))
        for name, job in self.jobs.items():
            with self.subTest(name):
                for key in ("if", "needs", "continue-on-error"):
                    self.assertNotIn(key, job)

    def test_no_check_was_lost(self):
        self.assertIn("test bootJar", self.text("home-services"))
        self.assertIn("ops/fixture_tests", self.text("home-services"))
        for command in ("docker build", "api/v1/me/favorites", "ops/ci-db-privileges.sh", "ops/ci-free-fit.sh", "trivy"):
            self.assertIn(command, self.text("home-services-image"))


if __name__ == "__main__":
    unittest.main()
