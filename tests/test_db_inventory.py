"""Offline: the table ownership file must match the tables the service migrations create."""
import importlib.util
import re
import subprocess
import unittest
from pathlib import Path
from unittest import mock

import yaml

from scripts.db_inventory import OWNERSHIP, _diagram, classify_fk, drift

ROOT = Path(__file__).resolve().parents[1]
# The lookahead rejects the schema of a generated name such as format('CREATE TABLE public.%I', ...).
NAME = r'(?:(?:"public"|public)\.)?"?([a-z_][a-z0-9_]*)(?![a-z0-9_.]|"\.)"?'
STATEMENT = re.compile(
    rf"\bCREATE\s+(?:UNLOGGED\s+)?TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?{NAME}(?P<partition>\s+PARTITION\s+OF\b)?"
    rf"|\bDROP\s+TABLE\s+(?:IF\s+EXISTS\s+)?(?P<dropped>{NAME}(?:\s*,\s*{NAME})*)"
    rf"|\bALTER\s+TABLE\s+(?:IF\s+EXISTS\s+)?(?:ONLY\s+)?{NAME}\s+"
    rf"(?:RENAME\s+TO\s+{NAME}|ATTACH\s+PARTITION\s+{NAME})",
    re.IGNORECASE)


def apply_sql(tables, sql):
    """Replay table creation, removal and renaming; partitions never count as tables of their own."""
    sql = re.sub(r"--[^\n]*|/\*.*?\*/", " ", sql, flags=re.DOTALL)
    for match in STATEMENT.finditer(sql):
        created, partition, dropped = match.group(1), match.group("partition"), match.group("dropped")
        altered, renamed, attached = match.group(6), match.group(7), match.group(8)
        if created and not partition:
            tables.add(created.lower())
        elif dropped:
            for item in dropped.split(","):
                tables.discard(item.strip().replace('"', "").split(".")[-1].lower())
        elif renamed and altered.lower() in tables:
            tables.remove(altered.lower())
            tables.add(renamed.lower())
        elif attached:
            tables.discard(attached.lower())
    return tables


def migrated_tables(service):
    files = list((ROOT / "services" / service / "src/main/resources/db/migration").glob("V*.sql"))
    if service == "platform-core":  # its hub tables come from the shared module (ADR-025)
        files += (ROOT / "platform/global-data/src/main/resources/zangar-global/db/migration/platform-core").glob("V*.sql")
    tables = set()
    for path in sorted(files, key=lambda p: [int(n) for n in p.name.split("__")[0][1:].split("_")]):
        apply_sql(tables, path.read_text())
    return tables


class OwnershipTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ownership = yaml.safe_load(OWNERSHIP.read_text())

    def test_every_service_with_migrations_is_covered(self):
        services = {p.parts[-7] for p in ROOT.glob("services/*/src/main/resources/db/migration/V1__*.sql")}
        services.discard("geography")  # CI fixture, never a production database (service-registry)
        self.assertEqual(services, set(self.ownership["tables"]))

    def test_file_matches_migrations(self):
        for service, tables in self.ownership["tables"].items():
            with self.subTest(service=service):
                migrated = migrated_tables(service)
                self.assertEqual([], sorted(migrated - set(tables)), "tables without an owner")
                self.assertEqual([], sorted(set(tables) - migrated), "tables that do not exist")

    def test_every_entry_is_complete(self):
        databases = set(self.ownership["databases"]) - {"keycloak"}
        for service, tables in self.ownership["tables"].items():
            for name, entry in tables.items():
                with self.subTest(table=f"{service}.{name}"):
                    self.assertIn(entry["target_database"], databases)
                    self.assertIn(entry["placement"], {"global", "shard-local", "reference-replicated"})
                    self.assertIn(entry["migration"], {"stay", "add-city-key", "replicate-reference",
                                                       "move-to-platform", "split", "retire"})
                    for key in ("domain", "module", "current_schema", "target_schema", "partition_key"):
                        self.assertTrue(entry[key], key)
                    if entry["placement"] == "shard-local":
                        self.assertEqual("city_id", entry["shard_key"])
                        self.assertTrue(entry["shard_key_source"])
                    else:
                        self.assertEqual("none", entry["shard_key"])
                    self.assertEqual([], sorted(set(entry["dependencies"]) - set(tables)))
                    self.assertEqual([], sorted(set(entry.get("plain_references", [])) - set(tables)))

    def test_module_is_a_real_java_package(self):
        for service, tables in self.ownership["tables"].items():
            for module in {entry["module"] for entry in tables.values()}:
                with self.subTest(module=module):
                    path = ROOT / "services" / service / "src/main/java" / module.replace(".", "/")
                    self.assertTrue(path.is_dir())

    def test_feature_flags_move_to_the_platform_database(self):
        for entry in self.ownership["tables"]["feature-flags"].values():
            self.assertEqual("platform_db", entry["target_database"])


