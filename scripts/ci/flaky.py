#!/usr/bin/env python3
"""Flaky test detection: a test that failed in a job which later passed on the same commit.

Report only. Nothing here disables, skips or re-runs a test.
"""
import re

from scripts.ci import classify

TEST_LINES = (
    ("flutter", r"^\d\d:\d\d \+\d+(?: ~\d+)? -\d+: (?P<id>.+?) \[E\]$"),
    ("gradle", r"^(?P<id>\S+(?:Test|Tests|IT) > .+?) FAILED$"),
    ("python", r"^(?:FAIL|ERROR): (?P<id>test\w* \([\w.]+\))"),
)
COMPONENTS = (
    (r"apps/zangar_(client|business|pro|control)", lambda m: f"app:{m.group(1)}"),
    (r"client-app|business-app|pro-app|control-app", lambda m: "app:" + m.group(0)[:-4]),
    (r"packages/([\w-]+)", lambda m: f"package:{m.group(1)}"),
    (r"(home-services|beauty|feature-flags|identity)", lambda m: f"service:{m.group(1)}"),
    (r"architecture", lambda m: "ci:architecture"),
)
OWNERS = {"app:client": "Client", "app:business": "Business", "app:pro": "Pro", "app:control": "Control",
          "service:beauty": "Beauty", "service:identity": "Security and Trust", "ci:architecture": "CI/CD platform"}
CAUSES = (
    (r"golden|pixel|matchesGoldenFile", "golden image difference"),
    (r"TimeoutException|timed out|Timeout", "timing or timeout"),
    (r"Connection (refused|reset)|Testcontainers|ContainerLaunch|UnknownHost", "container or network dependency"),
    (r"pumpAndSettle", "animation or async settle"),
    (r"OutOfMemory|heap space", "memory pressure"),
)


def component(test_id, workflow):
    for pattern, name in COMPONENTS:
        match = re.search(pattern, test_id) or re.search(pattern, workflow)
        if match:
            return name(match)
    return "unknown"


def failed_tests(log):
    """[(test id, error signature, suspected cause)] in order of first appearance."""
    lines = classify.clean_log(log)
    found = {}
    for index, line in enumerate(lines):
        for _, pattern in TEST_LINES:
            match = re.match(pattern, line.strip())
            if not match:
                continue
            test_id = re.sub(r"^/home/runner/work/[^/]+/[^/]+/", "", match.group("id"))
            if test_id in found:
                continue
            block = lines[index + 1:index + 25]
            error = next((x.strip() for x in block if re.search(r"Error|Exception|Expected:|Failed|assert", x)), "")
            cause = next((c for p, c in CAUSES if re.search(p, "\n".join([test_id] + block), re.I)), "unknown")
            found[test_id] = (classify.sanitize(re.sub(r"\d+", "N", error), 160), cause)
    return [(test_id, *value) for test_id, value in found.items()]


def candidates(runs, jobs):
    """Failed jobs for which the same workflow, job and commit passed afterwards."""
    history = {}
    for run in runs:
        for job in jobs.get(run["id"]) or []:
            key = (run["path"].split("@")[0].rsplit("/", 1)[-1], job["name"], run["head_sha"])
            history.setdefault(key, {})[(job.get("started_at"), job.get("completed_at"), job.get("runner_name"))] = job
    out = []
    for (workflow, name, sha), unique in history.items():
        if name in classify.AGGREGATE_JOBS:
            continue
        ordered = sorted(unique.values(), key=lambda j: j.get("started_at") or "")
        passed = [j.get("started_at") or "" for j in ordered if j.get("conclusion") == "success"]
        for job in ordered:
            if job.get("conclusion") == "failure" and passed and max(passed) > (job.get("started_at") or ""):
                out.append({"workflow": workflow, "job": name, "sha": sha, "job_id": job["id"],
                            "runner": job.get("runner_name") or ",".join(job.get("labels") or []),
                            "at": job.get("started_at")})
    return out


def detect(found, logs):
    """Aggregate flaky tests over the candidate jobs whose log is available."""
    tests, jobs_without_test = {}, []
    for item in found:
        log = logs.get(item["job_id"])
        if log is None:
            continue
        failures = failed_tests(log)
        if not failures:
            jobs_without_test.append(item)
        for test_id, signature, cause in failures:
            name = component(test_id, item["workflow"])
            entry = tests.setdefault((name, test_id), {
                "test": test_id, "component": name, "signature": signature, "suspected_cause": cause,
                "owner": OWNERS.get(name, "CI/CD platform to triage"), "occurrences": [], "shas": set()})
            entry["occurrences"].append({k: item[k] for k in ("sha", "runner", "job_id", "at")})
            entry["shas"].add(item["sha"])
    report = []
    for entry in tests.values():
        shas = entry.pop("shas")
        entry["frequency"] = len(entry["occurrences"])
        entry["status"] = "recurring" if len(shas) > 1 else "suspected"
        report.append(entry)
    report.sort(key=lambda e: (-e["frequency"], e["test"]))
    return {"tests": report, "candidate_jobs": len(found), "logs_read": sum(i["job_id"] in logs for i in found),
            "passed_on_same_commit_without_a_failed_test": len(jobs_without_test)}


def markdown(report):
    lines = ["## Flaky tests", "",
             f"{len(report['tests'])} tests from {report['logs_read']} of {report['candidate_jobs']} jobs that "
             f"failed and later passed on the same commit; {report['passed_on_same_commit_without_a_failed_test']}"
             " of them name no failed test (infrastructure or build). Report only, no test is disabled."]
    if report["tests"]:
        lines += ["", "| Test | Component | Times | Status | Suspected cause | Owner |", "|---|---|---|---|---|---|"]
        lines += [f"| `{classify.sanitize(t['test'], 120).replace('|', '/')}` | {t['component']} | {t['frequency']} "
                  f"| {t['status']} | {t['suspected_cause']} | {t['owner']} |" for t in report["tests"][:30]]
    return "\n".join(lines) + "\n"
