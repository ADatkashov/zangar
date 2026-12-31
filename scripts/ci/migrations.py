"""Database migration coordination (docs/ci-cd/QUALITY_GATES_DATABASE.md).

  check       static rules against the base branch: file names, versions, ordering, immutability, database coverage
  collisions  versions claimed by open pull requests, and which one must renumber
  plan        databases whose migrations must be re-validated for a change
  validate    real PostgreSQL: clean install, upgrade from the base schema, shards (needs docker, Java 21, Gradle)

scripts/architecture_quality.py already rejects duplicate versions between .sql files and edits of published .sql
files of services; those two findings are not repeated here. This script covers the rest, Java migrations included.
"""
import argparse
import json
import os
import re
import secrets
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MIGRATION = re.compile(r"(?P<module>.+?)/src/main/(?P<kind>resources|java)/(?:.*?/)?db/migration/(?P<rest>.+)")
VERSIONED = re.compile(r"V(\d+(?:[._]\d+)*)__\w[\w.-]*\.(sql|java)")
REPEATABLE = re.compile(r"R__\w[\w.-]*\.(sql|java)")
CALLBACK = re.compile(r"(before|after)[A-Z]\w*(__\w+)?\.sql")
REGISTRY = "platform/db-routing"  # shared library: global registry and the tables every shard carries
CHANNEL = "platform/global-data"  # shared library: outbox, inbox and streams of the global data channel

# Every database that receives migrations. `modules` = where its migrations come from (a shared database lists
# several, each with its own Flyway history table). `shards` = shard count per docs/database and Cluster.java.
DATABASES = {
    "home-services": {
        "service": "services/home-services", "modules": ["services/home-services", REGISTRY, CHANNEL],
        "database": "zangar_home_services", "migrator": "home_services_migrator", "app": "home_services_app",
        "bootstrap": "services/home-services/ops/bootstrap-role.sql",
        "ops": "services/home-services/src/main/resources/ops",
        "check_grants": "services/home-services/ops/check-runtime-grants.sql",
        "seed": "infrastructure/database-dr/seed/home_services.sql", "domain": "home", "shards": 2},
    "beauty": {
        "service": "services/beauty", "modules": ["services/beauty", REGISTRY, CHANNEL],
        "database": "zangar_beauty", "migrator": "beauty_migrator", "app": "beauty_app",
        "bootstrap": "infrastructure/scripts/beauty-bootstrap-role.sql",
        "ops": "services/beauty/src/main/resources/ops",
        "check_grants": "services/beauty/src/main/resources/ops/check-runtime-grants.sql",
        "seed": "infrastructure/database-dr/seed/beauty.sql", "domain": "beauty", "shards": 2},
    "feature-flags": {
        "service": "services/feature-flags", "modules": ["services/feature-flags", REGISTRY],
        "database": "platform_db", "migrator": "platform_migrator", "app": "flags_app",
        "bootstrap": "infrastructure/scripts/beauty-bootstrap-role.sql",
        "ops": "services/feature-flags/src/main/resources/ops",
        "check_grants": "services/feature-flags/src/main/resources/ops/check-runtime-grants.sql",
        "seed": "infrastructure/database-dr/seed/feature_flags.sql", "registry": True},
    # The other owner of platform_db: schema `core` (ADR-025). Home Services and Beauty create the domain tables of
    # CHANNEL in their own histories (V120, V40); the library's tests migrate them from the library.
    "platform-core": {
        "service": "services/platform-core", "modules": ["services/platform-core", CHANNEL],
        "database": "platform_db", "migrator": "platform_migrator", "app": "platform_core_app",
        "bootstrap": "infrastructure/scripts/beauty-bootstrap-role.sql",
        "ops": "services/platform-core/src/main/resources/ops",
        "check_grants": "services/platform-core/src/main/resources/ops/check-runtime-grants.sql",
        "seed": "infrastructure/database-dr/seed/platform_core.sql"},
    # Local tool, not deployed (ADR-026); validated like every other database.
    "ai-tower": {
        "service": "services/ai-tower", "modules": ["services/ai-tower"],
        "database": "zangar_ai_tower", "migrator": "ai_tower_migrator", "app": "ai_tower_app",
        "bootstrap": "infrastructure/scripts/beauty-bootstrap-role.sql",
        "ops": "services/ai-tower/src/main/resources/ops",
        "check_grants": "services/ai-tower/src/main/resources/ops/check-runtime-grants.sql",
        "seed": "infrastructure/database-dr/seed/ai_tower.sql"},
}
ALWAYS_AFFECTS_ALL = ("scripts/ci/migrations.py", ".github/workflows/migrations.yml")


