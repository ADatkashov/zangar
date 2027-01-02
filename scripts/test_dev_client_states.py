import unittest
from pathlib import Path

import dev_client_states

ROOT = Path(__file__).resolve().parents[1]


class ClientStatesTest(unittest.TestCase):
    def test_every_step_is_offered_by_the_workflow_and_only_the_client_runs_it(self):
        workflow = (ROOT / ".github/workflows/dev-app-login-capture.yml").read_text(encoding="utf-8")
        options = next(line for line in workflow.splitlines() if "options: [none, business-dispatch" in line)
        for name, (role, _run, needs_number) in dev_client_states.STEPS.items():
            self.assertIn(name, options)
            self.assertEqual((role, needs_number), ("client", False))

    def test_the_other_account_is_a_synthetic_dev_number(self):
        self.assertEqual(set(dev_client_states.ACCOUNTS), {"client-empty"})
        self.assertTrue(all(phone.startswith("+7701999") for phone in dev_client_states.ACCOUNTS.values()))

    def test_no_row_that_changes_the_order_is_opened(self):
        rows = [row for _name, _order, row, _title in dev_client_states.ORDERS]
        self.assertEqual(rows, ["Оплатить заказ", "Согласовать смету"])  # both open a screen; nothing is pressed on it

    def test_the_registration_labels_are_the_app_strings(self):
        strings = (ROOT / "apps/zangar_client/lib/legal/strings_legal.dart").read_text(encoding="utf-8")
        for label in dev_client_states.REGISTRATION:
            self.assertIn(f"'regCreate': '{label}'", strings)


if __name__ == "__main__":
    unittest.main()
