import unittest

from scripts.ci import migrations

HOME = "services/home-services/src/main/resources/db/migration/"


def sql(version, module=HOME, name="change"):
    return f"{module}V{version}__{name}.sql"


class CheckTest(unittest.TestCase):
    def check(self, base, head, settings=None):
        return migrations.check(base, head, base, settings)

    def test_new_version_above_the_base_is_accepted(self):
        base = {sql(1): "a"}
        self.assertEqual([], self.check(base, {**base, sql(2): "b"}))

    def test_new_version_below_the_base_must_renumber(self):
        base = {sql(5): "a"}
        errors = self.check(base, {**base, sql(4, name="late"): "b"})
        self.assertEqual(1, len(errors))
        self.assertIn("not above V5", errors[0])

    def test_file_name_flyway_would_ignore(self):
        errors = self.check({}, {HOME + "V2_missing_underscore.sql": "a"})
        self.assertIn("silently ignores", errors[0])

    def test_published_java_migration_must_not_change(self):
        path = "services/home-services/src/main/java/db/migration/V3__backfill.java"
        errors = self.check({path: "a"}, {path: "b"})
        self.assertIn("published migration changed", errors[0])

    def test_module_without_a_database_is_reported(self):
        path = "services/unknown/src/main/resources/db/migration/V1__init.sql"
        self.assertIn("no database", self.check({}, {path: "a"})[0])

    def test_trailing_zero_is_the_same_version(self):
        self.assertEqual(migrations.parse(sql("2.0"))["version"], migrations.parse(sql("2"))["version"])


class CollisionTest(unittest.TestCase):
    @staticmethod
    def added(path, blob):
        return {"filename": path, "status": "added", "sha": blob}

    def test_lowest_pull_request_keeps_a_contested_version(self):
        must, _ = migrations.analyze_collisions(
            {11: [self.added(sql(2, name="one"), "x")], 12: [self.added(sql(2, name="two"), "y")]}, {sql(1): "a"})
        self.assertEqual([12], sorted(must))
        self.assertIn("#11", must[12][0])

    def test_merge_order_hazard_without_a_collision(self):
        must, hazards = migrations.analyze_collisions(
            {11: [self.added(sql(3), "x")], 12: [self.added(sql(2), "y")]}, {sql(1): "a"})
        self.assertEqual({}, must)
        self.assertIn("safe order: #12 first", hazards[0])


class PlanTest(unittest.TestCase):
    def test_migration_selects_its_database(self):
        self.assertEqual(["home-services"], migrations.plan([sql(9)]))

    def test_shared_library_selects_every_database(self):
        path = "platform/db-routing/src/main/resources/db/migration/platform/V9__registry.sql"
        users = [n for n, spec in migrations.DATABASES.items() if migrations.REGISTRY in spec["modules"]]
        self.assertEqual(sorted(users), migrations.plan([path]))

    def test_unrelated_file_selects_nothing(self):
        self.assertEqual([], migrations.plan(["README.md"]))


if __name__ == "__main__":
    unittest.main()
