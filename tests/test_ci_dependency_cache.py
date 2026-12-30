import os
import subprocess
import tempfile
import unittest
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "scripts/ci/gradle_retry.sh"
SERVICES = ("home-services", "beauty", "feature-flags")
THROTTLED = "Could not GET 'https://repo.maven.apache.org/x.pom'. Received status code 429 from server: Too Many Requests"


def run_script(outcomes):
    """outcomes: (exit code, log) per attempt. Returns (exit code, attempts, waits in seconds)."""
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        for number, (code, log) in enumerate(outcomes, 1):
            (tmp / f"log{number}").write_text(log + "\n")
            (tmp / f"code{number}").write_text(str(code))
        fakes = {
            "build": f'n=$(($(cat {tmp}/n 2>/dev/null || echo 0) + 1)); echo $n >{tmp}/n\n'
                     f'[ -f {tmp}/log$n ] || n={len(outcomes)}\ncat {tmp}/log$n\nexit $(cat {tmp}/code$n)',
            "sleep": f'echo "$1" >>{tmp}/waits',
        }
        for name, body in fakes.items():
            (tmp / name).write_text(f"#!/bin/sh\n{body}\n")
            (tmp / name).chmod(0o755)
        env = {**os.environ, "PATH": f"{tmp}:{os.environ['PATH']}"}
        result = subprocess.run(["sh", str(SCRIPT), str(tmp / "build")], capture_output=True, text=True, env=env)
        waits = [int(line) for line in (tmp / "waits").read_text().split()] if (tmp / "waits").exists() else []
        return result.returncode, int((tmp / "n").read_text()), waits


class GradleRetryScriptTest(unittest.TestCase):
    def test_retries_downloads_with_growing_jittered_waits_and_then_gives_up(self):
        code, attempts, waits = run_script([(1, THROTTLED)])
        self.assertEqual((1, 6), (code, attempts))
        for wait, base in zip(waits, (20, 40, 80, 160, 240), strict=True):
            self.assertTrue(base <= wait < base + 15, waits)

    def test_succeeds_after_transient_server_and_network_errors(self):
        for log in (THROTTLED, "Server returned HTTP response code: 503", "> Read timed out", "status code 502"):
            with self.subTest(log):
                self.assertEqual((0, 2), run_script([(1, log), (0, "BUILD SUCCESSFUL")])[:2])

    def test_never_retries_a_failure_of_the_code(self):
        for log in ("A.java:3: error: cannot find symbol", "3 tests completed, 1 failed\n" + THROTTLED,
                    "Could not find com.example:missing:1.0"):
            with self.subTest(log):
                self.assertEqual((1, 1), run_script([(1, log), (0, "ok")])[:2])


class ImageCacheTest(unittest.TestCase):
    def test_every_file_copied_from_the_root_is_in_the_build_context(self):
        for service in SERVICES:
            allowed = [line[1:] for line in (ROOT / f"services/{service}/Dockerfile.dockerignore").read_text().splitlines()
                       if line.startswith("!")]
            for line in (ROOT / f"services/{service}/Dockerfile").read_text().splitlines():
                if line.startswith("COPY ") and "--from=" not in line:
                    for source in line.split()[1:-1]:
                        if source.startswith(("services/", "platform/", "scripts/")):
                            self.assertTrue(any(source == path or source.startswith(path + "/") for path in allowed),
                                            f"{service}: {source} is excluded from the build context")

    def test_dependencies_are_resolved_before_any_source_is_copied(self):
        for service in SERVICES:
            text = (ROOT / f"services/{service}/Dockerfile").read_text()
            resolve = text.index("resolveDependencies")
            self.assertLess(resolve, text.index("COPY platform/db-routing/src"), service)
            self.assertLess(resolve, text.index(f"COPY services/{service}/src"), service)

    def test_only_non_pr_runs_write_the_layer_cache(self):
        for service in SERVICES:
            workflow = yaml.safe_load((ROOT / f".github/workflows/{service}-image.yml").read_text())
            options = next(step["with"] for step in workflow["jobs"]["build"]["steps"]
                           if step.get("uses", "").startswith("docker/build-push-action@"))
            self.assertEqual(f"type=gha,scope={service}", options["cache-from"])
            self.assertIn("github.event_name != 'pull_request'", options["cache-to"])


if __name__ == "__main__":
    unittest.main()
