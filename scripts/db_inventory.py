"""Generate docs/database/TABLE_INVENTORY.md and DATABASE_ERD.md.

Inputs: architecture/database/table-ownership.yaml (target ownership) and live, already migrated
databases read through psql (read-only catalog queries). Output is deterministic.

    python3 scripts/db_inventory.py --psql "docker exec audit psql -U postgres" \\
        --database home-services=home_services --database beauty=beauty \\
        --database feature-flags=feature_flags
"""
import argparse
import json
import re
import shlex
import subprocess
import sys
from collections import Counter
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[1]
OWNERSHIP = ROOT / "architecture" / "database" / "table-ownership.yaml"
OUTPUT = ROOT / "docs" / "database"

CROSS_DATABASE = "cross-database"
CROSS_SHARD = "cross-shard"
REPLICA = "replica-required"
COLOCATION = "colocation-risk"
LOCAL = "local"
BLOCKERS = (CROSS_DATABASE, CROSS_SHARD)

# Read-only. Partitions and their cloned constraints are folded into the partitioned parent.
CATALOG_SQL = """
select coalesce(json_object_agg(c.relname, json_build_object(
  'columns', (select json_agg(json_build_array(a.attname, format_type(a.atttypid, a.atttypmod),
                                               not a.attnotnull) order by a.attnum)
              from pg_attribute a where a.attrelid = c.oid and a.attnum > 0 and not a.attisdropped),
  'pk', (select coalesce(json_agg(a.attname order by a.attnum), '[]'::json)
         from pg_constraint k join pg_attribute a on a.attrelid = k.conrelid and a.attnum = any(k.conkey)
         where k.conrelid = c.oid and k.contype = 'p'),
  'fks', (select coalesce(json_agg(json_build_object(
                   'name', k.conname, 'parent', p.relname,
                   'columns', (select json_agg(a.attname order by a.attnum) from pg_attribute a
                               where a.attrelid = k.conrelid and a.attnum = any(k.conkey)),
                   'nullable', (select bool_or(not a.attnotnull) from pg_attribute a
                                where a.attrelid = k.conrelid and a.attnum = any(k.conkey)),
                   'unique', exists (select 1 from pg_index x
                                     where x.indrelid = k.conrelid and x.indisunique and x.indpred is null
                                       and x.indexprs is null
                                       and (select bool_and(x.indkey[i] = any(k.conkey))
                                            from generate_series(0, x.indnkeyatts - 1) i))
                 ) order by k.conname), '[]'::json)
          from pg_constraint k join pg_class p on p.oid = k.confrelid
          where k.conrelid = c.oid and k.contype = 'f' and k.conparentid = 0)
)), '{}'::json)
from pg_class c
where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p')
  and not c.relispartition and c.relname <> 'flyway_schema_history'
"""


def classify_fk(child, parent):
    """Return what a current foreign key becomes in the target topology."""
    if child["target_database"] != parent["target_database"]:
        # Only platform reference data flows into the domains; the platform never holds a domain replica.
        replicated = parent["placement"] == "reference-replicated" and parent["target_database"] == "platform_db"
        return REPLICA if replicated else CROSS_DATABASE
    if parent["placement"] == "reference-replicated":
        return LOCAL
    if child["placement"] != parent["placement"]:
        return CROSS_SHARD
    if child["placement"] == "shard-local" and _partner_keyed(child) != _partner_keyed(parent):
        return COLOCATION
    return LOCAL


def _partner_keyed(entry):
    # In Home Services an order is placed by the offer city, a specialist by the partner city; the two
    # are not constrained to be equal. A Beauty salon has one city, so the question does not arise there.
    return entry["target_database"] == "home_db" and "partner.city" in entry.get("shard_key_source", "")


def read_catalog(psql, database):
    command = shlex.split(psql) + ["-d", database, "-X", "-At", "-v", "ON_ERROR_STOP=1", "-c", CATALOG_SQL]
    return json.loads(subprocess.run(command, check=True, capture_output=True, text=True).stdout)


def drift(tables, catalog):
    """Differences between the ownership file and the live schema of one service."""
    problems = [f"table not classified: {name}" for name in sorted(set(catalog) - set(tables))]
    problems += [f"table not in database: {name}" for name in sorted(set(tables) - set(catalog))]
    for name in sorted(set(tables) & set(catalog)):
        live = sorted({fk["parent"] for fk in catalog[name]["fks"]} - {name})
        if live != tables[name]["dependencies"]:
            problems.append(f"dependencies of {name}: file {tables[name]['dependencies']}, database {live}")
    for name, entry in sorted(tables.items()):
        for table, column in re.findall(r"([a-z_]+)\.([a-z_]+)", entry.get("shard_key_source", "")):
            if table in catalog and column not in {c[0] for c in catalog[table]["columns"]}:
                problems.append(f"shard key source of {name}: no column {table}.{column}")
    return problems