class ParserTest(unittest.TestCase):
    def test_partitioning_keeps_only_the_parent(self):
        tables = apply_sql(set(), """
            CREATE TABLE event (id int);
            ALTER TABLE event RENAME TO event_legacy;
            CREATE TABLE IF NOT EXISTS public.event (id int) PARTITION BY RANGE (id);
            CREATE TABLE event_default PARTITION OF event DEFAULT;
            ALTER TABLE event ATTACH PARTITION event_legacy FOR VALUES FROM (0) TO (1);
            -- CREATE TABLE commented (id int);
            EXECUTE format('CREATE TABLE public.%I PARTITION OF public.%I DEFAULT', p, q);
        """)
        self.assertEqual({"event"}, tables)

    def test_quoted_schema(self):
        tables = apply_sql(set(), """
            CREATE TABLE "public"."new_table"(id int);
            CREATE TABLE public."other"(id int);
            CREATE TABLE "public".plain(id int);
            EXECUTE format('CREATE TABLE "public".%I (id int)', p);
            DROP TABLE "public"."other";
        """)
        self.assertEqual({"new_table", "plain"}, tables)

    def test_drop_and_rename(self):
        tables = apply_sql(set(), "CREATE TABLE a (i int); CREATE TABLE b (i int); CREATE TABLE c (i int);"
                                  "DROP TABLE IF EXISTS a, b; ALTER TABLE c RENAME TO d;"
                                  "ALTER TABLE d RENAME COLUMN i TO j;")
        self.assertEqual({"d"}, tables)


class BoundaryTest(unittest.TestCase):
    @staticmethod
    def entry(database, placement, source=""):
        return {"target_database": database, "placement": placement, "shard_key_source": source}

    def test_classification(self):
        offer = self.entry("home_db", "shard-local", "service_offer.city")
        cases = [
            ("cross-database", offer, self.entry("platform_db", "global")),
            ("replica-required", offer, self.entry("platform_db", "reference-replicated")),
            ("cross-database", self.entry("platform_db", "global"),
             self.entry("home_db", "reference-replicated")),
            ("cross-shard", offer, self.entry("home_db", "global")),
            ("cross-shard", self.entry("home_db", "reference-replicated"), offer),
            ("colocation-risk", offer, self.entry("home_db", "shard-local", "specialist -> partner.city")),
            ("local", offer, self.entry("home_db", "reference-replicated")),
            ("local", offer, offer),
        ]
        for expected, child, parent in cases:
            with self.subTest(expected=expected, child=child, parent=parent):
                self.assertEqual(expected, classify_fk(child, parent))

    def test_drift_reports_both_directions_and_dependencies(self):
        catalog = {"a": {"fks": [{"parent": "b"}]}, "b": {"fks": []}, "new": {"fks": []}}
        tables = {"a": {"dependencies": []}, "b": {"dependencies": []}, "gone": {"dependencies": []}}
        self.assertEqual(3, len(drift(tables, catalog)))

    def test_drift_reports_a_shard_key_source_column_that_does_not_exist(self):
        catalog = {"partner": {"fks": [], "columns": [["id", "uuid", False], ["city", "text", False]]}}
        tables = {"partner": {"dependencies": [], "shard_key_source": "partner.partner_id -> partner.city"}}
        self.assertEqual(["shard key source of partner: no column partner.partner_id"], drift(tables, catalog))


class ErdTest(unittest.TestCase):
    def test_unique_foreign_key_is_at_most_one_child(self):
        def fk(column, unique):
            return {"parent": "appointment", "columns": [column], "nullable": False, "unique": unique}

        catalog = {"child": {"columns": [["a_id", "uuid", False], ["b_id", "uuid", False]], "pk": ["a_id"],
                             "fks": [fk("a_id", True), fk("b_id", False)]}}
        diagram = "\n".join(_diagram(["child"], catalog))
        self.assertIn('appointment ||--o| child : "a_id"', diagram)
        self.assertIn('appointment ||--o{ child : "b_id"', diagram)


class DrillTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        spec = importlib.util.spec_from_file_location("dr_drill", ROOT / "infrastructure/database-dr/drill.py")
        cls.drill = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(cls.drill)

    def test_every_domain_with_grants_has_its_verifier(self):
        for domain in self.drill.DOMAINS:
            if domain.grants.is_file():
                with self.subTest(domain=domain.key):
                    self.assertTrue(domain.check_grants.is_file())

    def test_cleanup_failures_fail_the_run(self):
        def execute(drill, _):
            drill.containers, drill.volumes = ["c1", "c2"], ["v1"]

        failed = subprocess.CompletedProcess([], 1)
        with mock.patch.object(self.drill, "run", return_value=failed) as run, \
                mock.patch.object(self.drill.Drill, "execute", execute), \
                mock.patch.object(self.drill.Drill, "report") as report:
            self.assertEqual(1, self.drill.main([]))
        self.assertEqual(3, run.call_count)
        self.assertIn("volume rm -f v1", report.call_args.args[0])


if __name__ == "__main__":
    unittest.main()
