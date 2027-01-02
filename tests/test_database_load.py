"""Pure parts of the database load harness; no Docker, no database."""
import importlib.util
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
HARNESS = ROOT / "infrastructure/database-load"
spec = importlib.util.spec_from_file_location("loadtest", HARNESS / "loadtest.py")
loadtest = importlib.util.module_from_spec(spec)
spec.loader.exec_module(loadtest)


class DatabaseLoadTest(unittest.TestCase):
    def test_nearest_rank_percentiles_of_a_pgbench_log(self):
        log = "".join(f"0 {i} {i * 1000} 0 1700000000 1\n" for i in range(100, 0, -1))
        result = loadtest.summarize(loadtest.parse_log(log), 10)
        self.assertEqual((100, 10.0, 50.0, 95.0, 99.0, 100.0),
                         tuple(result[k] for k in ("transactions", "tps", "p50", "p95", "p99", "max")))

    def test_repetitions_report_the_median_and_keep_every_violation(self):
        runs = [{"tps": t, "invariant_violations": v} for t, v in ((10, 0), (30, 1), (20, 0))]
        merged = loadtest.merge(runs)
        self.assertEqual((20, 10, 30, 1), tuple(merged[k] for k in ("tps", "tps_min", "tps_max", "invariant_violations")))

    def test_every_scenario_has_a_script_and_every_script_is_run(self):
        for service, reads in loadtest.READS.items():
            scripts = {p.stem for p in (HARNESS / "workload" / service).glob("*.sql")}
            writes = loadtest.WRITES + (loadtest.HOME_WRITES if service == "home-services" else [])
            self.assertEqual(set(reads + writes), scripts, service)
        for base, _, _ in loadtest.VARIANTS.values():
            self.assertIn(base, loadtest.READS["home-services"] + loadtest.WRITES)

    def test_indexes_of_java_migrations_are_built_too(self):
        indexes = loadtest.java_indexes(loadtest.ROOT, "home-services")
        self.assertIn("CREATE INDEX IF NOT EXISTS idx_payment_intent_order ON payment_intent (order_id, created_at DESC)",
                      indexes)
        source = (loadtest.ROOT / "services/home-services/src/main/java/db/migration").glob("V*.java")
        built = sum(len(re.findall(r'"idx_\w+"', p.read_text())) for p in source)
        self.assertEqual(built, len(indexes))

    def test_the_harness_has_no_external_targets(self):
        source = (HARNESS / "loadtest.py").read_text()
        self.assertIn('"network", "create", "--internal"', source)
        for path in HARNESS.rglob("*"):
            if path.is_file() and path.suffix in (".py", ".sql"):
                self.assertIsNone(re.search(r"neon\.tech|onrender\.com|https?://", path.read_text()), path.name)


if __name__ == "__main__":
    unittest.main()
