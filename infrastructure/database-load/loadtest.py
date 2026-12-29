#!/usr/bin/env python3
"""Load test of the Home Services and Beauty database layer on disposable local PostgreSQL 17 containers.

Never connects to Neon, DEV, PROD or any external host: the database, the Flyway run and pgbench live on a Docker network
created with --internal, the password is generated per run and everything is removed afterwards. All data is synthetic.
The numbers describe one laptop-class machine and these SQL statements; they are not a capacity claim.
Requires: docker, python3. See docs/database/LOAD_TESTING.md.
"""
import argparse
import json
import math
import os
import platform
import secrets
import statistics
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
PG_IMAGE = "postgres:17-alpine@sha256:84962f84a57fd2e6333de040999ad81cb6497e10bbf428579955fec06c5db325"
FLYWAY_IMAGE = "flyway/flyway:11-alpine@sha256:df06535dfd6559ae5f0628c4761013dfa4ea6a30cf6e34294931d8091f55a18f"
BURST = 8  # attempts racing for one slot in the double-booking scenarios

READS = {
    "home-services": ["catalog_list", "catalog_search_popular", "catalog_search_text", "order_list", "order_list_heavy",
                      "partner_queue", "event_history"],
    "beauty": ["catalog_search", "catalog_search_text", "order_list", "order_list_heavy", "partner_queue", "event_history"],
}
WRITES = ["booking_create", "booking_contention"]
# Diagnostic A/B variants, Home Services only: the same script after a change made inside the throwaway database and undone
# afterwards. They attribute a cost; none of them is a migration or a change to the service.
VARIANTS = {
    "catalog_search_popular__jit_off": ("catalog_search_popular", "ALTER DATABASE {db} SET jit = off", "ALTER DATABASE {db} RESET jit"),
    "order_list__payment_index": ("order_list", "CREATE INDEX lt_payment_order ON payment_intent (order_id, created_at DESC)",
                                  "DROP INDEX lt_payment_order"),
    "order_list_heavy__payment_index": ("order_list_heavy",
                                        "CREATE INDEX lt_payment_order ON payment_intent (order_id, created_at DESC)",
                                        "DROP INDEX lt_payment_order"),
    # pg_notify is removed from realtime_emit(); setup and teardown are built from the function's own definition.
    "booking_create__without_notify": ("booking_create", None, None),
}

# Cheap to recheck after every write scenario: each must return 0.
INVARIANTS = {
    "home-services": """SELECT count(*) FROM (SELECT offer_id, slot_start FROM booking_request
        WHERE status IN ('pending','confirmed','assigned','accepted','en_route','arrived','in_progress')
        GROUP BY 1, 2 HAVING count(*) > 1) d""",
    "beauty": """SELECT count(*) FROM appointment_request a JOIN appointment_request b
        ON a.specialist_id = b.specialist_id AND a.id < b.id AND a.slot_start < b.slot_end AND b.slot_start < a.slot_end
        WHERE a.idempotency_key LIKE 'lt-%' AND b.idempotency_key LIKE 'lt-%'""",
}
# Removes what the write scenarios created, so that every level starts from the seeded state.
RESET = {
    "home-services": """SET session_replication_role = replica;
        TRUNCATE notification_outbox, realtime_event;
        DELETE FROM booking_event e USING booking_request b WHERE e.booking_id = b.id AND b.idempotency_key LIKE 'lt-%';
        DELETE FROM booking_request WHERE idempotency_key LIKE 'lt-%';
        ALTER SEQUENCE load.race RESTART;""",
    "beauty": """SET session_replication_role = replica;
        TRUNCATE notification_outbox;
        DELETE FROM appointment_event e USING appointment_request a WHERE e.appointment_id = a.id AND a.idempotency_key LIKE 'lt-%';
        DELETE FROM appointment_item i USING appointment_request a WHERE i.appointment_id = a.id AND a.idempotency_key LIKE 'lt-%';
        DELETE FROM appointment_request WHERE idempotency_key LIKE 'lt-%';
        ALTER SEQUENCE load.race RESTART;""",
}
VACUUM = {
    "home-services": "VACUUM ANALYZE booking_request, booking_event, notification_outbox, realtime_event",
    "beauty": "VACUUM ANALYZE appointment_request, appointment_item, appointment_event, notification_outbox",
}
CREATED = {
    "home-services": "SELECT count(*) FROM booking_request WHERE idempotency_key LIKE 'lt-%'",
    "beauty": "SELECT count(*) FROM appointment_request WHERE idempotency_key LIKE 'lt-%'",
}
SIZES = {
    "home-services": ["partner", "specialist", "service_offer", "booking_request", "booking_event", "review", "payment_intent",
                      "order_chat_message", "user_profile"],
    "beauty": ["partner", "specialist", "service_offer", "appointment_request", "appointment_event", "appointment_payment",
               "review"],
}


