"""Alerting contract: every alert of the monitoring stack names a runbook section that exists."""
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
STACK = ROOT / "infrastructure" / "observability"


class Observability(unittest.TestCase):
    def test_every_alert_has_a_runbook_section(self):
        for name in ("alerts.yml", "slo.yml"):
            text = (STACK / name).read_text()
            alerts = re.findall(r"- alert: (\w+)", text)
            self.assertTrue(alerts, name)
            links = re.findall(r"runbook: (\S+)#(\S+)", text)
            self.assertEqual(len(alerts), len(links), name)
            for alert, (path, anchor) in zip(alerts, links):
                self.assertEqual(alert.lower(), anchor)
                self.assertIn(f"## {alert}\n", (ROOT / path).read_text())

    def test_every_dashboard_is_checked(self):
        dashboards = sorted((STACK / "dashboards").glob("*.json"))
        self.assertEqual([json.loads(p.read_text())["uid"] for p in dashboards], [p.stem for p in dashboards])


if __name__ == "__main__":
    unittest.main()
