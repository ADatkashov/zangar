"""The runtime DB_URL TLS switch and the workflows that use it."""
import importlib.util
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
_spec = importlib.util.spec_from_file_location("db_url_tls", ROOT / "infrastructure/scripts/db_url_tls.py")
tls = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(tls)
VERIFIED = "jdbc:postgresql://h:5432/d?sslmode=verify-full&sslfactory=org.postgresql.ssl.DefaultJavaSSLFactory"


class DbUrlTlsTest(unittest.TestCase):
    def test_switches_both_ways_and_is_idempotent(self):
        required = "jdbc:postgresql://h:5432/d?sslmode=require"
        self.assertEqual(VERIFIED, tls.with_tls(required, "verify-full"))
        self.assertEqual(VERIFIED, tls.with_tls(VERIFIED, "verify-full"))
        self.assertEqual(required, tls.with_tls(VERIFIED, "require"))

    def test_keeps_other_parameters_and_refuses_other_urls(self):
        self.assertIn("connectTimeout=10&sslmode=require",
                      tls.with_tls("jdbc:postgresql://h/d?connectTimeout=10&sslmode=disable", "require"))
        with self.assertRaises(ValueError):
            tls.with_tls("postgresql://h/d", "verify-full")

    def test_rotation_and_deploy_use_it(self):
        for service in ("home-services", "beauty", "feature-flags"):
            rotate = (ROOT / f".github/workflows/{service}-db.yml").read_text()
            self.assertIn("db_url_tls.py verify-full | $rp put DB_URL", rotate)
            deploy = (ROOT / f".github/workflows/{service}-deploy.yml").read_text()
            self.assertIn("options: [keep, verify-full, require]", deploy)
            self.assertIn('db_url_tls.py "$DB_TLS"', deploy)


if __name__ == "__main__":
    unittest.main()
