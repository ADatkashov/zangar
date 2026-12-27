"""The temporary DEV elevation of the phone-OTP limit: bounded, removable, DEV only (no Keycloak needed)."""
import contextlib, io, sys, time, unittest
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))
import dev_otp_limits
import kc_realm


class FakeAdmin:
    """One phone-OTP step per browser flow, config kept in memory."""
    def __init__(self):
        self.configs = {}

    def get(self, path, ok404=False):
        if path.endswith("/executions"):
            alias = path.split("/")[-2]
            self.configs.setdefault(alias, {"id": alias, "config": {"otp.allow.registration": "false", "otp.rate.phone.hour": "50"}})
            return [{"providerId": "zangar-phone-otp", "authenticationConfig": alias, "level": 0, "requirement": "REQUIRED"}]
        cfg = self.configs[path.split("/")[-1]]
        return {"id": cfg["id"], "config": dict(cfg["config"])}

    def write(self, method, path, data, what):
        self.configs[data["id"]] = data


class ElevationTest(unittest.TestCase):
    def setUp(self):
        self.realm, self.clients = kc_realm.desired_state("dev")

    def tearDown(self):
        kc_realm.desired_state("dev")

    def run_mode(self, admin, mode, limit=20, minutes=60):
        want = dev_otp_limits.wanted(mode, limit, minutes, "tester/run-1", time.time())
        with contextlib.redirect_stdout(io.StringIO()):
            return dev_otp_limits.apply(admin, self.realm["realm"], self.clients, want)

    def test_elevate_then_restore_base(self):
        admin = FakeAdmin()
        found, changed = self.run_mode(admin, "elevate", minutes=30)
        self.assertEqual((found, changed), (found, found))
        self.assertGreater(found, 0)
        for cfg in (c["config"] for c in admin.configs.values()):
            self.assertEqual((cfg["otp.rate.phone.hour"], cfg["otp.elevated.phone.hour"], cfg["otp.elevated.by"]), ("5", "20", "tester/run-1"))
            self.assertAlmostEqual(int(cfg["otp.elevated.until"]), time.time() + 1800, delta=30)
        self.run_mode(admin, "base")
        for cfg in (c["config"] for c in admin.configs.values()):
            self.assertEqual(cfg["otp.rate.phone.hour"], "5")
            self.assertFalse(set(cfg) & set(kc_realm.ELEVATION_KEYS))

    def test_bounds(self):
        for limit, minutes in ((5, 60), (51, 60), (20, 0), (20, 121)):
            with self.assertRaises(SystemExit):
                dev_otp_limits.wanted("elevate", limit, minutes, "x", time.time())

    def test_drift_check_tolerates_only_a_bounded_elevation_on_dev(self):
        now = int(time.time())
        elevated = lambda until: {"otp.rate.phone.hour": "5", "otp.elevated.phone.hour": "20", "otp.elevated.until": str(until)}
        with contextlib.redirect_stdout(io.StringIO()) as out:
            self.assertEqual(kc_realm.without_elevation(elevated(now + 600), "a"), {"otp.rate.phone.hour": "5"})
            self.assertEqual(kc_realm.without_elevation(elevated(now - 600), "a"), {"otp.rate.phone.hour": "5"})
        self.assertIn("NOTE temporary OTP limit elevation", out.getvalue())
        forever = elevated(now + 10 * 3600)
        self.assertEqual(kc_realm.without_elevation(forever, "a"), forever)
        kc_realm.ELEVATION_TOLERATED = False  # what desired_state("prod"/"test") sets
        self.assertEqual(kc_realm.without_elevation(elevated(now + 600), "a"), elevated(now + 600))

    def test_workflow_is_manual_main_only_and_dev_only(self):
        text = (Path(__file__).resolve().parents[3] / ".github/workflows/identity-dev-otp-limits.yml").read_text(encoding="utf-8")
        triggers = text.split("\non:\n", 1)[1].split("\npermissions:", 1)[0]
        self.assertEqual([l.strip() for l in triggers.splitlines() if l.startswith("  ") and not l.startswith("   ")], ["workflow_dispatch:"])
        self.assertIn("if: github.ref == 'refs/heads/main'", text)
        self.assertIn("environment: dev", text)
        self.assertNotIn("identity-prod", text)


if __name__ == "__main__":
    unittest.main()
