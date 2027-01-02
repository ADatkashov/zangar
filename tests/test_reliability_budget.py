import importlib.util
import json
import pathlib
import tempfile
import unittest

spec = importlib.util.spec_from_file_location("budget", pathlib.Path(__file__).parents[1] / "scripts" / "reliability" / "budget.py")
budget = importlib.util.module_from_spec(spec)
spec.loader.exec_module(budget)


def report(**changes):
    return {"mode": "orders", "users": 100, "failures": 0, "errors": {}, "p95ms": 1900} | changes


class BudgetTest(unittest.TestCase):
    def test_a_clean_run_within_budget_has_no_problem(self):
        self.assertEqual(budget.problems(report()), [])

    def test_one_failed_journey_or_a_slow_p95_is_a_problem(self):
        self.assertEqual(len(budget.problems(report(failures=1, errors={"create.503": 1}))), 1)
        self.assertEqual(len(budget.problems(report(p95ms=8001))), 1)
        self.assertEqual(len(budget.problems(report(p95ms=None))), 1)

    def test_the_last_line_of_each_stage_log_is_judged(self):
        with tempfile.TemporaryDirectory() as folder:
            log = pathlib.Path(folder) / "stage"
            log.write_text('{"round":1,"failed":0}\n' + json.dumps(report()) + "\n")
            self.assertEqual(budget.main([str(log)]), 0)


if __name__ == "__main__":
    unittest.main()
