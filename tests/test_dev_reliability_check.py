import io
import unittest
from contextlib import redirect_stderr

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


if __name__ == "__main__":
    unittest.main()