def git(*args, cwd=ROOT):
    return subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True, check=True).stdout


def tree(ref):
    """{path: blob id} of the whole tree at ref."""
    out = {}
    for entry in git("ls-tree", "-r", "-z", "--full-tree", ref).split("\0"):
        if entry:
            meta, path = entry.split("\t", 1)
            out[path] = meta.split()[2]
    return out


def parse(path):
    """A file under a db/migration directory of production sources, or None. Templates have no deployed history."""
    match = MIGRATION.fullmatch(path)
    if not match or path.startswith("templates/"):
        return None
    module, rest, name = match["module"], match["rest"], path.rsplit("/", 1)[1]
    # A service uses one recursive location and one history. A library separates histories by subdirectory.
    history = module if module.startswith("services/") or "/" not in rest else f"{module}:{rest.rsplit('/', 1)[0]}"
    versioned = VERSIONED.fullmatch(name)
    version = None
    if versioned:
        numbers = [int(part) for part in re.split("[._]", versioned[1])]
        while len(numbers) > 1 and numbers[-1] == 0:
            numbers.pop()
        version = tuple(numbers)
    return {"path": path, "module": module, "history": history, "version": version, "name": name,
            "java": match["kind"] == "java"}


def show(version):
    return "V" + ".".join(map(str, version))


def versioned(files):
    return [m for m in (parse(path) for path in files) if m and m["version"]]


def highest(files):
    result = {}
    for migration in versioned(files):
        history = migration["history"]
        result[history] = max(result.get(history, ()), migration["version"])
    return result


def check(base, head, merge_base, settings=None):
    """base, merge_base, head: {path: blob id}. settings: {service: settings.gradle text}. Returns error strings."""
    errors = []
    migrations = [m for m in (parse(p) for p in sorted(head)) if m]
    for m in migrations:
        name = m["name"]
        if not m["java"] and not (m["version"] or REPEATABLE.fullmatch(name) or CALLBACK.fullmatch(name)):
            errors.append(f"{m['path']}: Flyway silently ignores this file name; use V<version>__<name>.sql or R__")

    # Duplicates involving a Java migration (SQL-only duplicates are architecture_quality.py's finding).
    seen = {}
    for m in (m for m in migrations if m["version"]):
        other = seen.setdefault((m["module"], m["version"]), m)
        if other is not m and (m["java"] or other["java"]):
            errors.append(f"duplicate version {show(m['version'])}: {other['path']} and {m['path']}")

    # Published = on the branch point or on the base tip. Versioned files never change or disappear.
    published = {**merge_base, **{p: blob for p, blob in base.items() if p in head}}
    for path, blob in sorted(published.items()):
        m = parse(path)
        if not m or not m["version"] or head.get(path) == blob:
            continue
        covered = path.startswith("services/") and "/src/main/resources/" in path and path.endswith(".sql")
        relocated = m["module"].startswith("platform/") and path not in head and any(
            other["module"] == m["module"] and other["name"] == m["name"] and head[other["path"]] == blob
            for other in migrations)
        if not covered and not relocated:
            errors.append(f"{path}: published migration changed or removed; add a new version instead")

    # A new migration must be above everything its history already has on the base branch.
    top = highest(base)
    known = {(m["history"], m["version"], base[m["path"]]) for m in versioned(base)}
    for m in (m for m in migrations if m["version"] and m["path"] not in base):
        if (m["history"], m["version"], head[m["path"]]) in known:
            continue  # moved, same content
        limit = top.get(m["history"])
        if limit and m["version"] <= limit:
            errors.append(f"{m['path']}: {show(m['version'])} is not above {show(limit)} already on the base branch "
                          f"({m['history']}); renumber it, Flyway would refuse to apply it")

    owned = {module for spec in DATABASES.values() for module in spec["modules"]}
    for module in sorted({m["module"] for m in migrations} - owned):
        errors.append(f"{module}: has migrations but no database in scripts/ci/migrations.py DATABASES")

    # A service that builds in another module with migrations shares its database with it: it must be declared.
    with_migrations = {m["module"] for m in migrations}
    for service, text in sorted((settings or {}).items()):
        for included in re.findall(r"includeBuild\s*\(?\s*['\"]\.\./\.\./([^'\"]+)['\"]", text):
            declared = any(s["service"] == service and included in s["modules"] for s in DATABASES.values())
            if included in with_migrations and not declared:
                errors.append(f"{service}: includes {included} which has migrations; declare it in DATABASES")
    return errors


