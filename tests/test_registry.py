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

    def test_production_cannot_depend_on_fixture(self):
        self.assertTrue(any("fixture" in e for e in validate({"services":{
            "pilot":{"kind":"platform","database":"pilot","scope":"fixture"},
            "taxi":{"kind":"business","database":"taxi","dependencies":["pilot"]}}})))

    def test_approved_ownership(self):
        from pathlib import Path
        import yaml
        from scripts.validate_registry import validate_ownership
        def load(name):
            return yaml.safe_load(Path("architecture", name + "-registry.yaml").read_text())
        business, products, services = map(load, ("business", "product", "service"))
        self.assertEqual([], validate_ownership(business, products, services))
        products["products"]["taxi"]["backend"] = "missing"
        self.assertTrue(validate_ownership(business, products, services))
