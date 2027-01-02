#!/usr/bin/env python3
"""CI/CD metrics from GitHub Actions data. JSON contract: docs/ci-cd/RELIABILITY_BASELINE.md, "JSON contract".

    python3 -m scripts.ci.metrics --repo OWNER/REPO --days 7 --out ci-metrics
    python3 -m scripts.ci.metrics --data-dir DIR --out ci-metrics     # offline, from saved runs.json/jobs.json

Job details are sampled (see `sampling` in the output); run counts and run durations are not.
"""
import argparse
import collections
import datetime as dt
import json
import os
import re
import sys
from pathlib import Path

from scripts.ci import classify, flaky, metrics_github

SCHEMA_VERSION = 1
FAILED = ("failure", "timed_out", "startup_failure")
CI_EVENTS = ("push", "pull_request", "schedule", "workflow_run", "workflow_dispatch")
DEPLOY = re.compile(r"(-deploy|terraform-apply|identity-realm-apply|testflight-(dev|prod))\.yml$")
INFRA_CLASSES = ("INFRASTRUCTURE", "NETWORK", "RUNNER_CAPACITY")
HUNG_AFTER_MINUTES = 90
BASELINE = Path(__file__).with_name("metrics_baseline.json")


def parse(value):
    return dt.datetime.fromisoformat(value.replace("Z", "+00:00")) if value else None


def seconds(start, end):
    return (parse(end) - parse(start)).total_seconds() if start and end else None


