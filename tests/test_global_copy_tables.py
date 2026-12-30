"""The platform copy list matches the ownership registry: nothing bound for platform_db is forgotten silently."""
import unittest
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[1]
LIST = ROOT / "platform/db-routing/src/main/resources/zangar-routing/global-tables.txt"
OWNERSHIP = ROOT / "architecture/database/table-ownership.yaml"
NOT_COPIED = {("home", "security_event")}


class GlobalCopyTablesTest(unittest.TestCase):
    def test_list_matches_ownership(self):
        listed = [tuple(line.split()) for line in LIST.read_text().splitlines() if not line.startswith("#")]
        tables = yaml.safe_load(OWNERSHIP.read_text())["tables"]
        expected = {
            (domain, name, "reference" if entry["placement"] == "reference-replicated" else "personal")
            for service, domain in (("home-services", "home"), ("beauty", "beauty"))
            for name, entry in tables[service].items()
            if entry["target_database"] == "platform_db" and (domain, name) not in NOT_COPIED
        }
        self.assertEqual(len(listed), len(set(listed)))
        self.assertEqual(expected, set(listed))


if __name__ == "__main__":
    unittest.main()
