"""A plain identity-dev plan must keep the Keycloak service that is already in the state (terraform-plan.yml)."""
import subprocess
import unittest
from pathlib import Path

WORKFLOW = Path(__file__).resolve().parents[1] / ".github/workflows/terraform-plan.yml"


class IdentityPlanTest(unittest.TestCase):
    def decide(self, state):
        text = WORKFLOW.read_text()
        start = text.index("# A service already in the state")
        block = text[start:text.index('if [ "$CREATE_FREE" = true ] && [ "$WHAT_IF"', start)]
        script = ('set -euo pipefail\nterraform() { echo "$STATE"; }\nV_DEPLOY= V_PLAN= V_IMAGE= V_HOST=\n'
                  + block.replace("${{ inputs.environment }}", "identity-dev") + 'echo "$V_DEPLOY/$V_PLAN"\n')
        return subprocess.run(["bash", "-c", script], check=True, capture_output=True, text=True,
                              env={"STATE": state, "IDENTITY_ORIGIN": "https://identity.example"}).stdout.strip()

    def test_an_existing_service_is_kept(self):
        self.assertEqual("true/free", self.decide("module.render[0].render_web_service.this"))

    def test_no_service_stays_no_service(self):
        self.assertEqual("/", self.decide("module.neon.neon_project.this"))


if __name__ == "__main__":
    unittest.main()