def run(cmd, data=None, ok=True, env=None):
    proc = subprocess.run(cmd, input=data, capture_output=True, text=True, env={**os.environ, **(env or {})})
    if ok and proc.returncode:
        raise SystemExit(f"command failed ({proc.returncode}): {' '.join(cmd[:6])} ...\n{proc.stderr[-3000:]}")
    return proc


def percentile(ordered, q):
    """Nearest-rank percentile of an ascending list."""
    return ordered[max(0, math.ceil(q / 100 * len(ordered)) - 1)]


def summarize(latencies, seconds):
    return {"transactions": len(latencies), "tps": len(latencies) / seconds, "p50": percentile(latencies, 50),
            "p95": percentile(latencies, 95), "p99": percentile(latencies, 99), "max": latencies[-1]}


def merge(runs):
    """Median of each measure over the repetitions, with the TPS range; an invariant violation in any run is kept."""
    merged = {k: statistics.median(r[k] for r in runs) for k in runs[0]}
    merged["tps_min"], merged["tps_max"] = min(r["tps"] for r in runs), max(r["tps"] for r in runs)
    if "invariant_violations" in merged:
        merged["invariant_violations"] = max(r["invariant_violations"] for r in runs)
    merged["runs"] = runs
    return merged


def parse_log(text):
    """Latencies in milliseconds from pgbench --log lines (client, txn, latency_us, script, epoch, us)."""
    return sorted(int(line.split()[2]) / 1000 for line in text.splitlines() if line.strip())


