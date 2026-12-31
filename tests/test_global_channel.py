import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LIBRARY = ROOT / "platform/global-data/src/main/resources/zangar-global/db/migration/domain/V1__global_domain.sql"
HOME = ROOT / "services/home-services/src/main/resources/db/migration/V120__global_channel.sql"
BEAUTY = ROOT / "services/beauty/src/main/resources/db/migration/V40__global_channel.sql"


def statements(sql):
    text = " ".join(line.split("--")[0] for line in sql.splitlines())
    return [" ".join(part.split()) for part in text.split(";") if part.strip()]


class GlobalChannelTests(unittest.TestCase):
    def test_home_creates_the_library_tables_unchanged(self):
        library = statements(LIBRARY.read_text())
        home = statements(HOME.read_text())
        self.assertTrue(library)
        start = home.index(library[0])
        self.assertEqual(library, home[start:start + len(library)])

    def test_beauty_creates_the_library_tables_unchanged(self):
        library = statements(LIBRARY.read_text())
        beauty = statements(BEAUTY.read_text())
        start = beauty.index(library[0])
        self.assertEqual(library, beauty[start:start + len(library)])


if __name__ == "__main__":
    unittest.main()
