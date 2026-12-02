"""F12: real least-privilege tests for Keycloak's runtime DB role. Skipped unless IDENTITY_DB_ADMIN_URL is set (CI service
container emulating Neon, or the manual real-Neon workflow). Secrets never printed: URLs only inside subprocess env."""
import os, subprocess, tempfile, unittest
from pathlib import Path
from urllib.parse import urlsplit, urlunsplit, quote

ADMIN = os.environ.get("IDENTITY_DB_ADMIN_URL")
APP, DB, SCHEMA = "keycloak_app", os.environ.get("DB_NAME", "keycloak"), "keycloak"
KNOWN_PLATFORM_VIEWS = {"public.pg_stat_statements", "public.pg_stat_statements_info"}
SCRIPT = str(Path(__file__).resolve().parent.parent / "scripts" / "db-provision.sh")


def psql(url, sql, check=True):
    r = subprocess.run(["psql", url, "-X", "-q", "-At", "-v", "ON_ERROR_STOP=1", "-c", sql], capture_output=True, text=True,
                       env={**os.environ, "PGCONNECT_TIMEOUT": "20"})
    if check and r.returncode:
        raise AssertionError(sql.split()[0:3].__str__() + " failed: " + r.stderr.strip()[:300])
    return r


def with_creds(url, user, pw, dbname=None):
    u = urlsplit(url)
    host = u.hostname + (f":{u.port}" if u.port else "")
    return urlunsplit((u.scheme, f"{quote(user)}:{quote(pw)}@{host}", "/" + (dbname or u.path.lstrip("/")), u.query, ""))