# --- open pull requests ---------------------------------------------------------------------------------------------

def next_free(claimed):
    return (max(claimed)[0] + 1,)


def analyze_collisions(pulls, base):
    """pulls: {number: [{filename, status, sha}]}. base: {path: blob}. Returns (must_renumber, hazards).

    must_renumber: {pr: [message]}. Deterministic: a version already on the base branch wins over any PR; among open
    PRs the lowest PR number keeps it. hazards: messages about merge order that is not yet a collision.
    """
    top = highest(base)
    published = {m["path"] for m in versioned(base)}
    claims = {}  # history -> {version -> {pr: (path, blob)}}
    for number, files in pulls.items():
        for item in files:
            m = parse(item["filename"])
            if item["status"] != "removed" and m and m["version"] and m["path"] not in published:
                if item["status"] == "renamed" and m["module"].startswith("platform/") and \
                        parse(item.get("previous_filename", "")):
                    continue
                claims.setdefault(m["history"], {}).setdefault(m["version"], {})[number] = (m["path"], item.get("sha"))

    must, hazards = {}, []
    for history, by_version in sorted(claims.items()):
        limit = top.get(history, ())
        free = next_free([limit or (0,), *by_version])
        ranges = {}
        for version, owners in sorted(by_version.items()):
            for number in owners:
                ranges.setdefault(number, []).append(version)
            keeper = min(owners)
            losers = []
            if version <= limit:
                losers = [(n, f"{history}: {show(version)} ({owners[n][0]}) is not above {show(limit)} on the base "
                              f"branch; renumber to {show(free)} or higher") for n in sorted(owners)]
            else:
                losers = [(n, f"{history}: {show(version)} is also claimed by #{keeper}, which keeps it (lower PR "
                              f"number); renumber {owners[n][0]} to {show(free)} or higher")
                          for n in sorted(owners) if n != keeper and owners[n] != owners[keeper]]
            for number, message in losers:
                must.setdefault(number, []).append(message)
        for first in sorted(ranges):
            for second in sorted(ranges):
                late = [v for v in ranges[second] if first not in by_version[v] and v < max(ranges[first])]
                if first != second and late:
                    hazards.append(f"{history}: if #{first} merges before #{second}, #{second} must renumber "
                                   f"{', '.join(map(show, late))} above {show(max(ranges[first]))} "
                                   f"(safe order: #{second} first)")
    return must, hazards


def gh(path, jq):
    out = subprocess.run(["gh", "api", "--paginate", path, "--jq", jq],
                         capture_output=True, text=True, check=True).stdout
    return [json.loads(line) for line in out.splitlines() if line]


def open_pulls(repo):
    pulls = gh(f"repos/{repo}/pulls?state=open&base=main&per_page=100", ".[] | {number}")
    return {p["number"]: gh(f"repos/{repo}/pulls/{p['number']}/files?per_page=100",
                            ".[] | {filename, status, sha, previous_filename}") for p in pulls}


