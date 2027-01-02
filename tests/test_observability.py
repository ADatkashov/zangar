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

    def test_service_alerts_have_a_runbook_section(self):
        for path in ("services/home-services", "services/beauty", "platform/identity"):
            text = (ROOT / path / "monitoring" / "alerts.yml").read_text()
            alerts = re.findall(r"- alert: (\w+)", text)
            links = re.findall(r'runbook: "([^"#]+)#', text)
            self.assertEqual(len(alerts), len(links), path)
            for alert, runbook in zip(alerts, links):
                headings = re.findall(r"^## (.+)$", (ROOT / runbook).read_text(), re.M)
                self.assertTrue(any(alert in re.findall(r"\w+", heading) for heading in headings), alert)

    def test_every_route_of_a_service_is_measured(self):
        # Micrometer silently drops new `uri` values after the limit (default 100), together with their errors.
        for service in sorted((ROOT / "services").iterdir()):
            config = service / "src" / "main" / "resources" / "application.yml"
            if not config.exists():
                continue
            routes = sum(len(re.findall(r"@(?:Get|Post|Put|Patch|Delete)Mapping", java.read_text()))
                         for java in (service / "src" / "main" / "java").rglob("*.java"))
            limit = re.search(r"max-uri-tags: (\d+)", config.read_text())
            self.assertLess(routes, int(limit.group(1)) if limit else 100, service.name)

    def test_informational_alerts_do_not_page(self):
        text = (STACK / "alertmanager.telegram.yml").read_text()
        self.assertIn("""- matchers: ['severity="info"']\n      receiver: silent""", text)

    def test_both_alertmanager_configs_route_and_inhibit_alike(self):
        configs = [(STACK / name).read_text() for name in ("alertmanager.yml", "alertmanager.telegram.yml")]
        inhibit = [text[text.index("inhibit_rules:"):] for text in configs]
        self.assertEqual(inhibit[0], inhibit[1])
        for text in configs:
            self.assertIn("group_by: [job, severity]", text)

    def test_every_dashboard_is_checked(self):
        dashboards = sorted((STACK / "dashboards").glob("*.json"))
        self.assertEqual([json.loads(p.read_text())["uid"] for p in dashboards], [p.stem for p in dashboards])


if __name__ == "__main__":
    unittest.main()
