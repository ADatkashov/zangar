#!/usr/bin/env python3
"""ZANGAR database backup/restore and PITR drill on disposable local PostgreSQL 17 containers.

Never connects to Neon or any external database. All data is synthetic, all passwords and the age key are generated per run
and destroyed with the containers. Plaintext dumps never touch disk: they are piped straight into `age`.
Requires: docker, age, age-keygen, python3. See docs/database/BACKUP_DISASTER_RECOVERY.md.
"""
import argparse
import hashlib
import json
import os
import re
import secrets
import shutil
import subprocess
import sys
import tempfile
import time
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
PG_IMAGE = "postgres:17-alpine@sha256:84962f84a57fd2e6333de040999ad81cb6497e10bbf428579955fec06c5db325"
FLYWAY_IMAGE = "flyway/flyway:11-alpine@sha256:df06535dfd6559ae5f0628c4761013dfa4ea6a30cf6e34294931d8091f55a18f"


class Domain:
    def __init__(self, key, service, role_prefix, canary, probes, bad_migration, bad_update, extra=None,
                 schema=None, extra_first=False):
        self.key, self.service = key, service
        self.db = f"zangar_{key}"
        self.migrator, self.app = f"{role_prefix}_migrator", f"{role_prefix}_app"
        resources = ROOT / "services" / service / "src/main/resources"
        self.migrations = resources / "db/migration"
        self.grants = resources / "ops/runtime-grants.sql"
        # Home Services keeps its verifier next to its other CI scripts, outside the application resources.
        self.check_grants = resources / "ops/check-runtime-grants.sql"
        if not self.check_grants.is_file():
            self.check_grants = ROOT / "services" / service / "ops/check-runtime-grants.sql"
        self.seed = HERE / "seed" / f"{key}.sql"
        # A second migration set of the same database with its own history table: (directory, table).
        self.extra = (ROOT / extra[0], extra[1]) if extra else None
        # The schema both histories live in (None: public), and whether the second set migrates before the service's own.
        self.schema, self.extra_first = schema, extra_first
        self.canary, self.probes, self.bad_migration, self.bad_update = canary, probes, bad_migration, bad_update

    def present(self):
        return self.migrations.is_dir() and any(self.migrations.glob("V*.sql"))


# canary: a legitimate write made after a backup; probes: (SQLSTATE, statement) that the restored constraints must reject.
DOMAINS = [
    Domain("home_services", "home-services", "home_services",
           canary="INSERT INTO partner (id, name) VALUES (gen_random_uuid(), 'canary {tag}')",
           probes=[("23503", "INSERT INTO booking_event (booking_id, actor_role, actor_subject, action, to_status) VALUES (gen_random_uuid(), 'system', 'p', 'p', 'pending')"),
                   ("23514", "UPDATE review SET rating = 9"),
                   ("23505", "INSERT INTO booking_request SELECT (jsonb_populate_record(b, jsonb_build_object('id', gen_random_uuid()))).* FROM booking_request b LIMIT 1")],
           bad_migration="UPDATE partner SET name = 'CORRUPTED'; DELETE FROM review; CREATE TABLE drill_junk (x int);",
           bad_update="UPDATE booking_request SET status = 'cancelled'"),
    Domain("beauty", "beauty", "beauty",
           canary="INSERT INTO partner (id, name, city) VALUES (gen_random_uuid(), 'canary {tag}', 'almaty')",
           probes=[("23P01", "UPDATE appointment_request SET status = 'confirmed', slot_start = '2040-01-01+00', slot_end = '2040-01-01 01:00+00' WHERE specialist_id = (SELECT specialist_id FROM appointment_request LIMIT 1)"),
                   ("23514", "UPDATE review SET rating = 9"),
                   ("23503", "INSERT INTO appointment_event (appointment_id, actor_role, actor_subject, action, to_status) VALUES (gen_random_uuid(), 'system', 'p', 'p', 'pending')")],
           bad_migration="UPDATE partner SET name = 'CORRUPTED'; DELETE FROM review; CREATE TABLE drill_junk (x int);",
           bad_update="UPDATE appointment_request SET status = 'cancelled' WHERE status <> 'cancelled'"),
    Domain("feature_flags", "feature-flags", "flags",
           canary="INSERT INTO feature_flag (flag_key, enabled, updated_by) VALUES ('drill.canary_{tag}', true, 'drill')",
           probes=[("23514", "INSERT INTO feature_flag (flag_key) VALUES ('BAD KEY')"),
                   ("23505", "INSERT INTO feature_flag SELECT * FROM feature_flag LIMIT 1")],
           bad_migration="UPDATE feature_flag SET enabled = NOT enabled; DELETE FROM feature_flag_audit; CREATE TABLE drill_junk (x int);",
           bad_update="UPDATE feature_flag SET enabled = true",
           # platform_db also holds the shard registry, migrated by the same job from the routing library.
           extra=("platform/db-routing/src/main/resources/zangar-routing/db/migration/platform", "flyway_history_platform")),
    # The core schema of platform_db (ADR-025). On a real database it sits beside the feature-flags tables; the drill
    # restores it on its own. The channel tables migrate first, with their own history, as PlatformMigrationConfig does.
    Domain("platform_core", "platform-core", "platform_core",
           canary="INSERT INTO core.trust_erased_subject (subject_hash, pseudonym) "
                  "VALUES (md5('{tag}') || md5('{tag}'), 'erased:canary-{tag}')",
           probes=[("P0001", "UPDATE core.trust_audit_event SET action = 'changed'"),
                   ("23505", "INSERT INTO core.trust_erased_subject SELECT * FROM core.trust_erased_subject LIMIT 1")],
           bad_migration="DROP TRIGGER trust_audit_no_change ON core.trust_audit_event; "
                         "DELETE FROM core.trust_audit_event; CREATE TABLE core.drill_junk (x int);",
           bad_update="UPDATE core.trust_audit_event SET actor_subject = 'erased:wrong-' || id",
           extra=("platform/global-data/src/main/resources/zangar-global/db/migration/platform-core",
                  "flyway_history_global"),
           schema="core", extra_first=True),
]