def foreign_keys(ownership, catalogs):
    """Every live foreign key with its target classification."""
    rows = []
    for service, tables in sorted(ownership["tables"].items()):
        for name in sorted(catalogs[service]):
            for fk in catalogs[service][name]["fks"]:
                child, parent = tables[name], tables[fk["parent"]]
                rows.append({"service": service, "child": name, "parent": fk["parent"],
                             "columns": ", ".join(fk["columns"]), "nullable": fk["nullable"],
                             "kind": classify_fk(child, parent),
                             "from": _module(child), "to": _module(parent),
                             "child_place": _place(child), "parent_place": _place(parent)})
    return rows


def _module(entry):
    return entry["module"].rsplit(".", 1)[-1]


def _place(entry):
    return f"{entry['target_database']} / {entry['placement']}"


def _table(headers, rows):
    lines = ["| " + " | ".join(headers) + " |", "|" + "---|" * len(headers)]
    lines += ["| " + " | ".join(str(cell).replace("|", "\\|") for cell in row) + " |" for row in rows]
    return lines + [""]


def _summary(ownership):
    counts = Counter((e["target_database"], e["placement"])
                     for tables in ownership["tables"].values() for e in tables.values())
    databases = sorted({database for database, _ in counts})
    placements = ["global", "shard-local", "reference-replicated"]
    rows = [[d] + [counts[(d, p)] for p in placements] + [sum(counts[(d, p)] for p in placements)]
            for d in databases]
    rows.append(["total"] + [sum(counts[(d, p)] for d in databases) for p in placements]
                + [sum(counts.values())])
    return _table(["target database"] + placements + ["tables"], rows)


def _matrix(rows):
    modules = sorted({f"{r['service']}:{r[side]}" for r in rows for side in ("from", "to")})
    cells = Counter((f"{r['service']}:{r['from']}", f"{r['service']}:{r['to']}") for r in rows)
    lines = ["Rows reference columns (number of foreign keys). Only pairs listed here cross a boundary.", ""]
    return lines + _table(["child module", "parent module", "FKs"],
                          [[a, b, n] for (a, b), n in sorted(cells.items())]) if modules else ["None.", ""]


def _fk_table(rows):
    return _table(["service", "child (columns)", "parent", "child target", "parent target"],
                  [[r["service"], f"{r['child']} ({r['columns']})", r["parent"], r["child_place"],
                    r["parent_place"]] for r in rows]) if rows else ["None.", ""]


def render_boundaries(rows):
    """The cross-module matrix and the lists of foreign keys that do not survive the split as they are."""
    blockers = [r for r in rows if r["kind"] in BLOCKERS]
    counts = Counter(r["kind"] for r in rows)
    lines = ["## Foreign keys against the target boundaries", ""]
    lines += _table(["class", "meaning", "FKs"], [
        [CROSS_DATABASE, "parent lives in another database: blocker", counts[CROSS_DATABASE]],
        [CROSS_SHARD, "global or replicated on one side, not on the other: blocker", counts[CROSS_SHARD]],
        [REPLICA, "parent is another database but replicated: needs a local replica", counts[REPLICA]],
        [COLOCATION, "both shard-local, city derived from different roots: needs an invariant",
         counts[COLOCATION]],
        [LOCAL, "stays a database foreign key", counts[LOCAL]],
        ["total", "", len(rows)]])
    lines += [f"**Blockers (cross-database + cross-shard): {len(blockers)}.**", ""]
    lines += ["### Cross-module dependency matrix of the blockers", ""] + _matrix(blockers)
    for kind in (CROSS_DATABASE, CROSS_SHARD, REPLICA, COLOCATION):
        lines += [f"### {kind}", ""] + _fk_table([r for r in rows if r["kind"] == kind])
    return lines


