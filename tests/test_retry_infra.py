import unittest

from scripts.ci.retry_infra import is_infra_failure, run

GRADLE_429_COMPILE = """FAILURE: Build failed with an exception.
* What went wrong:
Execution failed for task ':compileJava'.
> Could not resolve all files for configuration ':compileClasspath'.
   > Could not download spring-beans-7.1.0.jar
      > Could not GET 'https://repo.maven.apache.org/maven2/x.jar'. Received status code 429 from server: Too Many Requests"""
JAVAC_ERROR = "src/main/java/A.java:12: error: cannot find symbol\nExecution failed for task ':compileJava'."
MAVEN_429 = "> Could not GET 'https://repo.maven.apache.org/x.pom'. Received status code 429 from server: Too Many Requests"
TEST_FAIL = "> Task :test FAILED\n12 tests completed, 1 failed\nExecution failed for task ':test'."


class ClassifyTest(unittest.TestCase):
    def test_maven_429_is_infra(self):
        self.assertTrue(is_infra_failure(MAVEN_429))

    def test_429_during_compile_task_is_infra(self):
        self.assertTrue(is_infra_failure(GRADLE_429_COMPILE))

    def test_real_javac_error_is_not_infra(self):
        self.assertFalse(is_infra_failure(JAVAC_ERROR))
        self.assertFalse(is_infra_failure(MAVEN_429 + "\n" + JAVAC_ERROR))

    def test_test_failure_is_not_infra(self):
        self.assertFalse(is_infra_failure(TEST_FAIL))

    def test_functional_failure_wins_over_network_noise(self):
        self.assertFalse(is_infra_failure(MAVEN_429 + "\n" + TEST_FAIL))

    def test_missing_dependency_without_network_cause_is_not_infra(self):
        self.assertFalse(is_infra_failure("Could not resolve com.example:nope:1.0"))

    def test_plain_assertion_is_not_infra(self):
        self.assertFalse(is_infra_failure("AssertionError: expected 3 got 4"))


class RunTest(unittest.TestCase):
    def scripted(self, results):
        calls = iter(results)
        seen = []
        def runner(cmd):
            seen.append(cmd)
            return next(calls)
        return runner, seen

    def test_infra_failure_then_success(self):
        runner, seen = self.scripted([(1, MAVEN_429), (0, "")])
        self.assertEqual(0, run(["x"], 3, sleep=lambda s: None, runner=runner))
        self.assertEqual(2, len(seen))

    def test_functional_failure_is_not_retried(self):
        runner, seen = self.scripted([(1, TEST_FAIL), (0, "")])
        self.assertEqual(1, run(["x"], 3, sleep=lambda s: None, runner=runner))
        self.assertEqual(1, len(seen))

    def test_attempts_are_bounded_and_exit_code_kept(self):
        runner, seen = self.scripted([(7, MAVEN_429)] * 5)
        self.assertEqual(7, run(["x"], 3, sleep=lambda s: None, runner=runner))
        self.assertEqual(3, len(seen))

    def test_backoff_grows(self):
        runner, _ = self.scripted([(1, MAVEN_429)] * 3)
        delays = []
        run(["x"], 3, base_delay=10, sleep=delays.append, runner=runner)
        self.assertEqual([10, 20], delays)


if __name__ == "__main__":
    unittest.main()
