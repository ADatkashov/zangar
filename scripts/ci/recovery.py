#!/usr/bin/env python3
"""Bounded, audited re-run of CI jobs that failed only for a positively identified transient reason.

Policy: docs/ci-cd/RETRY_POLICY.md. Only the allow-listed validation workflows, only this repository's
push and pull_request runs, only `rerun-failed-jobs`. `iOS build` (main and pull requests) belongs to
scripts/ios/runner_recovery.py and is not handled here. The CI Gate re-judges a re-run by itself. The job
never waits for the re-run it starts, and its backoff is a few minutes at most. Run from the repository root:
    python3 -m scripts.ci.recovery --repo OWNER/REPO --run-id N [--dry-run]
"""
import argparse
import datetime as dt
import json
import os
import re
import sys
import time
from urllib.parse import quote

from scripts.ci import classify, metrics_github

# Validation workflows only. Anything that deploys, publishes, signs, migrates or talks to DEV is absent.
ALLOWED = (
    "app-lock-package.yml", "architecture.yml", "beauty-api-package.yml", "beauty-image.yml", "beauty-ops.yml",
    "beauty.yml", "business-app.yml", "chat-package.yml", "client-app.yml", "control-app.yml",
    "ai-tower.yml", "database-isolation.yml", "db-routing.yml", "design-package.yml", "feature-flags-image.yml",
    "feature-flags.yml", "home-services-image.yml", "platform-core-image.yml", "home-services.yml", "identity-extended.yml",
    "identity-image.yml", "identity.yml", "maps-launcher-package.yml", "phone-signin-package.yml",
    "pro-app.yml", "push-package.yml", "realtime-package.yml", "secret-scan.yml", "template.yml",
    "terraform.yml", "workspaces-package.yml",
)
# Their publish job runs after a re-run build succeeds, so only pull_request runs may be re-run.
PUBLISHING = ("beauty-image.yml", "feature-flags-image.yml", "home-services-image.yml", "identity-image.yml",
              "platform-core-image.yml")
FORBIDDEN_JOBS = re.compile(r"deploy|terraform apply|release|provision|migrate", re.I)
EVENTS = ("push", "pull_request")
# class -> (highest run attempt that may be created, first backoff in seconds; doubles per attempt)
LIMITS = {"RUNNER_CAPACITY": (3, 120), "DEPENDENCY": (3, 120), "NETWORK": (3, 30), "INFRASTRUCTURE": (2, 60)}
DAILY_BUDGET = 30
BREAKER_HOURS = 6
BREAKER_FAILURES = 3
PASSED = ("success", "skipped", "neutral")


def workflow_file(run):
    return (run.get("path") or "").split("@")[0].rsplit("/", 1)[-1]


def scope_refusal(run, repo):
    """Why this run is outside recovery altogether; None when it is in scope."""
    name = workflow_file(run)
    if name == "ios.yml":
        return "iOS build is recovered by ios-runner-recovery"
    if name not in ALLOWED:
        return f"{name} is not an allow-listed validation workflow"
    if run.get("event") not in EVENTS:
        return f"event {run.get('event')} is never re-run automatically"
    if (run.get("head_repository") or {}).get("full_name") != repo:
        return "run comes from a fork"
    if name in PUBLISHING and run.get("event") != "pull_request":
        return "a re-run on this event could publish an image"
    return None


def stale_refusal(github, run):
    """A newer run or commit makes this one irrelevant."""
    latest = github.get(f"actions/workflows/{workflow_file(run)}/runs?branch={quote(run['head_branch'], safe='')}"
                        f"&event={run['event']}&per_page=1")["workflow_runs"]
    if not latest:
        return "cannot confirm that this is the newest run of its branch"
    if latest[0]["id"] != run["id"] and latest[0]["created_at"] > run["created_at"]:
        return "superseded by a newer run of the same workflow and branch"
    return None


def broken_jobs(jobs):
    return [j for j in jobs if j.get("conclusion") not in PASSED]


def classify_run(github, jobs):
    """[(job, classification)] for every job that did not pass, aggregate gates excluded."""
    results = []
    for job in broken_jobs(jobs):
        if job["name"] in classify.AGGREGATE_JOBS:
            continue
        notes = [a.get("message") or "" for a in github.get(f"check-runs/{job['id']}/annotations")]
        log = github.text(f"actions/jobs/{job['id']}/logs") if job.get("steps") else ""
        results.append((job, classify.classify_job(job, log, notes)))
    return results


def decide(run, results):
    """(delay_seconds, None) to re-run, or (None, reason)."""
    if not results:
        return None, "only aggregate gates failed; nothing to re-run here"
    refused = [f"{job['name']}: {r.cls}/{r.signature}" + (" (mixed)" if r.mixed else "")
               for job, r in results if not r.retryable or r.cls not in LIMITS]
    if refused:
        return None, "not transient: " + "; ".join(refused)
    attempt = run["run_attempt"]
    ceiling = min(LIMITS[r.cls][0] for _, r in results)
    if attempt >= ceiling:
        return None, f"attempt limit reached ({attempt} of {ceiling})"
    return max(LIMITS[r.cls][1] for _, r in results) * 2 ** (attempt - 1), None


