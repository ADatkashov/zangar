import unittest

from scripts.ci import workflow_registry


class WorkflowRegistryTest(unittest.TestCase):
    def test_every_workflow_has_one_row(self):
        directory = workflow_registry.ROOT / ".github/workflows"
        text = workflow_registry.render(directory)
        for path in directory.glob("*.yml"):
            self.assertEqual(1, text.count(f"| `{path.name}` |"), path.name)


if __name__ == "__main__":
    unittest.main()
