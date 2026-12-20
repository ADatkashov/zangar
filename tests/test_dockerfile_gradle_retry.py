"""The Gradle step of every service Dockerfile retries ONLY dependency-download failures (Maven Central 429 etc.).

The real RUN line is taken from the Dockerfile, the Gradle command is replaced by a fake that follows a script, and the
pause is zeroed. A compile/test failure must never be retried and must fail the build at once."""
import pathlib
import re
import subprocess
import tempfile
import textwrap
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
DOCKERFILES = {
    "services/home-services/Dockerfile": "./gradlew --no-daemon bootJar -x test",
    "services/beauty/Dockerfile": "/bin/sh ./gradlew --no-daemon bootJar -x test",
    "templates/spring-service/Dockerfile": "./gradlew --no-daemon bootJar -x test",
    "platform/identity/keycloak/Dockerfile": "gradle --no-daemon --console=plain test jar",
}


def retry_line(path, command):
    for line in (ROOT / path).read_text().splitlines():
        if line.startswith("RUN i=1; while :;") and command in line:
            return line[len("RUN "):]
    raise AssertionError(f"{path}: no retry loop around `{command}`")


def run_scenario(path, command, outputs):
    """outputs: list of (exit_code, text) per attempt. Returns (exit_code, attempts, combined output)."""
    with tempfile.TemporaryDirectory() as tmp:
        tmp = pathlib.Path(tmp)
        for i, (code, text) in enumerate(outputs, 1):
            (tmp / f"out{i}").write_text(text + "\n")
            (tmp / f"code{i}").write_text(str(code))
        fake = tmp / "fake"
        fake.write_text(textwrap.dedent(f"""\
            #!/bin/sh
            n=$(cat {tmp}/n 2>/dev/null || echo 0); n=$((n + 1)); echo $n > {tmp}/n
            [ -f {tmp}/out$n ] || n=$(ls {tmp}/out* | wc -l)
            cat {tmp}/out$n
            exit $(cat {tmp}/code$n)
            """))
        fake.chmod(0o755)
        script = retry_line(path, command).replace(command, str(fake)).replace("sleep $((i * 20))", "sleep 0")
        # the loop writes its log under /tmp/gradle.log; isolate it per scenario
        script = script.replace("/tmp/gradle.log", f"{tmp}/gradle.log")
        proc = subprocess.run(["/bin/sh", "-c", script], capture_output=True, text=True)
        attempts = int((tmp / "n").read_text())
        return proc.returncode, attempts, proc.stdout


INFRA_429 = "Could not GET 'https://repo.maven.apache.org/maven2/x.pom'. Received status code 429 from server: Too Many Requests"


class DockerfileGradleRetryTest(unittest.TestCase):
    def test_every_dockerfile_has_the_discriminating_loop_and_no_blind_one(self):
        for path, command in DOCKERFILES.items():
            with self.subTest(path):
                retry_line(path, command)
                self.assertNotIn("for i in 1 2 3 4 5 6", (ROOT / path).read_text())

    def test_retries_a_download_failure_then_succeeds(self):
        for path, command in DOCKERFILES.items():
            with self.subTest(path):
                code, attempts, out = run_scenario(path, command, [(1, INFRA_429), (1, INFRA_429), (0, "BUILD SUCCESSFUL")])
                self.assertEqual((code, attempts), (0, 3))
                self.assertIn("BUILD SUCCESSFUL", out)

    def test_never_retries_a_test_or_compile_failure(self):
        for path, command in DOCKERFILES.items():
            for log in ("5 tests completed, 1 failed", "Foo.java:12: error: cannot find symbol", "FooTest > bar() FAILED"):
                with self.subTest(path=path, log=log):
                    code, attempts, _ = run_scenario(path, command, [(1, log), (0, "BUILD SUCCESSFUL")])
                    self.assertEqual((code, attempts), (1, 1))

    def test_functional_failure_wins_even_if_the_log_also_mentions_the_network(self):
        code, attempts, _ = run_scenario("services/home-services/Dockerfile", DOCKERFILES["services/home-services/Dockerfile"],
                                         [(1, INFRA_429 + "\n3 tests completed, 1 failed"), (0, "ok")])
        self.assertEqual((code, attempts), (1, 1))

    def test_unknown_failure_is_not_retried(self):
        code, attempts, _ = run_scenario("services/beauty/Dockerfile", DOCKERFILES["services/beauty/Dockerfile"],
                                         [(1, "Something unexpected exploded"), (0, "ok")])
        self.assertEqual((code, attempts), (1, 1))

    def test_gives_up_after_four_download_failures(self):
        code, attempts, _ = run_scenario("services/home-services/Dockerfile", DOCKERFILES["services/home-services/Dockerfile"],
                                         [(1, INFRA_429)] * 6)
        self.assertEqual((code, attempts), (1, 4))


if __name__ == "__main__":
    unittest.main()
