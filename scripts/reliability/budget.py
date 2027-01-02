"""Fails when a lab stage has a failed journey or a p95 above its budget.

The budgets are regression alarms for a shared CI runner, not service level objectives: they sit several times above the
values measured on 2026-12-30 (orders 1.9 s, catalog 100 0.14 s, catalog 500 1.1 s).
"""
import json
import sys

BUDGETS_MS = {("orders", 100): 8000, ("signed-catalog", 100): 2000, ("signed-catalog", 500): 4000}


def problems(report):
    stage = (report["mode"], report["users"])
    name = f"{stage[0]} {stage[1]}"
    found = []
    if report["failures"]:
        found.append(f"{name}: {report['failures']} failed journeys {report['errors']}")
    if report["p95ms"] is None or report["p95ms"] > BUDGETS_MS[stage]:
        found.append(f"{name}: p95 {report['p95ms']} ms above {BUDGETS_MS[stage]} ms")
    return found


def main(paths):
    found = []
    for path in paths:
        with open(path, encoding="utf-8") as stream:
            found += problems(json.loads(stream.read().splitlines()[-1]))
    for line in found:
        print(f"BUDGET {line}")
    print("Performance budget: " + ("failed" if found else "passed"))
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