class Bench:
    def __init__(self, args):
        self.args = args
        self.prefix = f"zangar-load-{secrets.token_hex(4)}"
        self.password = secrets.token_urlsafe(24)
        self.db, self.client, self.network = f"{self.prefix}-db", f"{self.prefix}-client", f"{self.prefix}-net"
        cpus = os.cpu_count() or 1
        # Separate CPUs for the server and the load generator when the machine has enough of them.
        half = min(args.db_cpus, max(1, cpus // 2))
        self.db_cpuset = f"0-{half - 1}"
        self.client_cpuset = f"{half}-{cpus - 1}" if cpus > half else self.db_cpuset
        self.client_cpus = cpus - half or cpus

    def start(self):
        run(["docker", "network", "create", "--internal", self.network])
        env = {"POSTGRES_PASSWORD": self.password}
        run(["docker", "run", "-d", "--name", self.db, "--network", self.network, "--cpuset-cpus", self.db_cpuset,
             "--memory", self.args.db_memory, "--shm-size", "512m", "-e", "POSTGRES_PASSWORD", PG_IMAGE], env=env)
        run(["docker", "run", "-d", "--name", self.client, "--network", self.network, "--cpuset-cpus", self.client_cpuset,
             "--entrypoint", "sleep", PG_IMAGE, "infinity"])
        for _ in range(120):
            if run(["docker", "exec", self.db, "pg_isready", "-h", "127.0.0.1"], ok=False).returncode == 0:
                return
            time.sleep(1)
        raise SystemExit("PostgreSQL did not become ready")

    def cleanup(self):
        for cmd in (["docker", "rm", "-f", "-v", self.client], ["docker", "rm", "-f", "-v", self.db],
                    ["docker", "network", "rm", self.network]):
            if run(cmd, ok=False).returncode:
                print(f"cleanup failed, remove by hand: {' '.join(cmd)}", file=sys.stderr)

    def psql(self, db, sql, variables=()):
        cmd = ["docker", "exec", "-i", self.db, "psql", "-X", "-q", "-At", "-U", "postgres", "-d", db, "-v", "ON_ERROR_STOP=1"]
        for name, value in variables:
            cmd += ["-v", f"{name}={value}"]
        return run(cmd, data=sql).stdout.strip()

    def build(self, service):
        db = service.replace("-", "_")
        self.psql("postgres", f"CREATE DATABASE {db}")
        migrations = ROOT / "services" / service / "src/main/resources/db/migration"
        run(["docker", "run", "--rm", "--network", self.network, "-e", "FLYWAY_PASSWORD",
             "-v", f"{migrations}:/flyway/sql:ro", FLYWAY_IMAGE,
             f"-url=jdbc:postgresql://{self.db}:5432/{db}", "-user=postgres", "migrate"], env={"FLYWAY_PASSWORD": self.password})
        started = time.monotonic()
        self.psql(db, (HERE / "seed" / f"{db}.sql").read_text(), variables=[("scale", self.args.scale)])
        self.psql(db, "VACUUM ANALYZE")
        self.psql(db, "CHECKPOINT")
        info = {
            "migrations": len(list(migrations.glob("V*.sql"))),
            "seed_seconds": round(time.monotonic() - started, 1),
            "database_size": self.psql(db, "SELECT pg_size_pretty(pg_database_size(current_database()))"),
            "rows": {t: int(self.psql(db, f"SELECT count(*) FROM {t}")) for t in SIZES[service]},
        }
        print(f"{service}: {json.dumps(info)}", flush=True)
        return db, info

    def pgbench(self, db, script, clients, seconds, log=None):
        variables = {"bookings": 200000, "visits": 200000, "consumers": 50000}
        variables = {k: v * self.args.scale for k, v in variables.items()}
        variables["burst"] = BURST
        cmd = ["docker", "exec", "-i", "-e", "PGPASSWORD", self.client, "pgbench", "-n", "-h", self.db, "-U", "postgres",
               "-M", "prepared", "-c", str(clients), "-j", str(min(clients, self.client_cpus)), "-T", str(seconds),
               "-f", "/tmp/script.sql"]
        for name, value in variables.items():
            cmd += ["-D", f"{name}={value}"]
        run(["docker", "exec", "-i", self.client, "sh", "-c", "rm -f /tmp/tx.*; cat > /tmp/script.sql"], data=script)
        if log:
            cmd += ["--log", "--log-prefix=/tmp/tx"]
        proc = run(cmd + [db], env={"PGPASSWORD": self.password}, ok=False)
        if proc.returncode:
            raise SystemExit(f"pgbench aborted:\n{proc.stderr[-3000:]}")
        if not log:
            return None
        return parse_log(run(["docker", "exec", self.client, "sh", "-c", "cat /tmp/tx.*"]).stdout)

    def variant(self, db, name):
        """(script name, undo SQL) of a scenario, after applying its diagnostic change if it is a variant."""
        if name not in VARIANTS:
            return name, None
        base, setup, undo = VARIANTS[name]
        if setup is None:
            undo = self.psql(db, "SELECT pg_get_functiondef(oid) FROM pg_proc WHERE proname = 'realtime_emit'")
            setup = undo.replace("PERFORM pg_notify('zangar_realtime', '');", "NULL;")
            if setup == undo:
                raise SystemExit("realtime_emit no longer calls pg_notify as expected")
        self.psql(db, setup.format(db=db) if name != "booking_create__without_notify" else setup)
        return base, undo.format(db=db) if name != "booking_create__without_notify" else undo

    def scenario(self, service, db, name, clients):
        base, undo = self.variant(db, name)
        write = base in WRITES
        script = (HERE / "workload" / service / f"{base}.sql").read_text()
        runs = []
        try:
            for _ in range(self.args.repeat):
                if write:
                    self.reset(service, db)
                self.pgbench(db, script, clients, self.args.warmup)
                if write:
                    self.reset(service, db)
                latencies = self.pgbench(db, script, clients, self.args.duration, log=True)
                result = summarize(latencies, self.args.duration)
                result["load1"] = os.getloadavg()[0]  # includes this test; high values mean somebody else used the CPUs
                if write:
                    result["created"] = int(self.psql(db, CREATED[service]))
                    result["rejected"] = result["transactions"] - result["created"]
                    result["invariant_violations"] = int(self.psql(db, INVARIANTS[service]))
                runs.append(result)
        finally:
            if undo:
                self.psql(db, undo)
            if write:
                self.reset(service, db)
        return merge(runs)

    def reset(self, service, db):
        self.psql(db, RESET[service])
        self.psql(db, VACUUM[service])


def environment(bench):
    args = bench.args
    settings = ("shared_buffers", "work_mem", "effective_cache_size", "max_connections", "fsync", "synchronous_commit",
                "random_page_cost", "jit")
    return {
        "started_utc": datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M"),
        "commit": run(["git", "-C", str(ROOT), "rev-parse", "--short", "HEAD"], ok=False).stdout.strip(),
        "host": {"cpus": os.cpu_count(), "kernel": platform.release(), "load_before": os.getloadavg()[0],
                 "memory_gib": round(os.sysconf("SC_PHYS_PAGES") * os.sysconf("SC_PAGE_SIZE") / 2**30, 1)},
        "server": {"version": bench.psql("postgres", "SHOW server_version"), "cpuset": bench.db_cpuset,
                   "memory": args.db_memory,
                   "settings": {s: bench.psql("postgres", f"SHOW {s}") for s in settings}},
        "client": {"tool": "pgbench -M prepared", "cpuset": bench.client_cpuset},
        "parameters": {"scale": args.scale, "warmup_s": args.warmup, "duration_s": args.duration, "repeat": args.repeat,
                       "clients": args.clients, "burst": BURST},
    }


def markdown(report):
    out = []
    for service, data in report["services"].items():
        out += [f"\n### {service}\n", "| Сценарий | Клиентов | Транзакций | TPS (мин–макс) | p50, мс | p95, мс | p99, мс | Создано / отклонено | load1 |",
                "|---|---:|---:|---:|---:|---:|---:|---|---:|"]
        for name, levels in data["scenarios"].items():
            for clients, r in levels.items():
                outcome = f"{r['created']:.0f} / {r['rejected']:.0f}" if "created" in r else ""
                mark = "*" if r["transactions"] < 1000 else ""
                out.append(f"| {name} | {clients} | {r['transactions']:.0f} | {r['tps']:.0f} ({r['tps_min']:.0f}–{r['tps_max']:.0f}) | {r['p50']:.1f} | "
                           f"{r['p95']:.1f} | {r['p99']:.1f}{mark} | {outcome} | {r['load1']:.1f} |")
    out.append("\n`*` меньше 1000 транзакций: p99 опирается на единицы измерений и неустойчив.")
    return "\n".join(out)


def parse_args(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--services", nargs="+", choices=sorted(READS), default=sorted(READS, reverse=True))
    parser.add_argument("--scenarios", nargs="+", help="limit to these scenario names")
    parser.add_argument("--clients", nargs="+", type=int, default=[1, 5, 10, 20])
    parser.add_argument("--duration", type=int, default=20, help="measured seconds per level")
    parser.add_argument("--warmup", type=int, default=5)
    parser.add_argument("--repeat", type=int, default=1, help="runs per level; the report takes the median")
    parser.add_argument("--scale", type=int, default=1)
    parser.add_argument("--db-cpus", type=int, default=2)
    parser.add_argument("--db-memory", default="2g")
    parser.add_argument("--output", type=Path, help="write report.json and report.md into this directory")
    args = parser.parse_args(argv)
    if min(args.clients + [args.duration, args.warmup, args.repeat, args.scale, args.db_cpus]) < 1:
        parser.error("numbers must be positive")
    if max(args.clients) > 90:
        parser.error("at most 90 clients (max_connections is 100)")
    return args


def main(argv=None):
    args = parse_args(argv)
    bench = Bench(args)
    report = {"services": {}}
    try:
        bench.start()
        report["environment"] = environment(bench)
        for service in args.services:
            db, info = bench.build(service)
            names = READS[service] + WRITES + (list(VARIANTS) if service == "home-services" else [])
            if args.scenarios:
                names = [n for n in names if n in args.scenarios]
            scenarios = {}
            for name in names:
                for clients in args.clients:
                    r = bench.scenario(service, db, name, clients)
                    scenarios.setdefault(name, {})[clients] = r
                    print(f"{service} {name} c={clients}: tps={r['tps']:.0f} p50={r['p50']:.1f} p95={r['p95']:.1f} "
                          f"p99={r['p99']:.1f} n={r['transactions']:.0f}"
                          + (f" created={r['created']:.0f} rejected={r['rejected']:.0f} violations={r['invariant_violations']}"
                             if "created" in r else ""), flush=True)
            report["services"][service] = {"data": info, "scenarios": scenarios}
        report["environment"]["host"]["load_after"] = os.getloadavg()[0]
    finally:
        bench.cleanup()
    text = markdown(report)
    print(text)
    if args.output:
        args.output.mkdir(parents=True, exist_ok=True)
        (args.output / "report.json").write_text(json.dumps(report, indent=1, ensure_ascii=False) + "\n")
        (args.output / "report.md").write_text(text + "\n")
    violations = sum(r.get("invariant_violations", 0) for s in report["services"].values()
                     for levels in s["scenarios"].values() for r in levels.values())
    if violations:
        raise SystemExit(f"double booking detected: {violations}")


if __name__ == "__main__":
    main()