# --- plan -----------------------------------------------------------------------------------------------------------

def inputs(spec, path):
    """Does a changed file influence the migrated schema or grants of this database?"""
    if path in (spec["bootstrap"], spec["seed"], spec["check_grants"]):
        return True
    if any((m := parse(path)) and m["module"] == module for module in spec["modules"]):
        return True
    service = spec["service"]
    if path.startswith(f"{spec['ops']}/") or path.startswith(f"{service}/src/main/resources/application"):
        return True
    if path in (f"{service}/build.gradle", f"{service}/settings.gradle"):
        return True
    return path.startswith((f"{REGISTRY}/build.gradle", f"{REGISTRY}/src/main/java/com/zangar/dbrouting/migration/"))


def plan(changed):
    if any(path in ALWAYS_AFFECTS_ALL for path in changed):
        return sorted(DATABASES)
    return sorted(name for name, spec in DATABASES.items() if any(inputs(spec, p) for p in changed))


def changed_files(base, head):
    return [p for p in git("diff", "--name-only", "--no-renames", "-z", f"{base}...{head}", "--").split("\0") if p]


# --- validate -------------------------------------------------------------------------------------------------------

def normalize_dump(dump):
    """pg_dump --schema-only without comments, session settings and psql meta commands (\\restrict is random)."""
    return "\n".join(line for line in dump.splitlines()
                     if line.strip() and not line.startswith(("--", "\\", "SET ", "SELECT pg_catalog.set_config")))


def postgres_image(root=ROOT):
    """The pinned PostgreSQL image the recovery drill already uses."""
    match = re.search(r'^PG_IMAGE = "([^"]+@sha256:[0-9a-f]{64})"',
                      (root / "infrastructure/database-dr/drill.py").read_text(), re.M)
    if not match:
        raise SystemExit("PG_IMAGE with a digest not found in infrastructure/database-dr/drill.py")
    return match[1]


class Server:
    """A throwaway PostgreSQL container. Passwords are random per run and never printed."""

    def __init__(self, spec):
        self.spec = spec
        self.name = f"zmig-{secrets.token_hex(4)}"
        self.password = secrets.token_hex(16)

    def __enter__(self):
        env = dict(os.environ, POSTGRES_PASSWORD=self.password)
        subprocess.run(["docker", "run", "-d", "--name", self.name, "-e", "POSTGRES_PASSWORD",
                        "-p", "127.0.0.1::5432", postgres_image()], env=env, check=True, capture_output=True)
        self.port = subprocess.run(["docker", "port", self.name, "5432/tcp"], capture_output=True, text=True,
                                   check=True).stdout.split()[0].rsplit(":", 1)[1]
        for _ in range(120):  # TCP only answers once initialisation has finished
            ready = subprocess.run(["docker", "exec", self.name, "pg_isready", "-h", "127.0.0.1"], capture_output=True)
            if ready.returncode == 0:
                break
            time.sleep(1)
        else:
            raise SystemExit("PostgreSQL did not start")
        self.psql("postgres", f"CREATE ROLE {self.spec['migrator']} LOGIN CREATEROLE NOSUPERUSER NOCREATEDB "
                              f"PASSWORD '{self.password}'")
        return self

    def __exit__(self, *_):
        subprocess.run(["docker", "rm", "-fv", self.name], capture_output=True)

    def psql(self, database, sql, user="postgres", **variables):
        cmd = ["docker", "exec", "-i", self.name, "psql", "-X", "-q", "-At", "-v", "ON_ERROR_STOP=1",
               "-U", user, "-d", database]
        for key, value in variables.items():
            cmd += ["-v", f"{key}={value}"]
        done = subprocess.run(cmd, input=sql, capture_output=True, text=True)
        if done.returncode:
            raise SystemExit(f"psql failed on {database}:\n{done.stderr[-4000:]}")
        return done.stdout.strip()

    def create(self, database, root):
        self.psql("postgres", f"CREATE DATABASE {database} OWNER {self.spec['migrator']}")
        self.psql(database, (root / self.spec["bootstrap"]).read_text(), user=self.spec["migrator"],
                  app=self.spec["app"], dbname=database)

    def migrate(self, database, jar, extra=None):
        """The deployed migration job: the service jar with profile `migrate`, as the non-superuser owner."""
        env = dict(os.environ, SPRING_PROFILES_ACTIVE="migrate",
                   DB_URL=f"jdbc:postgresql://127.0.0.1:{self.port}/{database}",
                   MIGRATION_USER=self.spec["migrator"], MIGRATION_PASSWORD=self.password, **(extra or {}))
        done = subprocess.run(["java", "-jar", str(jar)], env=env, capture_output=True, text=True, timeout=600)
        if done.returncode:
            raise SystemExit(f"migration of {database} failed:\n{(done.stdout + done.stderr)[-8000:]}")

    def history(self, database):
        tables = self.psql(database, "SELECT schemaname || '.' || tablename FROM pg_tables "
                                     "WHERE tablename LIKE 'flyway%' ORDER BY 1").split()
        return {t: self.psql(database, f"SELECT version, success FROM {t} ORDER BY installed_rank") for t in tables}

    def grants(self, database, root):
        ops = root / self.spec["ops"]
        app, migrator = self.spec["app"], self.spec["migrator"]
        self.psql(database, (ops / "runtime-grants.sql").read_text(), user=migrator, runtime_role=app)
        self.psql("postgres", f"ALTER ROLE {app} LOGIN")
        self.psql(database, (root / self.spec["check_grants"]).read_text(), user=migrator, runtime_role=app)

    def fingerprint(self, database):
        done = subprocess.run(["docker", "exec", self.name, "pg_dump", "-U", "postgres", "--schema-only", database],
                              capture_output=True, text=True, check=True)
        return normalize_dump(done.stdout)