class DrillError(Exception):
    pass


def check(condition, message):
    if not condition:
        raise DrillError(message)


def run(cmd, data=None, env=None, ok=True):
    proc = subprocess.run(cmd, input=data, capture_output=True, env={**os.environ, **(env or {})}, check=False)
    if ok and proc.returncode != 0:
        raise DrillError(f"command failed ({proc.returncode}): {' '.join(map(str, cmd[:8]))}...\n"
                         f"{proc.stderr.decode(errors='replace')[-3000:]}{proc.stdout.decode(errors='replace')[-1500:]}")
    return proc


def pipe(producer, consumer, stdout=None):
    """producer | consumer, failing if either side fails; stderr goes to files so nothing can deadlock."""
    with tempfile.TemporaryFile() as e1, tempfile.TemporaryFile() as e2:
        p1 = subprocess.Popen(producer, stdout=subprocess.PIPE, stderr=e1)
        p2 = subprocess.Popen(consumer, stdin=p1.stdout, stdout=stdout or subprocess.DEVNULL, stderr=e2)
        p1.stdout.close()
        rc2, rc1 = p2.wait(), p1.wait()
        if rc1 or rc2:
            e1.seek(0)
            e2.seek(0)
            raise DrillError(f"pipeline failed ({rc1}/{rc2}): {e1.read()[-1500:]!r} {e2.read()[-1500:]!r}")


def sha256(path):
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


class Postgres:
    def __init__(self, name):
        self.name = name

    def psql(self, db, sql, user="postgres", variables=(), ok=True):
        cmd = ["docker", "exec", "-i", self.name, "psql", "-X", "-q", "-At", "-U", user, "-d", db,
               "-v", "ON_ERROR_STOP=1", "-v", "VERBOSITY=verbose"]
        for key, value in variables:
            cmd += ["-v", f"{key}={value}"]
        proc = run(cmd, data=sql.encode(), ok=ok)
        return proc.stdout.decode().strip() if ok else proc

    def wait(self, seconds=90):
        deadline = time.time() + seconds
        while time.time() < deadline:
            # TCP, not the socket: the image's temporary initdb server listens on the socket only.
            if run(["docker", "exec", self.name, "pg_isready", "-h", "127.0.0.1"], ok=False).returncode == 0:
                return
            time.sleep(0.5)
        logs = run(["docker", "logs", "--tail", "30", self.name], ok=False)
        raise DrillError(f"{self.name} not ready: {logs.stderr.decode(errors='replace')}")


