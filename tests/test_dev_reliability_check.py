import http.client
import io
import os
import subprocess
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest import mock

import yaml

from scripts.reliability import dev_check


def answers(*statuses, seconds=0.1):
    queue = list(statuses)
    return lambda url, timeout: (queue.pop(0), seconds)


class DevReliabilityCheckTest(unittest.TestCase):
    def check(self, *statuses, days=60, seconds=0.1):
        return dev_check.check("beauty", "https://x.example/r", answers(*statuses, seconds=seconds), lambda url: days)

    def test_healthy(self):
        result = self.check(*[200] * 6)
        self.assertEqual([], result["problems"])
        self.assertIn("| ok |", dev_check.report([result]))

    def test_what_fails_the_check(self):
        self.assertEqual(["first request: no answer"], self.check(0)["problems"])
        self.assertEqual(["1 of 5 warm requests failed"], self.check(200, 200, 503, 200, 200, 200)["problems"])
        self.assertEqual(["certificate expires in 3 days"], self.check(*[200] * 6, days=3)["problems"])

    def test_slow_answers_are_reported_but_do_not_fail(self):
        result = self.check(*[200] * 6, seconds=3.0)
        self.assertEqual([], result["problems"])
        self.assertEqual(["warm request over 2 s"], result["notes"])

    def test_telegram_only_on_failure_and_never_prints_the_token(self):
        env = {"TELEGRAM_BOT_TOKEN": "123:secret", "TELEGRAM_CHAT_ID": "1"}
        sent = []

        def send(request, timeout):
            sent.append(request)
            raise OSError(request.full_url)

        errors = io.StringIO()
        with redirect_stderr(errors):
            self.assertFalse(dev_check.notify([self.check(*[200] * 6)], env, send))
            self.assertFalse(dev_check.notify([self.check(0)], {}, send))
            self.assertEqual([], sent)
            self.assertFalse(dev_check.notify([self.check(0)], env, send))
        self.assertEqual(1, len(sent))
        self.assertNotIn("secret", errors.getvalue())

    def test_the_test_message_proves_delivery_without_touching_services(self):
        env = {"TELEGRAM_BOT_TOKEN": "123:secret", "TELEGRAM_CHAT_ID": "1", "TELEGRAM_TEST": "true",
               "BEAUTY_URL": "https://x.example"}
        with mock.patch("urllib.request.urlopen") as send, redirect_stdout(io.StringIO()):
            self.assertEqual(0, dev_check.main(env))
        self.assertEqual(["api.telegram.org"], [call.args[0].host for call in send.call_args_list])
        with redirect_stderr(io.StringIO()):
            self.assertEqual(1, dev_check.main({"TELEGRAM_TEST": "true"}))

    def test_a_broken_response_is_a_failure_not_a_crash(self):
        with mock.patch("urllib.request.urlopen", side_effect=http.client.IncompleteRead(b"")):
            self.assertEqual(0, dev_check.fetch("https://x.example", 1)[0])

    def test_the_workflow_step_passes_the_dev_urls_to_the_check(self):
        root = Path(__file__).resolve().parents[1]
        workflow = yaml.safe_load((root / ".github/workflows/dev-reliability.yml").read_text())
        step = workflow["jobs"]["check"]["steps"][-1]
        with tempfile.TemporaryDirectory() as directory:
            stub = Path(directory) / "python3"
            stub.write_text('#!/bin/sh\necho "$HOME_SERVICES_URL $CONTROL_URL"\n')
            stub.chmod(0o755)
            env = {"PATH": f"{directory}:{os.environ['PATH']}", **{name: "" for name in step["env"]},
                   "CONTROL_URL": "https://override.example"}
            out = subprocess.run(["bash", "-c", step["run"]], cwd=root, env=env, check=True,
                                 capture_output=True, text=True).stdout
        self.assertIn("https://zangar-dev-home-services.onrender.com https://override.example", out)


if __name__ == "__main__":
    unittest.main()
