import unittest
from scripts.validate_registry import validate

class RegistryTest(unittest.TestCase):
    def test_valid(self):
        self.assertEqual([], validate({"services": {"a": {"kind":"platform","database":"a","dependencies":[]}}}))
    def test_duplicate_database(self):
        self.assertTrue(validate({"services": {n: {"kind":"platform","database":"shared"} for n in ("a","b")}}))
    def test_unknown_dependency(self):
        self.assertTrue(validate({"services":{"a":{"kind":"platform","database":"a","dependencies":["missing"]}}}))
    def test_cycle(self):
        self.assertTrue(any("cycle" in e for e in validate({"services":{"a":{"kind":"platform","database":"a","dependencies":["b"]},"b":{"kind":"platform","database":"b","dependencies":["a"]}}})))
    def test_business_dependency(self):
        self.assertTrue(validate({"services":{"a":{"kind":"business","database":"a"},"b":{"kind":"business","database":"b","dependencies":["a"]}}}))