class Drill:
    def __init__(self, args):
        self.scale = args.scale
        self.prefix = f"zgdr-{secrets.token_hex(4)}"
        self.containers, self.volumes, self.network = [], [], None
        self.work = Path(tempfile.mkdtemp(prefix="zgdr-"))
        self.password = secrets.token_hex(24)
        self.timings, self.checks = {}, []
        self.domains = [d for d in DOMAINS if d.present()]
        self.skipped = [d.db for d in DOMAINS if not d.present()]
        self.report_dir = Path(args.report_dir) if args.report_dir else None
        self.manifest = {}
        self.migration_counts = {}

    # -- infrastructure -------------------------------------------------------------------------------------------------
    def timed(self, label, func, *a):
        start = time.monotonic()
        result = func(*a)
        self.timings[label] = round(time.monotonic() - start, 3)
        print(f"  [{self.timings[label]:8.3f}s] {label}", flush=True)
        return result

    def passed(self, text):
        self.checks.append(text)
        print(f"  PASS {text}", flush=True)

    def volume(self, suffix):
        name = f"{self.prefix}-{suffix}"
        run(["docker", "volume", "create", name])
        self.volumes.append(name)
        return name

    def start(self, suffix, docker_args=(), pg_args=()):
        name = f"{self.prefix}-{suffix}"
        self.containers.append(name)
        run(["docker", "run", "-d", "--name", name, "--network", self.network, "-e", "POSTGRES_PASSWORD",
             *docker_args, PG_IMAGE, *pg_args], env={"POSTGRES_PASSWORD": self.password})
        pg = Postgres(name)
        pg.wait()
        return pg

    def setup(self):
        for tool in ("docker", "age", "age-keygen"):
            check(shutil.which(tool), f"{tool} is required")
        check(self.domains, "no domain has migrations")
        for d in self.domains:
            self.snapshot(d)
        for image in (PG_IMAGE, FLYWAY_IMAGE):
            if run(["docker", "image", "inspect", image], ok=False).returncode:
                run(["docker", "pull", "-q", image])
        self.network = f"{self.prefix}-net"
        run(["docker", "network", "create", "--internal", self.network])
        self.key = self.work / "throwaway.agekey"
        run(["age-keygen", "-o", str(self.key)])
        self.key.chmod(0o600)
        self.recipient = run(["age-keygen", "-y", str(self.key)]).stdout.decode().strip()
        self.wal = self.volume("wal")
        run(["docker", "run", "--rm", "-v", f"{self.wal}:/wal", PG_IMAGE, "chown", "postgres:postgres", "/wal"])
        self.source = self.start("source", ["-v", f"{self.wal}:/wal"],
                                 ["-c", "wal_level=replica", "-c", "archive_mode=on",
                                  "-c", "archive_command=test ! -f /wal/%f && cp %p /wal/%f"])
        self.server_version = self.source.psql("postgres", "SHOW server_version")

    def snapshot(self, d):
        """Freeze this run's inputs: a checkout edited mid-run must not mix two versions of migrations and grants."""
        self.migration_counts[d.db] = len(list(d.migrations.glob("V*.sql")))
        target = self.work / "inputs" / d.key
        shutil.copytree(d.migrations, target / "migration")
        d.migrations = target / "migration"
        if d.extra:
            self.migration_counts[d.db] += len(list(d.extra[0].glob("V*.sql")))
            shutil.copytree(d.extra[0], target / "extra")
            d.extra = (target / "extra", d.extra[1])
        check(not d.grants.is_file() or d.check_grants.is_file(), f"{d.db}: runtime grants without a grant verifier")
        for attribute in ("grants", "check_grants"):
            path = getattr(d, attribute)
            if path.is_file():
                setattr(d, attribute, Path(shutil.copy(path, target / path.name)))

    def cleanup(self):
        """Attempt every removal; return the ones that failed so leftovers never pass silently."""
        commands = [["docker", "rm", "-f", "-v", name] for name in self.containers]
        commands += [["docker", "volume", "rm", "-f", name] for name in self.volumes]
        if self.network:
            commands.append(["docker", "network", "rm", self.network])
        failures = [" ".join(command) for command in commands if run(command, ok=False).returncode]
        shutil.rmtree(self.work, ignore_errors=True)  # includes the throwaway key and the encrypted artifacts
        if self.work.exists():
            failures.append(f"remove {self.work}")
        return failures

    # -- roles, schema, data --------------------------------------------------------------------------------------------
    def create_roles(self, pg):
        """Cluster globals are NOT inside pg_dump of one database: they must be recreated before any restore."""
        for d in self.domains:
            for role in (d.migrator, d.app):
                pg.psql("postgres", f"CREATE ROLE {role} LOGIN PASSWORD '{self.password}' NOSUPERUSER NOCREATEDB "
                                    "NOCREATEROLE NOREPLICATION NOINHERIT")

    def create_database(self, pg, d, name):
        """Database-level privileges are also outside a per-database dump: reapply isolation on every create."""
        pg.psql("postgres", f"CREATE DATABASE {name} OWNER {d.migrator}")
        pg.psql("postgres", f"REVOKE ALL ON DATABASE {name} FROM PUBLIC; GRANT CONNECT ON DATABASE {name} TO {d.app}")

    def flyway(self, pg, d, db, command, migrations=None, ok=True):
        schema = (f"-defaultSchema={d.schema}", f"-schemas={d.schema}", "-baselineOnMigrate=true",
                  "-baselineVersion=0") if d.schema else ()

        def one(directory, *options):
            return run(["docker", "run", "--rm", "--network", self.network, "-e", "FLYWAY_PASSWORD",
                        "-v", f"{directory}:/flyway/sql:ro", FLYWAY_IMAGE,
                        f"-url=jdbc:postgresql://{pg.name}:5432/{db}", f"-user={d.migrator}", *schema, *options, command],
                       env={"FLYWAY_PASSWORD": self.password}, ok=ok)

        def second():
            baseline = () if d.schema else ("-baselineOnMigrate=true", "-baselineVersion=0")
            one(d.extra[0], f"-table={d.extra[1]}", *baseline)

        if d.extra and d.extra_first and not migrations:
            second()
        result = one(migrations or d.migrations)
        if d.extra and not d.extra_first and not migrations:
            second()
        return result

    def migrate(self, d):
        self.create_database(self.source, d, d.db)
        self.flyway(self.source, d, d.db, "migrate")
        again = self.flyway(self.source, d, d.db, "migrate").stdout.decode()
        check("up to date" in again, f"{d.db}: second migrate was not a no-op")
        if d.grants.is_file():
            self.source.psql(d.db, d.grants.read_text(), user=d.migrator, variables=[("runtime_role", d.app)])
        if d.seed.is_file():
            self.source.psql(d.db, d.seed.read_text(), variables=[("scale", self.scale)])

    # -- verification ---------------------------------------------------------------------------------------------------
    def fingerprint(self, pg, db):
        """Per-table row count + content hash, Flyway history, constraints, indexes, triggers, ACLs and sequences."""
        # Partitions are read through their parent (rows counted once); their layout is compared in "partitions".
        tables = pg.psql(db, "SELECT format('%I.%I', n.nspname, c.relname) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace "
                             "WHERE c.relkind IN ('r','p') AND NOT c.relispartition "
                             "AND n.nspname NOT IN ('pg_catalog','information_schema') ORDER BY 1").splitlines()
        rows = "\nUNION ALL\n".join(
            f"SELECT '{t}', count(*), md5(coalesce(string_agg(md5(r::text), '' ORDER BY md5(r::text)), '')) FROM {t} r"
            for t in tables)
        content = {}
        for line in pg.psql(db, "SET TimeZone='UTC';\n" + rows).splitlines():
            table, count, digest = line.split("|")
            content[table] = [int(count), digest]
        ns = "n.nspname NOT IN ('pg_catalog','information_schema','pg_toast')"
        catalog = {
            "constraints": "SELECT c.conrelid::regclass, c.conname, c.convalidated, pg_get_constraintdef(c.oid) FROM pg_constraint c "
                           f"JOIN pg_namespace n ON n.oid=c.connamespace WHERE {ns}",
            "indexes": "SELECT i.indexrelid::regclass, i.indisvalid, pg_get_indexdef(i.indexrelid) FROM pg_index i "
                       f"JOIN pg_class c ON c.oid=i.indexrelid JOIN pg_namespace n ON n.oid=c.relnamespace WHERE {ns}",
            "partitions": "SELECT inhparent::regclass, inhrelid::regclass, pg_get_expr(c.relpartbound, c.oid), "
                          "c.relkind FROM pg_inherits i JOIN pg_class c ON c.oid=i.inhrelid WHERE c.relispartition",
            "triggers": "SELECT tgrelid::regclass, tgname, tgenabled, pg_get_triggerdef(oid) FROM pg_trigger WHERE NOT tgisinternal",
            # A NULL ACL means "defaults": expand it so that an explicit copy of the defaults compares equal after a restore.
            "functions": "SELECT p.oid::regprocedure, md5(p.prosrc), pg_get_userbyid(p.proowner), "
                         "(SELECT string_agg(a::text, ',' ORDER BY a::text) FROM unnest(coalesce(p.proacl, acldefault('f', p.proowner))) a) "
                         f"FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE {ns}",
            "acl": "SELECT c.oid::regclass, pg_get_userbyid(c.relowner), (SELECT string_agg(a::text, ',' ORDER BY a::text) FROM unnest("
                   "coalesce(c.relacl, acldefault((CASE c.relkind WHEN 'S' THEN 's' ELSE 'r' END)::\"char\", c.relowner))) a) "
                   f"FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE {ns} AND c.relkind IN ('r','p','v','S','m')",
        }
        schema = {k: pg.psql(db, q).splitlines() for k, q in catalog.items()}
        # Re-parsing a dumped CHECK or predicate may flatten redundant parentheses; compare the definitions without them.
        for part in ("constraints", "indexes"):
            schema[part] = [line.replace("(", "").replace(")", "") for line in schema[part]]
        return {"tables": content, "schema": {k: sorted(v) for k, v in schema.items()},
                "sequences": pg.psql(db, "SELECT schemaname, sequencename, coalesce(last_value,0) FROM pg_sequences ORDER BY 1,2").splitlines()}

    def same(self, expected, actual, what, sequences=True):
        for part in ("tables", "schema") + (("sequences",) if sequences else ()):
            if expected[part] != actual[part]:
                diff = [k for k in set(expected[part]) | set(actual[part]) if expected[part].get(k) != actual[part].get(k)] \
                    if isinstance(expected[part], dict) else sorted(set(expected[part]) ^ set(actual[part]))[:6]
                detail = [(k, sorted(set(map(str, expected[part].get(k, []))) ^ set(map(str, actual[part].get(k, []))))[:2])
                          for k in sorted(diff)[:4]] if isinstance(expected[part], dict) else sorted(diff)[:6]
                raise DrillError(f"{what}: {part} differ: {str(detail)[:1500]}")

    def verify_restored(self, pg, d, db, expected, sequences=True):
        actual = self.fingerprint(pg, db)
        self.same(expected, actual, f"{d.db} restored as {db}", sequences)
        check(not [c for c in actual["schema"]["constraints"] if "|f|" in c], f"{db}: unvalidated constraint")
        self.flyway(pg, d, db, "validate")  # history checksums against the migrations in the repository
        if d.check_grants.is_file():
            pg.psql(db, d.check_grants.read_text(), user=d.migrator, variables=[("runtime_role", d.app)])
        for state, statement in d.probes:
            proc = pg.psql(db, f"BEGIN; {statement}; ROLLBACK;", ok=False)
            check(proc.returncode != 0 and state in proc.stderr.decode(),
                  f"{db}: probe expected SQLSTATE {state}: {statement[:60]} -> {proc.stderr.decode()[:300]}")

    def check_isolation(self, pg):
        for d in self.domains:
            for other in self.domains:
                allowed = pg.psql("postgres", f"SELECT has_database_privilege('{d.app}', '{other.db}', 'CONNECT')") == "t"
                check(allowed == (d is other), f"isolation: {d.app} CONNECT on {other.db} = {allowed}")

    # -- backup / restore -----------------------------------------------------------------------------------------------
    def encrypt(self, producer, artifact):
        pipe(producer, ["age", "-r", self.recipient, "-o", str(artifact)])
        artifact.chmod(0o600)
        return {"file": artifact.name, "bytes": artifact.stat().st_size, "sha256": sha256(artifact)}

    def backup(self, pg, d, db, label, expected):
        artifact = self.work / f"{d.key}-{label}.dump.age"
        entry = self.encrypt(["docker", "exec", pg.name, "pg_dump", "-U", "postgres", "--format=custom", db], artifact)
        flyway = expected["tables"].get("public.flyway_schema_history", [0])[0]
        entry.update(database=d.db, server_version=self.server_version, flyway_rows=flyway,
                     created_at=datetime.now(timezone.utc).isoformat(), tables=expected["tables"])
        self.manifest[artifact.name] = entry
        (self.work / "manifest.json").write_text(json.dumps(self.manifest, indent=1, sort_keys=True))
        return artifact

    def decrypt_command(self, artifact, key=None):
        return ["age", "-d", "-i", str(key or self.key), str(artifact)]

    def restore(self, pg, d, artifact, db):
        check(sha256(artifact) == self.manifest[artifact.name]["sha256"], f"checksum mismatch: {artifact.name}")
        self.create_database(pg, d, db)
        pipe(self.decrypt_command(artifact),
             # As the non-superuser migrator, like on managed PostgreSQL. Privileges are kept on purpose: --no-privileges would
             # silently drop REVOKE ... FROM PUBLIC on functions.
             ["docker", "exec", "-i", pg.name, "pg_restore", "-U", d.migrator, "--no-owner", "--exit-on-error", "-d", db])

    def swap(self, pg, d, side, keep_damaged):
        if keep_damaged:
            pg.psql("postgres", f"ALTER DATABASE {d.db} WITH ALLOW_CONNECTIONS false")
            pg.psql("postgres", f"SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname='{d.db}' AND pid<>pg_backend_pid()")
            pg.psql("postgres", f"ALTER DATABASE {d.db} RENAME TO {keep_damaged}")
        pg.psql("postgres", f"ALTER DATABASE {side} RENAME TO {d.db}")

    def others(self, victim):
        return {d.db: self.fingerprint(self.source, d.db) for d in self.domains if d is not victim}

    def write_canaries(self, tag, domains):
        for d in domains:
            self.source.psql(d.db, d.canary.format(tag=tag))

    def assert_untouched(self, before, what):
        for d in self.domains:
            if d.db in before:
                self.same(before[d.db], self.fingerprint(self.source, d.db), f"{what}: other domain {d.db}")

    # -- scenarios ------------------------------------------------------------------------------------------------------
    def integrity_negative_tests(self, artifact):
        broken = self.work / "tampered.age"
        data = bytearray(artifact.read_bytes())
        data[len(data) // 2] ^= 0xFF
        broken.write_bytes(data)
        check(sha256(broken) != self.manifest[artifact.name]["sha256"], "tampered artifact passed the checksum")
        check(run(self.decrypt_command(broken), ok=False).returncode != 0, "tampered artifact decrypted")
        wrong = self.work / "wrong.agekey"
        run(["age-keygen", "-o", str(wrong)])
        check(run(self.decrypt_command(artifact, wrong), ok=False).returncode != 0, "wrong key decrypted the artifact")
        check(not artifact.read_bytes().startswith(b"PGDMP"), "artifact is not encrypted")
        broken.unlink()
        wrong.unlink()
        self.passed("tampered artifact and wrong key are rejected; artifact is not a plaintext dump")

    def clean_instance(self, artifacts, expected):
        target = self.timed("clean instance: start", self.start, "clean")
        self.create_roles(target)
        for d in self.domains:
            self.timed(f"clean instance: restore {d.db}", self.restore, target, d, artifacts[d.key], d.db)
            self.timed(f"clean instance: verify {d.db}", self.verify_restored, target, d, d.db, expected[d.key])
            self.passed(f"{d.db}: clean restore matches rows, content, sequences, constraints, ACLs and Flyway history")
        self.check_isolation(target)
        self.passed("clean instance: each runtime role can CONNECT only to its own database")

    def lost_database(self, d, artifact, expected):
        self.write_canaries(f"lost_{d.key}", [o for o in self.domains if o is not d])
        before = self.others(d)

        def recover():
            self.source.psql("postgres", f"DROP DATABASE {d.db} WITH (FORCE)")
            side = f"{d.db}_restore"
            self.restore(self.source, d, artifact, side)
            self.verify_restored(self.source, d, side, expected)
            self.swap(self.source, d, side, None)

        self.timed(f"scenario A lost database: {d.db}", recover)
        self.assert_untouched(before, f"lost {d.db}")
        self.check_isolation(self.source)
        self.passed(f"A {d.db}: recovered; other domains (including post-backup writes) unchanged")

    def bad_migration(self, d):
        expected = self.fingerprint(self.source, d.db)
        artifact = self.backup(self.source, d, d.db, "pre-migration", expected)
        before = self.others(d)
        broken = self.work / f"mig-{d.key}"
        shutil.copytree(d.migrations, broken)
        broken.chmod(0o755)

        # 1) a migration that fails halfway: PostgreSQL transactional DDL must leave no trace and no history row.
        (broken / "V999998__drill_failing.sql").write_text(d.bad_migration + "\nSELECT 1/0;\n")
        proc = self.flyway(self.source, d, d.db, "migrate", broken, ok=False)
        check(proc.returncode != 0, "failing migration did not fail")
        self.same(expected, self.fingerprint(self.source, d.db), f"{d.db}: failed migration", sequences=False)
        self.passed(f"B1 {d.db}: failed migration rolled back completely, Flyway history unchanged")

        # 2) a migration that "succeeds" and destroys data: only a pre-migration backup helps.
        (broken / "V999998__drill_failing.sql").unlink()
        (broken / "V999999__drill_corrupting.sql").write_text(d.bad_migration)
        self.flyway(self.source, d, d.db, "migrate", broken)
        damaged = self.fingerprint(self.source, d.db)
        check(damaged["tables"] != expected["tables"], "corrupting migration changed nothing")

        def recover():
            side = f"{d.db}_restore"
            self.restore(self.source, d, artifact, side)
            self.verify_restored(self.source, d, side, expected)
            self.swap(self.source, d, side, f"{d.db}_damaged")

        self.timed(f"scenario B corrupted migration: {d.db}", recover)
        self.assert_untouched(before, f"bad migration {d.db}")
        self.source.psql("postgres", f"DROP DATABASE {d.db}_damaged")
        self.passed(f"B2 {d.db}: restored from pre-migration backup; other domains unchanged")

    def point_in_time(self, victim):
        base = self.work / "base.tar.age"
        self.timed("PITR: encrypted base backup", self.encrypt,
                   ["docker", "exec", "-u", "postgres", self.source.name, "pg_basebackup", "-U", "postgres",
                    "-D", "-", "-Ft", "-X", "fetch", "--checkpoint=fast"], base)
        base_sha = sha256(base)
        self.write_canaries("before_incident", self.domains)
        good = {d.key: self.fingerprint(self.source, d.db) for d in self.domains}
        target_time = self.source.psql("postgres", "SELECT clock_timestamp()")
        self.source.psql("postgres", "SELECT pg_sleep(0.5)")
        self.source.psql(victim.db, victim.bad_update)
        check(self.fingerprint(self.source, victim.db)["tables"] != good[victim.key]["tables"], "bad UPDATE changed nothing")
        # Legitimate traffic continues after the incident, in the damaged domain too.
        self.write_canaries("after_incident", self.domains)
        segment = self.source.psql("postgres", "SELECT pg_walfile_name(pg_switch_wal())")

        def archived():
            deadline = time.time() + 60
            while time.time() < deadline:
                if self.source.psql("postgres", f"SELECT coalesce(last_archived_wal,'') >= '{segment}' FROM pg_stat_archiver") == "t":
                    return
                time.sleep(0.5)
            raise DrillError(f"WAL segment {segment} was not archived")

        self.timed("PITR: wait for WAL archive", archived)
        before = self.others(victim)

        def recover_instance():
            check(sha256(base) == base_sha, "base backup checksum mismatch")
            data = self.volume("pitr-data")
            pipe(self.decrypt_command(base),
                 ["docker", "run", "-i", "--rm", "-v", f"{data}:/restore", PG_IMAGE, "sh", "-c",
                  "tar -x -C /restore && printf '%s\\n' \"restore_command = 'cp /wal/%f %p'\" "
                  f"\"recovery_target_time = '{target_time}'\" \"recovery_target_action = 'promote'\" "
                  ">> /restore/postgresql.auto.conf && touch /restore/recovery.signal && "
                  "chown -R postgres:postgres /restore && chmod 700 /restore"])
            pg = self.start("pitr", ["-v", f"{data}:/var/lib/postgresql/data", "-v", f"{self.wal}:/wal:ro"])
            deadline = time.time() + 60
            while pg.psql("postgres", "SELECT pg_is_in_recovery()") != "f":
                check(time.time() < deadline, "recovery did not finish")
                time.sleep(0.5)
            return pg

        recovered = self.timed("PITR: recover side instance to target time", recover_instance)
        # Sequences may legitimately jump forward after WAL replay, so they are excluded from the equality check.
        self.same(good[victim.key], self.fingerprint(recovered, victim.db), "PITR recovered state", sequences=False)
        self.passed(f"C {victim.db}: recovered instance equals the state just before the bad UPDATE")

        def repair():
            expected = self.fingerprint(recovered, victim.db)
            artifact = self.backup(recovered, victim, victim.db, "pitr", expected)
            side = f"{victim.db}_restore"
            self.restore(self.source, victim, artifact, side)
            self.verify_restored(self.source, victim, side, expected)
            self.swap(self.source, victim, side, f"{victim.db}_damaged")

        self.timed(f"PITR: copy only {victim.db} back and swap", repair)
        self.assert_untouched(before, "PITR repair")
        open_damaged = self.source.psql("postgres", f"SELECT datallowconn FROM pg_database WHERE datname='{victim.db}_damaged'")
        check(open_damaged == "f", "damaged database must be kept, closed, for reconciliation")
        self.passed(f"C {victim.db}: only this domain was rolled back; other domains keep their post-incident writes")
        self.passed(f"C {victim.db}: KNOWN LOSS - writes accepted in this domain after the target time are absent; "
                    "the damaged database is kept for manual reconciliation")

    # -- main -----------------------------------------------------------------------------------------------------------
    def execute(self, pitr_domain):
        started = time.monotonic()
        self.timed("setup: network, key, source instance", self.setup)
        self.create_roles(self.source)
        for d in self.domains:
            self.timed(f"migrate + grants + synthetic data: {d.db}", self.migrate, d)
        self.check_isolation(self.source)
        expected, artifacts = {}, {}
        for d in self.domains:
            expected[d.key] = self.fingerprint(self.source, d.db)
            artifacts[d.key] = self.timed(f"encrypted backup: {d.db}", self.backup, self.source, d, d.db, "full", expected[d.key])
        self.integrity_negative_tests(artifacts[self.domains[0].key])
        self.clean_instance(artifacts, expected)
        for d in self.domains:
            self.lost_database(d, artifacts[d.key], expected[d.key])
        for d in self.domains:
            self.bad_migration(d)
        victim = next((d for d in self.domains if d.key == pitr_domain and d.bad_update), None)
        check(victim, f"PITR domain {pitr_domain} is not available")
        self.point_in_time(victim)
        self.timings["total"] = round(time.monotonic() - started, 3)

    def report(self, error):
        data = {
            "result": "FAIL" if error else "PASS", "error": error, "scale": self.scale,
            "finished_at": datetime.now(timezone.utc).isoformat(), "server_version": getattr(self, "server_version", None),
            "domains": [d.db for d in self.domains], "skipped_no_migrations": self.skipped,
            "migrations": self.migration_counts,
            "inputs_git_commit": run(["git", "-C", str(ROOT), "rev-parse", "HEAD"], ok=False).stdout.decode().strip(),
            "artifacts": {k: {x: v[x] for x in ("bytes", "sha256", "database")} |
                          {"rows": sum(t[0] for t in v["tables"].values())} for k, v in self.manifest.items()},
            "timings_seconds": self.timings, "checks": self.checks,
        }
        text = json.dumps(data, indent=2)
        if self.report_dir:
            self.report_dir.mkdir(parents=True, exist_ok=True)
            (self.report_dir / "report.json").write_text(text)
        summary = os.environ.get("GITHUB_STEP_SUMMARY")
        if summary:
            with open(summary, "a") as handle:
                handle.write(f"### Database DR drill: {data['result']}\n\n```json\n{text}\n```\n")
        print(text)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--scale", type=int, default=1, help="synthetic data multiplier (default 1)")
    parser.add_argument("--pitr-domain", default="home_services", help="domain damaged by the bad UPDATE")
    parser.add_argument("--report-dir", help="write report.json here (no data, no keys, no dumps)")
    args = parser.parse_args(argv)
    if not 1 <= args.scale <= 200 or not re.fullmatch(r"[a-z_]+", args.pitr_domain):
        parser.error("scale must be 1..200 and pitr-domain a domain key")
    drill, error = Drill(args), None
    try:
        drill.execute(args.pitr_domain)
    except DrillError as exc:
        error = str(exc)
    finally:
        leftovers = drill.cleanup()
        if leftovers:
            error = "; ".join(filter(None, [error, "cleanup failed: " + ", ".join(leftovers)]))
    drill.report(error)
    return 1 if error else 0


if __name__ == "__main__":
    sys.exit(main())