def baseline(location, table):
    """Env for one extra Flyway location with its own history, as MigrationOrchestrator configures it."""
    return {"SPRING_FLYWAY_TABLE": table, "SPRING_FLYWAY_BASELINE_ON_MIGRATE": "true",
            "SPRING_FLYWAY_BASELINE_VERSION": "0",
            **({"SPRING_FLYWAY_LOCATIONS": f"filesystem:{location}"} if location else {})}


def location(root, leaf):
    found = sorted(p for p in (root / REGISTRY / "src/main/resources").rglob(leaf)
                   if p.is_dir() and "db/migration" in p.as_posix())
    if len(found) != 1:
        raise SystemExit(f"expected one db/migration/{leaf} under {REGISTRY}, found {found}")
    return found[0]


def build(root, service):
    command = [sys.executable, str(ROOT / "scripts/ci/retry_infra.py"), "--attempts", "3", "--delay", "15", "--",
               "./gradlew", "--no-daemon", "-q", "bootJar"]
    subprocess.run(command, cwd=root / service, check=True)
    jar = root / service / "build/libs/service.jar"
    return Path(shutil.copy(jar, tempfile.mkdtemp(prefix="zmig-") + "/service.jar"))


def assert_same(name, expected, actual):
    if expected != actual:
        diff = sorted(set(expected.splitlines()) ^ set(actual.splitlines()))[:40]
        raise SystemExit(f"{name}: schemas differ, e.g.\n" + "\n".join(diff))


