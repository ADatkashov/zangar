import re
import unittest
from pathlib import Path

import dev_pro_accounts as accounts

APP = Path(__file__).resolve().parents[1] / "apps/zangar_pro/lib/ui/localization/account.dart"


class ProAccountsTest(unittest.TestCase):
    def test_every_step_signs_in_with_its_own_synthetic_number(self):
        self.assertEqual(set(accounts.STEPS), set(accounts.ACCOUNTS))
        for number in accounts.ACCOUNTS.values():
            self.assertRegex(number, r"^\+7701999\d{4}$")

    def test_the_account_state_titles_are_the_app_strings(self):
        shown = set(re.findall(r"'(?:waitingLinkTitle|notLinkedTitle|linkedTitle|deactivatedTitle|restrictedTitle)': '([^']+)'", APP.read_text(encoding="utf-8")))
        self.assertEqual(shown, accounts.UNLINKED_TITLES)


if __name__ == "__main__":
    unittest.main()
