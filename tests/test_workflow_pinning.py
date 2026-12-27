import re
import unittest
from pathlib import Path

USES = re.compile(r"^\s*-?\s*uses:\s*(\S+)", re.M)
PINNED = re.compile(r"^[\w.-]+/[\w./-]+@[0-9a-f]{40}$")


class WorkflowPinningTest(unittest.TestCase):
    def test_every_third_party_action_is_pinned_to_a_commit_sha(self):
        files = list(Path(".github/workflows").glob("*.yml")) + list(Path(".github/actions").glob("*/action.yml"))
        self.assertTrue(files)
        bad = []
        for f in files:
            for ref in USES.findall(f.read_text()):
                if ref.startswith("./"):
                    continue  # repository-local composite action
                if not PINNED.match(ref):
                    bad.append(f"{f}: {ref}")
        self.assertEqual([], bad, "pin to a 40-char commit SHA with a `# tag` comment (Dependabot keeps it current)")


if __name__ == "__main__":
    unittest.main()