def recent_runs(github, hours, now):
    since = (now - dt.timedelta(hours=hours)).strftime("%Y-%m-%dT%H:%M:%SZ")
    runs = []
    for page in range(1, 11):
        data = github.get(f"actions/runs?created=%3E%3D{since}&per_page=100&page={page}")["workflow_runs"]
        runs += data
        if len(data) < 100:
            break
    return runs


def limits_refusal(github, run, now):
    """Repository-wide retry budget and per-workflow circuit breaker. Manual re-runs count too."""
    day = recent_runs(github, 24, now)
    used = sum((r.get("run_attempt") or 1) - 1 for r in day)
    if used >= DAILY_BUDGET:
        return f"retry budget exhausted: {used} re-runs in 24h (limit {DAILY_BUDGET})"
    cut = (now - dt.timedelta(hours=BREAKER_HOURS)).strftime("%Y-%m-%dT%H:%M:%SZ")
    rerun = [r for r in day if r.get("path") == run.get("path") and r["id"] != run["id"]
             and (r.get("run_attempt") or 1) > 1 and r.get("status") == "completed" and r["created_at"] >= cut]
    if len(rerun) >= BREAKER_FAILURES and all(r.get("conclusion") != "success" for r in rerun):
        return f"circuit open: {len(rerun)} re-run runs of this workflow in {BREAKER_HOURS}h, none recovered"
    return None


def recover(github, repo, run_id, dry_run=False, sleep=time.sleep, now=None):
    now = now or dt.datetime.now(dt.timezone.utc)
    audit = {"run_id": run_id, "action": "none", "reason": "", "jobs": [], "dry_run": dry_run}
    run = github.get(f"actions/runs/{run_id}")
    audit.update(workflow=workflow_file(run), attempt=run["run_attempt"], head_sha=run["head_sha"],
                 event=run.get("event"), branch=run.get("head_branch"))
    reason = scope_refusal(run, repo)
    if reason:
        audit["reason"] = reason
        return audit
    if run.get("status") != "completed":
        audit["reason"] = "run is not completed (someone is already re-running it)"
        return audit
    if run.get("conclusion") != "failure":
        audit["reason"] = f"conclusion is {run.get('conclusion')}: cancellations are respected"
        return audit
    reason = stale_refusal(github, run)
    jobs = github.get(f"actions/runs/{run_id}/jobs?filter=latest&per_page=100")["jobs"]
    if not reason and run["event"] != "pull_request" and any(FORBIDDEN_JOBS.search(j["name"]) for j in jobs):
        reason = "the run has a deployment or database job"
    if reason:
        audit["reason"] = reason
        return audit
    results = classify_run(github, jobs)
    audit["jobs"] = [{"id": job["id"], "name": job["name"], **result.to_dict()} for job, result in results]
    delay, reason = decide(run, results)
    reason = reason or limits_refusal(github, run, now)
    if reason:
        audit["reason"] = reason
        return audit
    audit["backoff_seconds"] = delay
    if dry_run:
        audit.update(action="would-rerun", reason="all failed jobs are transient")
        return audit
    sleep(delay)
    fresh = github.get(f"actions/runs/{run_id}")
    if fresh["run_attempt"] != run["run_attempt"] or fresh["status"] != "completed":
        audit["reason"] = "already re-run by someone else during the backoff"
        return audit
    reason = stale_refusal(github, run)
    if reason:
        audit["reason"] = reason
        return audit
    try:
        github.post(f"actions/runs/{run_id}/rerun-failed-jobs")
    except metrics_github.ApiError as error:
        if github.get(f"actions/runs/{run_id}")["run_attempt"] == run["run_attempt"]:
            audit.update(action="failed", reason=classify.sanitize(str(error)))
            return audit
    audit.update(action="rerun", reason="all failed jobs are transient")
    return audit


def summary(audit):
    lines = ["## CI recovery", "",
             f"Run {audit['run_id']} ({audit.get('workflow', '?')}, attempt {audit.get('attempt', '?')}): "
             f"**{audit['action']}**. {classify.sanitize(audit['reason'], 600)}"]
    if audit["jobs"]:
        lines += ["", "| Job | Class | Signature | Retryable | Evidence |", "|---|---|---|---|---|"]
        lines += [f"| {classify.sanitize(j['name'])} | {j['cls']} | {j['signature']} | {j['retryable']} | "
                  f"`{j['evidence'].replace('|', '/')}` |" for j in audit["jobs"]]
    return "\n".join(lines) + "\n"


def main(argv=None):
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo", required=True)
    parser.add_argument("--run-id", required=True, type=int)
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--audit", default="recovery-audit.json")
    args = parser.parse_args(argv)
    code = 0
    try:
        audit = recover(metrics_github.GitHub(args.repo), args.repo, args.run_id, args.dry_run)
    except metrics_github.ApiError as error:  # fail closed and visibly: nothing is re-run on partial data
        audit = {"run_id": args.run_id, "action": "error", "reason": classify.sanitize(str(error)),
                 "jobs": []}
        print("::error::GitHub API unavailable; no automatic re-run")
        code = 1
    with open(args.audit, "w") as handle:
        json.dump(audit, handle, indent=2)
    text = summary(audit)
    print(text)
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as handle:
            handle.write(text)
    return code


if __name__ == "__main__":
    sys.exit(main())
