"""Least-privilege proof for the Home Services runtime role. Needs HS_DB_ADMIN_URL (the migration owner, on a database that ALREADY holds
the migrated schema). Order under test: role -> grants -> verify, run twice (idempotent). Passwords never printed; only subprocess env."""
import os, subprocess, tempfile, unittest
from pathlib import Path
from urllib.parse import quote, urlsplit, urlunsplit

ADMIN = os.environ.get("HS_DB_ADMIN_URL")
APP = os.environ.get("APP_ROLE", "home_services_app")
SCRIPT = str(Path(__file__).resolve().parent.parent / "db-provision.sh")
TABLES = ["partner", "partner_member", "service_offer", "booking_request", "specialist", "estimate", "estimate_line", "booking_photo", "review", "dispute", "booking_event"]


def psql(url, sql, check=True):
    r = subprocess.run(["psql", url, "-X", "-q", "-At", "-v", "ON_ERROR_STOP=1", "-c", sql], capture_output=True, text=True,
                       env={**os.environ, "PGCONNECT_TIMEOUT": "20"})
    if check and r.returncode:
        raise AssertionError(sql[:60] + " failed: " + r.stderr.strip()[:300])
    return r


def with_creds(url, user, pw):
    u = urlsplit(url)
    host = u.hostname + (f":{u.port}" if u.port else "")
    return urlunsplit((u.scheme, f"{quote(user)}:{quote(pw)}@{host}", u.path, u.query, ""))


@unittest.skipUnless(ADMIN, "set HS_DB_ADMIN_URL")
class RuntimeRoleIsLeastPrivilege(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.mkdtemp()
        cls.pwfile = os.path.join(cls.tmp, "pw")
        cls.env = {**os.environ, "ADMIN_URL": ADMIN, "APP_ROLE": APP, "PASSWORD_SINK_CMD": f"umask 077; cat > {cls.pwfile}"}
        for _ in range(2):  # a second run must succeed and change nothing structural
            for mode in ("role", "grants", "rotate"):
                r = subprocess.run([SCRIPT, mode], env=cls.env, capture_output=True, text=True)
                if r.returncode:
                    raise AssertionError(f"{mode} failed rc={r.returncode}: {r.stderr.strip()[-800:]}")
        cls.app = with_creds(ADMIN, APP, Path(cls.pwfile).read_text())

    @classmethod
    def tearDownClass(cls):
        subprocess.run([SCRIPT, "lockdown"], env=cls.env, check=False, capture_output=True)
        try: os.remove(cls.pwfile)
        except OSError: pass


    def test_role_attributes_and_no_memberships(self):
        self.assertEqual("f|f|f|f|f|f|t", psql(ADMIN, f"select rolsuper,rolcreatedb,rolcreaterole,rolbypassrls,rolreplication,rolinherit,rolcanlogin from pg_roles where rolname='{APP}'").stdout.strip())
        self.assertEqual("0", psql(ADMIN, f"select count(*) from pg_auth_members where member='{APP}'::regrole").stdout.strip())

    def test_runtime_can_use_the_tables(self):
        for t in TABLES:
            psql(self.app, f"select count(*) from {t}")
        # writes inside a transaction that is rolled back (the role cannot DELETE, so nothing is left behind)
        sql = ("begin; insert into partner(id,name) values (gen_random_uuid(),'privilege-test'); "
               "update partner set name='x' where name='privilege-test'; rollback;")
        psql(self.app, sql)

    def test_runtime_cannot_change_schema_or_remove_data(self):
        for sql in ("create table pwn(x int)", "alter table partner add column pwn int", "drop table partner", "truncate partner",
                    "delete from partner", "create index pwn on partner(name)", "create schema pwn", "create extension pgcrypto"):
            r = psql(self.app, sql, check=False)
            self.assertNotEqual(0, r.returncode, f"must be refused: {sql}")
            self.assertRegex(r.stderr, r"permission denied|must be owner|not allowed", sql)

    def test_audit_trail_is_append_only_for_the_runtime_role(self):
        for sql in ("update booking_event set action='x'", "delete from booking_event", "truncate booking_event"):
            r = psql(self.app, sql, check=False)
            self.assertNotEqual(0, r.returncode, f"must be refused: {sql}")
            self.assertRegex(r.stderr, r"permission denied", sql)

    def test_runtime_cannot_read_migration_history_or_become_owner(self):
        for sql in ("select * from flyway_schema_history", "set role home_services_migrator", "create role pwn"):
            self.assertNotEqual(0, psql(self.app, sql, check=False).returncode, sql)

    def test_migration_history_present_after_flyway(self):
        n = psql(ADMIN, "select count(*) from flyway_schema_history where success").stdout.strip()
        self.assertGreaterEqual(int(n), 2)


if __name__ == "__main__":
    unittest.main()