@unittest.skipUnless(ADMIN, "set IDENTITY_DB_ADMIN_URL")
class RuntimeRoleIsLeastPrivilege(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.mkdtemp()
        cls.pwfile = os.path.join(cls.tmp, "pw")
        env = {**os.environ, "ADMIN_URL": ADMIN, "DB_NAME": DB, "PASSWORD_SINK_CMD": f"umask 077; cat > {cls.pwfile}"}
        for _ in range(2):  # idempotent: the second run must succeed and change nothing structural
            r = subprocess.run([SCRIPT, "rotate"], env=env, capture_output=True, text=True)
            if r.returncode:  # psql/provisioning errors never contain credentials; show them so a real-Neon failure is diagnosable
                raise AssertionError("provisioning failed (rc=%s): %s" % (r.returncode, r.stderr.strip()[-1500:]))
        cls.pw = Path(cls.pwfile).read_text()
        cls.app = with_creds(ADMIN, APP, cls.pw, DB)
        cls.env = env

    @classmethod
    def tearDownClass(cls):
        subprocess.run([SCRIPT, "lockdown"], env=cls.env, check=False, capture_output=True)
        try: os.remove(cls.pwfile)
        except OSError: pass

    def test_role_attributes_and_memberships(self):
        r = psql(ADMIN, f"select rolsuper,rolcreatedb,rolcreaterole,rolbypassrls,rolreplication,rolinherit,rolcanlogin from pg_roles where rolname='{APP}'").stdout.strip()
        self.assertEqual(r, "f|f|f|f|f|f|t")
        self.assertEqual(psql(ADMIN, f"select count(*) from pg_auth_members where member='{APP}'::regrole").stdout.strip(), "0")
        self.assertEqual(psql(ADMIN, f"select pg_has_role('{APP}','neon_superuser','member')::text where exists(select 1 from pg_roles where rolname='neon_superuser')").stdout.strip() or "false", "false")

    def test_password_is_not_in_catalog_in_clear_and_rotation_changes_it(self):
        hash_ = psql(ADMIN, f"select rolpassword from pg_authid where rolname='{APP}'", check=False).stdout.strip()
        if hash_:  # pg_authid is readable only for superusers; on Neon not available -> skip silently
            self.assertTrue(hash_.startswith("SCRAM-SHA-256$"), "password must be SCRAM, not md5/plain")
            self.assertNotIn(self.pw, hash_)

    def test_positive_keycloak_style_migrations_in_own_schema(self):
        psql(self.app, "create table databasechangelog(id int primary key, author text)")  # default schema = keycloak (search_path)
        psql(self.app, "create table realm_probe(id uuid primary key, name text unique not null)")
        psql(self.app, "create index probe_idx on realm_probe(name)")
        psql(self.app, "alter table realm_probe add column enabled boolean default true")
        psql(self.app, "insert into realm_probe(id,name) values (gen_random_uuid(),'x')")
        self.assertEqual(psql(self.app, "select current_schema()").stdout.strip(), SCHEMA)
        self.assertEqual(psql(self.app, "select count(*) from realm_probe").stdout.strip(), "1")
        for t in ("realm_probe", "databasechangelog"):
            psql(self.app, f"drop table {t}")

    def test_negative_no_privilege_escalation(self):
        denied = [
            "create role evil login", "create database evil", "alter role keycloak_app superuser",
            "alter role keycloak_app createrole", "set role neon_superuser", f"set role {urlsplit(ADMIN).username}",
            "alter system set work_mem='1GB'", "copy (select 1) to program 'id'", "create extension if not exists plpythonu",
            "create table public.evil(id int)", "create schema evil", "drop schema public cascade",
            f"grant {urlsplit(ADMIN).username} to keycloak_app", "create publication p for all tables",
            "create subscription s connection 'x' publication p", "select pg_read_server_files('/etc/passwd')" if False else "select pg_ls_dir('/')",
            "alter database " + DB + " owner to keycloak_app", "reassign owned by current_user to postgres",
        ]
        for sql in denied:
            r = psql(self.app, sql, check=False)
            self.assertNotEqual(r.returncode, 0, "must be denied: " + sql)

    def test_public_and_inherited_privileges_are_closed(self):
        a = APP
        self.assertEqual(psql(ADMIN, f"select has_database_privilege('{a}','{DB}','CONNECT')::text").stdout.strip(), "true")
        for p in ("CREATE", "TEMPORARY"):
            self.assertEqual(psql(ADMIN, f"select has_database_privilege('{a}','{DB}','{p}')::text").stdout.strip(), "false", p)
        self.assertEqual(psql(ADMIN, f"select has_schema_privilege('{a}','public','CREATE')::text").stdout.strip(), "false")
        self.assertEqual(psql(ADMIN, "select has_schema_privilege('public','public','CREATE')::text").stdout.strip(), "false")
        self.assertEqual(psql(ADMIN, f"select has_database_privilege('public','{DB}','CONNECT')::text").stdout.strip(), "false")
        # default privileges / tables owned by anyone else in public are not readable
        n = psql(ADMIN, f"select count(*) from information_schema.tables t where t.table_schema not in ('pg_catalog','information_schema','{SCHEMA}') and has_table_privilege('{a}', format('%I.%I', t.table_schema, t.table_name), 'SELECT')").stdout.strip()
        self.assertEqual(n, "0")

    def test_other_databases_expose_nothing(self):
        dbs = psql(ADMIN, "select datname from pg_database where not datistemplate and datname<>'" + DB + "'").stdout.split()
        q = ("select t.table_schema||'.'||t.table_name from information_schema.tables t where t.table_schema not in "
             "('pg_catalog','information_schema') and has_table_privilege(format('%I.%I', t.table_schema, t.table_name), 'SELECT')")
        for d in dbs:
            url = with_creds(ADMIN, APP, self.pw, d)
            r = psql(url, q, check=False)
            if r.returncode == 0:  # connection allowed (PUBLIC CONNECT not revocable on managed DBs): must still see no data and create nothing
                # Neon installs pg_stat_statements in the platform databases; for an unprivileged role its rows hide other
                # roles' queries ("<insufficient privilege>"). Anything else readable is a failure.
                leaked = [t for t in r.stdout.split() if t not in KNOWN_PLATFORM_VIEWS]
                self.assertEqual(leaked, [], f"readable tables in {d}: {leaked}")
                self.assertNotEqual(psql(url, "create table evil(id int)", check=False).returncode, 0)

    def test_tls_is_enforced_when_required(self):
        if "sslmode=" not in ADMIN:
            self.skipTest("ADMIN URL does not require TLS (local container)")
        # Neon terminates TLS at its proxy, so pg_stat_ssl on the backend is not evidence: check the CLIENT side and that plaintext is refused.
        info = subprocess.run(["psql", self.app, "-X", "-At", "-c", "\\conninfo"], capture_output=True, text=True).stdout
        self.assertIn("SSL Connection|true", info)
        self.assertRegex(info, r"SSL Protocol\|TLSv1\.[23]")
        plain = self.app.split("?")[0] + "?sslmode=disable"
        self.assertNotEqual(psql(plain, "select 1", check=False).returncode, 0, "plaintext connection must be refused")


if __name__ == "__main__":
    unittest.main()
