import unittest

from scripts.ci import flaky

GRADLE = """RealtimeApiTest > aNewOrderReachesExactlyItsParties() FAILED
    org.opentest4j.AssertionFailedError: expected: <2> but was: <1>
12 tests completed, 1 failed"""
FLUTTER = """00:41 +201 -1: /home/runner/work/zangar/zangar/apps/zangar_client/test/orders_golden_test.dart: golden light [E]
  Golden "a.png": Pixel test failed"""


def run(run_id, sha):
    return {"id": run_id, "path": ".github/workflows/home-services.yml", "head_sha": sha}


def job(job_id, conclusion, hour):
    return {"id": job_id, "name": "home-services", "conclusion": conclusion, "started_at": f"2026-12-20T{hour}:00:00Z",
            "completed_at": f"2026-12-20T{hour}:05:00Z", "runner_name": "GitHub Actions 1", "labels": ["ubuntu-latest"]}


class FlakyTest(unittest.TestCase):
    def test_fail_then_pass_on_the_same_commit_is_a_candidate(self):
        found = flaky.candidates([run(1, "a"), run(2, "b")],
                                 {1: [job(10, "failure", "10"), job(11, "success", "11")],
                                  2: [job(12, "failure", "10")]})
        self.assertEqual([10], [c["job_id"] for c in found])

    def test_pass_then_fail_is_not(self):
        self.assertEqual([], flaky.candidates([run(1, "a")], {1: [job(10, "success", "10"), job(11, "failure", "11")]}))

    def test_report_records_the_fields(self):
        found = [{"workflow": "home-services.yml", "job": "home-services", "sha": sha, "job_id": i,
                  "runner": "r", "at": "t"} for i, sha in ((1, "a"), (2, "b"))]
        report = flaky.detect(found, {1: GRADLE, 2: GRADLE})
        (test,) = report["tests"]
        self.assertEqual(("service:home-services", 2, "recurring"), (test["component"], test["frequency"], test["status"]))
        for key in ("test", "signature", "suspected_cause", "owner", "occurrences"):
            self.assertTrue(test[key])
        self.assertIn("RealtimeApiTest", flaky.markdown(report))

    def test_flutter_ids_and_causes(self):
        ((test_id, _, cause),) = flaky.failed_tests(FLUTTER)
        self.assertTrue(test_id.startswith("apps/zangar_client/test/"))
        self.assertEqual("golden image difference", cause)
        self.assertEqual("app:client", flaky.component(test_id, "client-app.yml"))

    def test_infrastructure_job_names_no_test(self):
        found = [{"workflow": "w.yml", "job": "j", "sha": "a", "job_id": 1, "runner": "r", "at": "t"}]
        report = flaky.detect(found, {1: "error: device 'emulator-5554' not found"})
        self.assertEqual(([], 1), (report["tests"], report["passed_on_same_commit_without_a_failed_test"]))


if __name__ == "__main__":
    unittest.main()
