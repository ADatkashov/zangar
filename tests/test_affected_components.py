import unittest
from scripts.affected_components import affected

SERVICES = {"identity":{"dependencies":[]}, "taxi":{"dependencies":["identity"]}, "food":{"dependencies":["identity"]}}

class AffectedTest(unittest.TestCase):
    def test_taxi_does_not_select_food(self):
        result = affected(["services/taxi/src/Main.java"], SERVICES)
        self.assertIn("taxi", result)
        self.assertNotIn("food", result)
    def test_identity_selects_consumers(self):
        self.assertTrue(set(SERVICES).issubset(affected(["services/identity/src/Main.java"], SERVICES)))
    def test_unknown_path_fails_broad(self):
        self.assertTrue(set(SERVICES).issubset(affected(["unknown.txt"], SERVICES)))
    def test_app_only(self):
        self.assertEqual(["app:client"], affected(["apps/client/lib/main.dart"], SERVICES))
    def test_docs_only(self):
        self.assertEqual([], affected(["README.md"], SERVICES))
    def test_multiple_changes(self):
        result = affected(["services/taxi/a", "services/food/b"], SERVICES)
        self.assertIn("taxi", result)
        self.assertIn("food", result)
