import unittest

from scripts.ci import classify

# Lines taken from real failed jobs of this repository (2026-12), trimmed.
EMULATOR = """##[group]Run reactivecircus/android-emulator-runner
  script: bash scripts/emulator-smoke.sh apk/app-release.apk shots
##[endgroup]
adb: device offline
Success
Night mode: yes
error: closed
error: device 'emulator-5554' not found
##[error]The process '/usr/bin/sh' failed with exit code 255"""
BOOT_NOISE = """2026-12-20T10:00:00.1234567Z adb: device offline
2026-12-20T10:00:01.1234567Z Emulator booted.
##[error]The process '/usr/bin/sh' failed with exit code 1"""
GRADLE_429 = """#15 8.610 > Could not get resource 'https://plugins.gradle.org/m2/a/b.pom'.
#15 8.610    > Could not GET 'https://repo.maven.apache.org/maven2/a/b.pom'.
#15 8.610       > Received status code 429 from server: Too Many Requests
##[error]Process completed with exit code 1."""
FLUTTER_FAIL = """00:41 +201 -1: /home/runner/work/zangar/zangar/apps/zangar_client/test/shell_test.dart: sign-out clears [E]
00:59 +230 -1: Some tests failed."""
CHECKOUT = """##[error]fatal: unable to access 'https://github.com/o/r/': Failed to connect to github.com port 443
##[error]The process '/usr/bin/git' failed with exit code 128"""
EMU_STEP = "Install, launch and capture (Pixel 6 profile, API 34)"


class ClassifyTest(unittest.TestCase):
    def test_emulator_disconnect_is_transient_infrastructure(self):
        result = classify.classify("Emulator smoke", EMU_STEP, EMULATOR)
        self.assertEqual(("INFRASTRUCTURE", "emulator_disconnected", True),
                         (result.cls, result.signature, result.retryable))

    def test_offline_noise_while_booting_is_not_a_disconnect(self):
        result = classify.classify("Emulator smoke", EMU_STEP, BOOT_NOISE)
        self.assertFalse(result.retryable)

    def test_app_crash_beats_emulator_disconnect(self):
        result = classify.classify("Emulator smoke", EMU_STEP, EMULATOR + "\n##[error]fatal exception in logcat")
        self.assertEqual(("TEST", False, True), (result.cls, result.retryable, result.mixed))

    def test_macos_runner_not_acquired(self):
        note = "The job was not acquired by Runner of type hosted even after multiple attempts"
        result = classify.classify("Build and launch (client)", annotations=[note], conclusion="cancelled", steps=0)
        self.assertEqual(("RUNNER_CAPACITY", True), (result.cls, result.retryable))

    def test_superseded_and_cancelled_workflows_are_not_retried(self):
        note = "Canceling since a higher priority waiting request for x exists"
        self.assertTrue(classify.classify("a", annotations=[note], conclusion="cancelled", steps=0).superseded)
        result = classify.classify("a", "build", CHECKOUT, conclusion="cancelled")
        self.assertEqual(("cancelled", False), (result.signature, result.retryable))

    def test_real_test_failure_is_never_retried_even_with_network_noise(self):
        result = classify.classify("Analyze and test", "Unit and widget tests", GRADLE_429 + "\n" + FLUTTER_FAIL)
        self.assertEqual(("TEST", False, True), (result.cls, result.retryable, result.mixed))

    def test_noise_a_retry_overcame_does_not_make_a_later_failure_retryable(self):
        noise = "toomanyrequests: rate limit\n"
        later = "\n".join(["ok"] * 80) + "\n##[error]Process completed with exit code 1."
        self.assertFalse(classify.classify("Build and scan", "Build and test", noise + later).retryable)
        gradle = noise + "* What went wrong:\nExecution failed for task ':checkstyleMain'.\n* Try:\n" + later
        self.assertFalse(classify.classify("Build and scan", "Build and test", gradle).retryable)

    def test_rate_limited_dependency_download_is_retried(self):
        result = classify.classify("Build and scan", "Build (pinned base digest)", GRADLE_429)
        self.assertEqual(("DEPENDENCY", True), (result.cls, result.retryable))

    def test_missing_dependency_and_compile_errors_are_not(self):
        for log, cls in (("      > Could not find org.x:y:1.0.", "DEPENDENCY"),
                         ("src/A.java:3: error: cannot find symbol", "BUILD"),
                         ("WRN leaks found: 2", "SECURITY"), ("3 issues found. (ran in 2.0s)", "LINT")):
            result = classify.classify("job", "Build", log)
            self.assertEqual((cls, False), (result.cls, result.retryable), log)

    def test_checkout_failure_only_counts_in_the_checkout_step(self):
        self.assertTrue(classify.classify("j", "Run actions/checkout@abc", CHECKOUT).retryable)
        self.assertFalse(classify.classify("j", "Unit tests", CHECKOUT).retryable)

    def test_echoed_scripts_do_not_match(self):
        log = "##[group]Run x\necho '##[error]missing RENDER_API_KEY'\nleaks found: 1\n##[endgroup]\nok"
        self.assertEqual("UNKNOWN", classify.classify("j", "", log).cls)

    def test_unknown_and_aggregate_gates_are_not_retried(self):
        self.assertFalse(classify.classify("j", "Something", "boom").retryable)
        self.assertTrue(classify.classify("ci-gate", log=GRADLE_429).aggregate)

    def test_never_retry_classes_have_no_transient_signature(self):
        self.assertFalse([s.id for s in classify.TRANSIENT if s.cls in classify.NEVER_RETRY])
        self.assertEqual(set(classify.CLASSES), set(classify.STRATEGY))

    def test_evidence_cannot_inject_commands_or_leak_tokens(self):
        text = classify.sanitize("::set-output name=x::y ##[error] ghp_abcdefghijklmnop `x`")
        for bad in ("::", "##[", "ghp_abc", "`"):
            self.assertNotIn(bad, text)


if __name__ == "__main__":
    unittest.main()
