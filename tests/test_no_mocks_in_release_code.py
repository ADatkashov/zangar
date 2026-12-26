"""Test doubles live under test/: none may be declared in code that ships in an app."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
DOUBLE = re.compile(r"^\s*(?:(?:abstract|final|sealed|base)\s+)*class\s+_?(?:Fake|Mock|Demo|Fixture|Stub)\w*", re.M)


class NoMocksInReleaseCodeTest(unittest.TestCase):
    def test_app_and_package_sources_declare_no_test_doubles(self):
        files = [p for base in ("apps", "packages") for p in ROOT.glob(f"{base}/*/lib/**/*.dart")]
        self.assertGreater(len(files), 100)
        self.assertEqual([], [str(p.relative_to(ROOT)) for p in files if DOUBLE.search(p.read_text())])


if __name__ == "__main__":
    unittest.main()