def render_inventory(ownership, catalogs):
    lines = ["# Table inventory", "",
             "Generated by `scripts/db_inventory.py` from `architecture/database/table-ownership.yaml` and the",
             "migrated schemas. Do not edit. Target columns describe the target topology, not what is deployed.",
             "", "## Summary", ""] + _summary(ownership)
    for service, tables in sorted(ownership["tables"].items()):
        rows = []
        for name, entry in sorted(tables.items()):
            rows.append([name, _module(entry), entry["target_database"], entry["placement"],
                         entry.get("shard_key_source", "-"), entry["partition_key"],
                         len(catalogs[service][name]["columns"]),
                         ", ".join(entry["dependencies"]) or "-", entry["migration"]])
        lines += [f"## {service} ({len(tables)} tables, database "
                  f"`{ownership['services'][service]['database']}`)", ""]
        lines += _table(["table", "module", "target", "placement", "city_id derived from", "partition key",
                         "columns", "FK parents", "migration"], rows)
        notes = [(name, entry.get("mixed"), entry.get("note")) for name, entry in sorted(tables.items())]
        lines += [f"### {service}: mixed tables and notes", ""]
        lines += [f"- `{name}` (mixed): {mixed}" for name, mixed, _ in notes if mixed]
        lines += [f"- `{name}`: {note}" for name, _, note in notes if note] + [""]
    return "\n".join(lines).rstrip() + "\n"


def _mermaid_entity(name, table):
    foreign = {column for fk in table["fks"] for column in fk["columns"]}
    lines = [f"    {name} {{"]
    for column, kind, _ in table["columns"]:
        keys = [key for key, members in (("PK", table["pk"]), ("FK", foreign)) if column in members]
        if keys:
            word = kind.replace(" ", "_").split("(")[0].replace("[]", "_array")
            lines.append(f"        {word} {column} {', '.join(keys)}")
    return lines + ["    }"]


def _diagram(owned, catalog):
    lines = ["```mermaid", "erDiagram"]
    for name in owned:
        lines += _mermaid_entity(name, catalog[name])
        for fk in catalog[name]["fks"]:
            left = "|o" if fk["nullable"] else "||"
            # A unique foreign key allows at most one child row per parent.
            right = "o|" if fk["unique"] else "o{"
            lines.append(f"    {fk['parent']} {left}--{right} {name} : \"{', '.join(fk['columns'])}\"")
    return lines + ["```", ""]


def render_plain_references(ownership):
    """Identifiers without a database constraint: the application validates them (ADR-024)."""
    rows = [[service, name, parent] for service, tables in sorted(ownership["tables"].items())
            for name, entry in sorted(tables.items()) for parent in entry.get("plain_references", [])]
    return ["## References without a foreign key", "",
            "Validated by the application; orphans are reported by `cross_boundary_orphans()`.", ""] \
        + _table(["service", "child", "parent"], rows)


def render_erd(ownership, catalogs, rows):
    lines = ["# Database ERD", "",
             "Generated by `scripts/db_inventory.py`. Do not edit. One diagram per owner module; only key",
             "columns are shown; a box without columns belongs to another module.", ""]
    lines += render_boundaries(rows) + render_plain_references(ownership)
    for service, tables in sorted(ownership["tables"].items()):
        lines += [f"## {service}", ""]
        for module in sorted({_module(entry) for entry in tables.values()}):
            owned = sorted(name for name, entry in tables.items() if _module(entry) == module)
            lines += [f"### {service}: {module}", ""] + _diagram(owned, catalogs[service])
    return "\n".join(lines).rstrip() + "\n"


def parse_arguments(argv):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--psql", default="psql", help="psql command without -d")
    parser.add_argument("--database", action="append", default=[], metavar="SERVICE=NAME",
                        help="live database of a service (default: the name in the ownership file)")
    parser.add_argument("--output", type=Path, default=OUTPUT)
    return parser.parse_args(argv)


def main(argv=None):
    arguments = parse_arguments(argv)
    ownership = yaml.safe_load(OWNERSHIP.read_text())
    names = {service: data["database"] for service, data in ownership["services"].items()}
    names.update(dict(item.split("=", 1) for item in arguments.database))
    catalogs = {service: read_catalog(arguments.psql, names[service]) for service in ownership["tables"]}
    problems = [f"{service}: {problem}" for service, tables in sorted(ownership["tables"].items())
                for problem in drift(tables, catalogs[service])]
    if problems:
        print("\n".join(problems), file=sys.stderr)
        return 1
    rows = foreign_keys(ownership, catalogs)
    arguments.output.mkdir(parents=True, exist_ok=True)
    (arguments.output / "TABLE_INVENTORY.md").write_text(render_inventory(ownership, catalogs))
    (arguments.output / "DATABASE_ERD.md").write_text(render_erd(ownership, catalogs, rows))
    print(json.dumps({"foreign_keys": len(rows), **Counter(r["kind"] for r in rows)}, sort_keys=True))
    return 0


if __name__ == "__main__":
    sys.exit(main())