def validate(name, base_ref, root=ROOT):
    spec = DATABASES[name]
    base_dir = None
    if base_ref and spec["service"] + "/build.gradle" in tree(base_ref) \
            and any(inputs(spec, p) for p in changed_files(base_ref, "HEAD")):
        base_dir = Path(tempfile.mkdtemp(prefix="zmig-base-")) / "tree"
        git("worktree", "add", "--detach", str(base_dir), base_ref)
    try:
        jar = build(root, spec["service"])
        base_jar = build(base_dir, spec["service"]) if base_dir else None
        with Server(spec) as server:
            def current(database):
                server.migrate(database, jar)
                if spec.get("registry"):  # the global registry lives in platform_db (ADR-024)
                    server.migrate(database, jar,
                                   baseline(location(root, "platform"), "flyway_history_platform"))

            server.create("clean", root)
            current("clean")
            first = server.history("clean")
            current("clean")
            if server.history("clean") != first:
                raise SystemExit(f"{name}: a second migration run changed the Flyway history")
            server.grants("clean", root)
            clean = server.fingerprint("clean")
            print(f"{name}: clean install ok, second run no-op")

            if base_jar:
                server.create("upgrade", base_dir)
                server.migrate("upgrade", base_jar)
                if spec.get("registry") and (base_dir / REGISTRY).is_dir():
                    server.migrate("upgrade", base_jar,
                                   baseline(location(base_dir, "platform"), "flyway_history_platform"))
                server.grants("upgrade", base_dir)
                seed = base_dir / spec["seed"]
                if seed.is_file():  # upgrade a populated schema, not an empty one
                    server.psql("upgrade", seed.read_text(), scale="1")
                current("upgrade")
                server.grants("upgrade", root)
                assert_same(f"{name} upgrade vs clean install", clean, server.fingerprint("upgrade"))
                print(f"{name}: upgrade from {base_ref} with seeded data ok, same schema as clean install")

            shard_schema = None
            for number in range(1, spec.get("shards", 0) + 1):
                database = f"shard_{number}"
                server.create(database, root)
                shared = baseline(location(root, "shared-infrastructure"), "flyway_history_shared")
                domain = baseline(None, f"flyway_history_{spec['domain']}")
                for _ in range(2):
                    server.migrate(database, jar, shared)
                    server.migrate(database, jar, domain)
                schema = server.fingerprint(database)
                if shard_schema is not None:
                    assert_same(f"{name} shard {number} vs shard 1", shard_schema, schema)
                shard_schema = schema
                print(f"{name}: shard {number} ok (shared infrastructure + domain migrations)")
    finally:
        if base_dir:
            git("worktree", "remove", "--force", str(base_dir))


# --- command line ---------------------------------------------------------------------------------------------------

def main(argv=None):
    parser = argparse.ArgumentParser()
    commands = parser.add_subparsers(dest="command", required=True)
    for command in ("check", "plan", "collisions", "validate"):
        sub = commands.add_parser(command)
        sub.add_argument("--base", default="origin/main")
        if command == "plan":
            sub.add_argument("--all", action="store_true")
        if command == "collisions":
            sub.add_argument("--repo", required=True)
            sub.add_argument("--pr", type=int, help="fail only if this PR has to renumber")
        if command == "validate":
            sub.add_argument("--database", required=True, choices=sorted(DATABASES))
    args = parser.parse_args(argv)
    base = args.base if args.base.strip("0") else ""

    if args.command == "check":
        head = tree("HEAD")
        before = tree(base) if base else head
        fork = tree(git("merge-base", base, "HEAD").strip()) if base else head
        settings = {str(p.parent.relative_to(ROOT)): p.read_text() for p in ROOT.glob("services/*/settings.gradle")}
        errors = check(before, head, fork, settings)
        for error in errors:
            print(f"::error::{error}")
        shared = {m: [n for n, s in DATABASES.items() if m in s["modules"]] for m in (REGISTRY,)}
        print(f"migrations: {len(versioned(head))} versioned, {len(errors)} errors; shared modules: {shared}")
        return 1 if errors else 0
    if args.command == "plan":
        selected = sorted(DATABASES) if args.all or not base else plan(changed_files(base, "HEAD"))
        print(json.dumps(selected))
        return 0
    if args.command == "collisions":
        must, hazards = analyze_collisions(open_pulls(args.repo), tree(base))
        for number, messages in sorted(must.items()):
            level = "error" if number == args.pr else "warning"
            for message in messages:
                print(f"::{level}::#{number} must renumber. {message}")
        for hazard in hazards:
            print(f"::warning::{hazard}")
        print(f"collisions: {len(must)} PRs must renumber, {len(hazards)} merge order hazards")
        return 1 if args.pr in must else 0
    validate(args.database, base)
    return 0


if __name__ == "__main__":
    sys.exit(main())
