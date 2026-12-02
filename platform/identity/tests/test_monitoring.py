"""Alert rules must reference metrics that really exist in Keycloak's /metrics (checked after generating the events)."""
import re, unittest
from pathlib import Path
import kc
from kc import create_user, delete_user, http, login, new_phone, phone_start, sms_code, submit, tokens

RULES = Path(__file__).resolve().parent.parent / "monitoring" / "alerts.yml"
DASHBOARD = Path(__file__).resolve().parent.parent / "monitoring" / "grafana-dashboard.json"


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
            ph = new_phone()   # one OTP request + one wrong code so the zangar_otp_* / zangar_sms_* series exist
            opener, ver, _s, pbody, _ = phone_start("zangar-client", ph)
            code = sms_code(ph)
            submit(opener, pbody, "code", "000000" if code != "000000" else "111111", "zangar-client", ver)
            body = http("GET", "http://127.0.0.1:9000/metrics")[1]
            dash = DASHBOARD.read_text()
            import json as _j
            for t in [t["expr"] for p_ in _j.loads(dash)["panels"] for t in p_["targets"]]:
                for m in set(re.findall(r"\b([a-z][a-z0-9_]+)\s*\{", t)):
                    self.assertRegex(body, r"(?m)^" + re.escape(m) + r"[{ ]", f"dashboard metric {m} not exposed")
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
