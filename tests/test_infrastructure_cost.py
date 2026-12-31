"""The published cost tables follow the Terraform environment sizes."""
import subprocess
import sys
import unittest
from pathlib import Path


class CostModelTest(unittest.TestCase):
    def test_document_is_current(self):
        rendered = subprocess.run([sys.executable, "infrastructure/finops/cost_model.py"], capture_output=True,
                                  text=True, check=True).stdout.strip()
        self.assertIn(rendered, Path("docs/infrastructure/COST_MODEL.md").read_text(),
                      "run: python3 infrastructure/finops/cost_model.py --write")


if __name__ == "__main__":
    unittest.main()
