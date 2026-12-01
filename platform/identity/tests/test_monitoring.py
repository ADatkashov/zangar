"""Alert rules must reference metrics that really exist in Keycloak's /metrics (checked after generating the events)."""
import re, unittest
from pathlib import Path
import kc
from kc import create_user, delete_user, http, login, tokens

RULES = Path(__file__).resolve().parent.parent / "monitoring" / "alerts.yml"


class Monitoring(unittest.TestCase):
    def test_every_metric_used_by_the_alert_rules_exists_and_labels_hold_no_personal_data(self):
        u = create_user("mon", ["consumer"])
        op = create_user("monop", ["control"], otp_secret=kc.OTP_SECRET)
        try:
            tokens("zangar-client", u)
            for _ in range(7):
                login("zangar-control", dict(op, password="wrong-password-123"))   # failed logins + lockout
            import json
            t = tokens("zangar-client", u)
            kc.refresh("zangar-client", t["refresh_token"]); kc.refresh("zangar-client", t["refresh_token"])   # second use = refresh error
            body = http("GET", "http://127.0.0.1:9000/metrics")[1]
            exprs = re.findall(r"expr:\s*(.+)", RULES.read_text())
            used = {m for e in exprs for m in re.findall(r"\b([a-z][a-z0-9_]+)\s*\{", e)}
            self.assertTrue(len(used) >= 6, used)
            for m in sorted(used - {"up"}):
                self.assertRegex(body, r"(?m)^" + re.escape(m) + r"[{ ]", f"metric {m} not exposed")
            for needed in ('event="login"', 'event="user_disabled_by_temporary_lockout"', 'event="refresh_token"'):
                self.assertIn(needed, body)
            for line in body.splitlines():
                if line.startswith("keycloak_user_events_total"):
                    self.assertNotIn(u["username"], line); self.assertNotIn(u["phone"], line); self.assertNotIn(op["username"], line)
        finally:
            delete_user(u); delete_user(op)


if __name__ == "__main__":
    unittest.main()