def percentile(values, fraction):
    """Nearest-rank percentile; None for no data."""
    if not values:
        return None
    ordered = sorted(values)
    return ordered[min(len(ordered) - 1, max(0, int(-(-fraction * len(ordered) // 1)) - 1))]


def spread(values):
    if not values:
        return {"count": 0, "avg": None, "p50": None, "p95": None}
    return {"count": len(values), "avg": round(sum(values) / len(values), 1),
            "p50": round(percentile(values, 0.5), 1), "p95": round(percentile(values, 0.95), 1)}


def rate(part, whole):
    return round(part / whole, 4) if whole else None


def name_of(run):
    return run["path"].split("@")[0].rsplit("/", 1)[-1]


def executed_jobs(jobs):
    """Jobs that really ran, once: a re-run lists the untouched jobs again under new ids."""
    unique = {}
    for job in jobs:
        duration = seconds(job.get("started_at"), job.get("completed_at"))
        if not job.get("steps") or job.get("conclusion") == "skipped" or not duration or duration < 0:
            continue
        unique.setdefault((job["name"], job["started_at"], job["completed_at"], job.get("runner_name")), job)
    return list(unique.values())


def os_of(job):
    labels = " ".join(job.get("labels") or []).lower()
    return "macos" if "macos" in labels else "windows" if "windows" in labels else "linux"


def runner_minutes(runs, jobs):
    """Mean sampled job minutes of each (workflow, outcome) stratum times the stratum's population."""
    population = collections.Counter((name_of(r), metrics_github.stratum(r)) for r in runs)
    sampled = collections.defaultdict(list)
    for run in runs:
        if run["id"] in jobs:
            minutes = collections.Counter()
            for job in executed_jobs(jobs[run["id"]]):
                minutes[os_of(job)] += seconds(job["started_at"], job["completed_at"]) / 60
            sampled[(name_of(run), metrics_github.stratum(run))].append(minutes)
    total, unsampled = collections.defaultdict(collections.Counter), 0
    for key, size in population.items():
        if not sampled[key]:
            unsampled += size
            continue
        for system, minutes in sum(sampled[key], collections.Counter()).items():
            total[key[0]][system] += minutes * size / len(sampled[key])
    return total, unsampled


def recovery_times(runs):
    """Hours from a red main run to the next green run of the same workflow."""
    times, broken = [], {}
    for run in sorted(runs, key=lambda r: r["updated_at"]):
        if run.get("head_branch") != "main" or run.get("event") not in ("push", "schedule", "workflow_run"):
            continue
        if run.get("conclusion") in FAILED:
            broken.setdefault(name_of(run), run["updated_at"])
        elif run.get("conclusion") == "success" and name_of(run) in broken:
            times.append(seconds(broken.pop(name_of(run)), run["updated_at"]) / 3600)
    return times, sorted(broken)


def classify_failures(runs, jobs, logs, annotations):
    """Class distribution of failed jobs that could be judged, weighted to the whole failed population."""
    groups = collections.defaultdict(list)
    for run in runs:
        for job in jobs.get(run["id"]) or []:
            never_ran = not job.get("steps") and job.get("conclusion") in ("failure", "cancelled")
            if job.get("conclusion") not in FAILED and not (never_ran and job["id"] in annotations):
                continue
            key = (name_of(run), job["name"], classify.failed_step(job))
            groups[key].append(job)
    counts, signatures, judged, total = collections.Counter(), collections.Counter(), 0, 0
    for group in groups.values():
        results = []
        for job in group:
            if job.get("steps") and job["id"] not in logs and job["name"] not in classify.AGGREGATE_JOBS:
                continue
            result = classify.classify_job(job, logs.get(job["id"], ""), annotations.get(job["id"], ()))
            results.append(result)
        total += len(group)
        if not results:
            counts["NOT_SAMPLED"] += len(group)
            continue
        judged += len(results)
        weight = len(group) / len(results)
        for result in results:
            label = ("AGGREGATE_GATE" if result.aggregate else
                     "CANCELLED" if result.signature in ("superseded", "cancelled") else result.cls)
            counts[label] += weight
            signatures[(label, result.signature)] += weight
    real = sum(v for k, v in counts.items() if k not in ("AGGREGATE_GATE", "CANCELLED", "NOT_SAMPLED"))
    return {"failed_jobs": total, "judged": judged,
            "by_class": {k: round(v) for k, v in counts.most_common()},
            "by_signature": [{"class": c, "signature": s, "jobs": round(v)}
                             for (c, s), v in signatures.most_common(20)],
            "infrastructure_share": rate(sum(counts[c] for c in INFRA_CLASSES), real),
            "transient_dependency_jobs": round(signatures[("DEPENDENCY", "dependency_rate_limit_or_5xx")]
                                               + signatures[("DEPENDENCY", "sdk_download_corrupt")])}


def cache_hit_rate(logs):
    hit = miss = 0
    for log in logs.values():
        hit += len(re.findall(r"Cache restored successfully|Cache hit for: |Cache hit occurred", log))
        miss += len(re.findall(r"Cache not found for input keys|cache is not found|No cache found", log))
    return {"restores": hit, "misses": miss, "hit_rate": rate(hit, hit + miss), "logs_read": len(logs)}


def compute(runs, jobs, now, logs=None, annotations=None, merged=None, pulls=None):
    logs, annotations = logs or {}, annotations or {}
    jobs = {int(k): v for k, v in jobs.items()}
    done = [r for r in runs if r.get("status") == "completed"]
    judged = [r for r in done if r.get("conclusion") in ("success",) + FAILED]
    days = sorted({r["created_at"][:10] for r in runs})
    span = (parse(max(r["created_at"] for r in runs)) - parse(min(r["created_at"] for r in runs))).total_seconds() \
        if runs else 0
    minutes, unsampled = runner_minutes(done, jobs)

    workflows = []
    for name, group in sorted(collections.defaultdict(list, _by_workflow(done)).items()):
        verdicts = [r for r in group if r.get("conclusion") in ("success",) + FAILED]
        failures = sum(r.get("conclusion") in FAILED for r in verdicts)
        durations = [seconds(r["run_started_at"], r["updated_at"]) for r in group
                     if r.get("conclusion") == "success" and r.get("run_attempt") == 1]
        workflows.append({
            "workflow": name, "runs": len(group), "failures": failures,
            "cancelled": sum(r.get("conclusion") == "cancelled" for r in group),
            "failure_rate": rate(failures, len(verdicts)),
            "reruns": sum((r.get("run_attempt") or 1) - 1 for r in group),
            "duration_seconds": spread(durations),
            "runner_minutes": {k: round(v) for k, v in minutes.get(name, {}).items()},
        })

    queue, job_durations = collections.defaultdict(list), collections.defaultdict(list)
    for run in done:
        for job in executed_jobs(jobs.get(run["id"]) or []):
            wait = seconds(job.get("created_at"), job.get("started_at"))
            if wait is not None and wait >= 0 and job.get("run_attempt") == 1:
                queue[os_of(job)].append(wait)
            if job.get("conclusion") == "success":
                job_durations[(name_of(run), job["name"])].append(
                    seconds(job["started_at"], job["completed_at"]))

    repair, still_red = recovery_times(done)
    deploys = [r for r in judged if DEPLOY.search(name_of(r))]
    published = [r for r in deploys if "testflight" not in name_of(r) and r["conclusion"] == "success"]
    published += [r for r in deploys if "testflight" in name_of(r) and any(
        j["name"].startswith("TestFlight") and j["conclusion"] == "success" for j in jobs.get(r["id"]) or [])]
    deploy_failed = [r for r in deploys if r["conclusion"] in FAILED]

    main = {}
    for run in sorted(done, key=lambda r: r["created_at"]):
        if run.get("head_branch") == "main" and run.get("event") == "push" and run.get("conclusion") != "cancelled":
            main[name_of(run)] = {"conclusion": run["conclusion"], "sha": run["head_sha"], "run_id": run["id"]}
    hung = [{"workflow": name_of(r), "run_id": r["id"], "status": r["status"],
             "age_minutes": round((now - parse(r["run_started_at"] or r["created_at"])).total_seconds() / 60)}
            for r in runs if r.get("status") != "completed"
            and (now - parse(r["run_started_at"] or r["created_at"])).total_seconds() > HUNG_AFTER_MINUTES * 60]

    blockers = []
    for pull in pulls or []:
        latest = {}
        for run in sorted(runs, key=lambda r: r["created_at"]):
            if run["head_sha"] == pull["head_sha"] and run["event"] == "pull_request":
                latest[name_of(run)] = run.get("conclusion") or run.get("status")
        red = sorted(k for k, v in latest.items() if v in FAILED)
        if red:
            blockers.append({"pull": pull["number"], "draft": pull["draft"], "failing": red})

    merge_hours = [seconds(p["created_at"], p["merged_at"]) / 3600 for p in merged or []]
    failures = sum(r["conclusion"] in FAILED for r in judged)
    by_os = collections.Counter()
    rerun = [r for r in judged if (r.get("run_attempt") or 1) > 1]
    first_try = sum(r["conclusion"] == "success" and (r.get("run_attempt") or 1) == 1 for r in judged)
    for counter in minutes.values():
        by_os.update(counter)
    return {
        "schema_version": SCHEMA_VERSION,
        "generated_at": now.strftime("%Y-%m-%dT%H:%M:%SZ"),
        "window": {"first_day": days[0] if days else None, "last_day": days[-1] if days else None,
                   "days": round(span / 86400, 1)},
        "sampling": {"runs": len(runs), "runs_with_job_details": sum(1 for r in runs if r["id"] in jobs),
                     "runs_in_strata_without_job_details": unsampled},
        "totals": {
            "runs": len(runs), "conclusions": dict(collections.Counter(r.get("conclusion") or r["status"] for r in runs)),
            "events": dict(collections.Counter(r["event"] for r in runs)),
            "success_rate": rate(len(judged) - failures, len(judged)), "failure_rate": rate(failures, len(judged)),
            "first_attempt_success_rate": rate(first_try, len(judged)),
            "recovery_success_rate": rate(sum(r["conclusion"] == "success" for r in rerun), len(rerun)),
            "cancelled_rate": rate(sum(r.get("conclusion") == "cancelled" for r in done), len(done)),
            "rerun_runs": sum((r.get("run_attempt") or 1) > 1 for r in runs),
            "retry_rate": rate(sum((r.get("run_attempt") or 1) > 1 for r in runs), len(runs)),
            "runs_per_day": round(len(runs) / (span / 86400), 1) if span else None,
            "successful_run_duration_seconds": spread([seconds(r["run_started_at"], r["updated_at"]) for r in done
                                                       if r["conclusion"] == "success" and r["run_attempt"] == 1]),
            "queue_seconds": {k: spread(v) for k, v in sorted(queue.items())},
            "runner_minutes": {k: round(v) for k, v in by_os.items()},
            "billing": "public repository: standard GitHub-hosted runners are not billed",
            "mttr_hours_main": spread(repair), "main_workflows_still_red": still_red,
            "pr_merge_hours": spread(merge_hours),
            "deployments": len(published), "deployments_per_day": round(len(published) / (span / 86400), 2)
            if span else None,
            "change_failure_rate": rate(len(deploy_failed), len(deploys)),
        },
        "failures": classify_failures(done, jobs, logs, annotations),
        "cache": cache_hit_rate(logs),
        "workflows": workflows,
        "noisiest_workflows": [{"workflow": w["workflow"], "failures": w["failures"], "reruns": w["reruns"]}
                               for w in sorted(workflows, key=lambda w: -(w["failures"] + w["reruns"]))[:10]],
        "slowest_jobs": [{"workflow": w, "job": j, **spread(v)} for (w, j), v in sorted(
            job_durations.items(), key=lambda kv: -percentile(kv[1], 0.5))[:10]],
        "hung_runs": hung,
        "pr_blockers": blockers,
        "release_readiness": {"main_latest": main,
                              "red_on_main": sorted(k for k, v in main.items() if v["conclusion"] != "success")},
    }


def _by_workflow(runs):
    groups = {}
    for run in runs:
        groups.setdefault(name_of(run), []).append(run)
    return groups


def comparable(metrics):
    """The values that also exist in the baseline file, under its names."""
    t = metrics["totals"]
    queue = t["queue_seconds"]
    return {
        "success_rate": t["success_rate"], "first_attempt_success_rate": t["first_attempt_success_rate"],
        "recovery_success_rate": t["recovery_success_rate"], "cancelled_rate": t["cancelled_rate"],
        "retry_rate": t["retry_rate"], "infrastructure_share": metrics["failures"]["infrastructure_share"],
        "duration_p50_seconds": t["successful_run_duration_seconds"]["p50"],
        "duration_p95_seconds": t["successful_run_duration_seconds"]["p95"],
        "mttr_p50_hours": t["mttr_hours_main"]["p50"],
        "pr_merge_p50_hours": t["pr_merge_hours"]["p50"], "pr_merge_p95_hours": t["pr_merge_hours"]["p95"],
        "queue_linux_p95_seconds": queue.get("linux", {}).get("p95"),
        "queue_macos_p95_seconds": queue.get("macos", {}).get("p95"),
        "change_failure_rate": t["change_failure_rate"], "cache_hit_rate": metrics["cache"]["hit_rate"],
    }


def comparison(metrics, baseline):
    lines = ["", f"### Compared with the baseline {baseline['window']} ({baseline['source']})", "",
             "| Metric | Baseline | This window |", "|---|---|---|"]
    for name, now in comparable(metrics).items():
        before = baseline["values"].get(name)
        lines.append(f"| {name} | {'not measured' if before is None else before} | "
                     f"{'no data' if now is None else now} |")
    return "\n".join(lines) + "\n"


def markdown(metrics):
    t, f = metrics["totals"], metrics["failures"]
    d = t["successful_run_duration_seconds"]
    lines = [
        "## CI/CD metrics", "",
        f"Window {metrics['window']['first_day']} to {metrics['window']['last_day']}; {t['runs']} runs, job details "
        f"for {metrics['sampling']['runs_with_job_details']} (sampled, weighted per workflow and outcome).", "",
        "| Metric | Value |", "|---|---|",
        f"| Success / failure rate | {t['success_rate']} / {t['failure_rate']} |",
        f"| Successful run duration avg / P50 / P95 (s) | {d['avg']} / {d['p50']} / {d['p95']} |",
        f"| Retry rate (runs re-run) | {t['retry_rate']} ({t['rerun_runs']}) |",
        f"| Infrastructure share of judged job failures | {f['infrastructure_share']} |",
        f"| MTTR on main, P50 / avg (h) | {t['mttr_hours_main']['p50']} / {t['mttr_hours_main']['avg']} |",
        f"| PR open to merge, P50 / P95 (h) | {t['pr_merge_hours']['p50']} / {t['pr_merge_hours']['p95']} |",
        f"| Deployments per day / change failure rate | {t['deployments_per_day']} / {t['change_failure_rate']} |",
        f"| Runner minutes by OS (estimate) | {t['runner_minutes']} |",
        f"| Cache restore hit rate | {metrics['cache']['hit_rate']} ({metrics['cache']['logs_read']} logs) |",
    ]
    lines += [f"| Queue {k} P50 / P95 (s) | {v['p50']} / {v['p95']} |" for k, v in t["queue_seconds"].items()]
    lines += ["", "### Failed jobs by class", "", "| Class | Jobs |", "|---|---|"]
    lines += [f"| {k} | {v} |" for k, v in f["by_class"].items()]
    lines += ["", "### Noisiest workflows", "", "| Workflow | Failures | Re-runs |", "|---|---|---|"]
    lines += [f"| {w['workflow']} | {w['failures']} | {w['reruns']} |" for w in metrics["noisiest_workflows"]]
    lines += ["", "### Slowest jobs (successful)", "", "| Workflow | Job | P50 s | P95 s |", "|---|---|---|---|"]
    lines += [f"| {j['workflow']} | {j['job']} | {j['p50']} | {j['p95']} |" for j in metrics["slowest_jobs"]]
    lines += ["", f"Hung runs: {[h['run_id'] for h in metrics['hung_runs']] or 'none'}",
              f"Open PRs with a red check: {[b['pull'] for b in metrics['pr_blockers']] or 'none'}",
              f"Red on main: {metrics['release_readiness']['red_on_main'] or 'none'}", ""]
    return "\n".join(lines)


def log_warning(sampling):
    """Unread logs leave failures unclassified, so shares computed from the rest mislead."""
    if not sampling.get("log_error"):
        return ""
    return (f"\n**Logs could not be read** (requested {sampling['logs_requested']}; first error: "
            f"{sampling['log_error']}). Failure classes and the infrastructure share are incomplete.\n")


def collect(github, days, now, job_budget, log_budget):
    runs, truncated = metrics_github.list_runs(github, days, now.date())
    jobs = metrics_github.fetch_jobs(github, metrics_github.sample_runs(runs, job_budget))
    failed, passed, no_runner = {}, [], []
    for run in runs:
        for job in jobs.get(run["id"]) or []:
            if not job["steps"] and job["conclusion"] in ("failure", "cancelled"):
                no_runner.append(job["id"])
            elif job["conclusion"] in FAILED and job["name"] not in classify.AGGREGATE_JOBS:
                failed.setdefault((run["path"], job["name"]), []).append(job["id"])
            elif job["conclusion"] == "success":
                passed.append(job["id"])
    wanted = []
    for index in range(log_budget):
        wanted += [ids[index] for ids in failed.values() if index < len(ids)]
    wanted = wanted[:log_budget * 2 // 3]
    wanted += [c["job_id"] for c in flaky.candidates(runs, jobs)][:log_budget // 6]
    wanted += passed[::max(1, len(passed) // max(1, log_budget // 6))]
    wanted = list(dict.fromkeys(wanted))[:log_budget]
    logs = metrics_github.fetch_logs(github, wanted)
    annotations = metrics_github.fetch_annotations(github, no_runner[:100])
    since = (now - dt.timedelta(days=days)).strftime("%Y-%m-%dT%H:%M:%SZ")
    return {"runs": runs, "jobs": jobs, "logs": logs, "annotations": annotations,
            "merged": metrics_github.merged_pulls(github, since), "pulls": metrics_github.open_pulls(github),
            "truncated_days": truncated, "logs_requested": len(wanted),
            "log_error": next(iter(github.log_errors), None)}


def load(directory):
    directory = Path(directory)
    data = {name: json.loads((directory / f"{name}.json").read_text())
            for name in ("runs", "jobs", "merged", "pulls", "annotations") if (directory / f"{name}.json").exists()}
    if isinstance(data.get("annotations"), list):
        data["annotations"] = {row[0]: row[-1] for row in data["annotations"]}
    data["annotations"] = {int(k): v for k, v in data.get("annotations", {}).items()}
    data["logs"] = {int(p.stem): p.read_text(errors="replace") for p in (directory.parent / "logs").glob("*.log")}
    return data


def main(argv=None):
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo", default=os.environ.get("GITHUB_REPOSITORY"))
    parser.add_argument("--days", type=int, default=7)
    parser.add_argument("--data-dir", help="offline: directory with runs.json and jobs.json (logs in ../logs)")
    parser.add_argument("--out", default="ci-metrics")
    parser.add_argument("--job-budget", type=int, default=500)
    parser.add_argument("--log-budget", type=int, default=150)
    args = parser.parse_args(argv)
    now = dt.datetime.now(dt.timezone.utc)
    if args.data_dir:
        data = load(args.data_dir)
    else:
        data = collect(metrics_github.GitHub(args.repo), args.days, now, args.job_budget, args.log_budget)
    jobs = {int(k): v for k, v in data["jobs"].items()}
    metrics = compute(data["runs"], jobs, now, data.get("logs"), data.get("annotations"), data.get("merged"),
                      data.get("pulls"))
    metrics["sampling"]["days_truncated_by_api"] = data.get("truncated_days", [])
    metrics["sampling"]["logs_requested"] = data.get("logs_requested")
    metrics["sampling"]["log_error"] = data.get("log_error") and classify.sanitize(data["log_error"], 200)
    report = flaky.detect(flaky.candidates(data["runs"], jobs), data.get("logs") or {})
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    (out / "metrics.json").write_text(json.dumps(metrics, indent=2))
    (out / "flaky-tests.json").write_text(json.dumps(report, indent=2))
    text = markdown(metrics) + log_warning(metrics["sampling"]) + comparison(metrics, json.loads(BASELINE.read_text())) + "\n" + flaky.markdown(report)
    (out / "report.md").write_text(text)
    print(text)
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as handle:
            handle.write(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
