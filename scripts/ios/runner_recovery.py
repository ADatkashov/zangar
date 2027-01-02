#!/usr/bin/env python3
"""Bounded recovery from GitHub never assigning a hosted runner to an iOS build job.

A run of ios.yml (a push to main, or a pull request from this repository that is still open at that
commit) is re-run (failed jobs only) when, and only when, every job that did not pass never got a
runner, executed no step and carries GitHub's own "not acquired" annotation. Anything else (a build
error, a timeout, a person cancelling) is left red. At most MAX_ATTEMPTS attempts per run, with a
growing pause. After a main re-run turns green, the TestFlight DEV gates that rejected the commit
are re-run; the gate itself is unchanged and judges everything again.
"""
import argparse
import json
import subprocess
import sys
import time
from urllib.parse import quote

WORKFLOW = ".github/workflows/ios.yml"
GATE_WORKFLOW = "ios-testflight-dev.yml"
GATE_JOB = "Green main gate"
NOT_ACQUIRED = "was not acquired by Runner of type hosted"
# Attempts of one run, the original included: shortages outlasted three attempts on main several times,
# and four on 2026-12-31 (a pull request whose fifth attempt had to be started by hand).
MAX_ATTEMPTS = 6
BACKOFF = 600  # times the number of the attempt that just failed, at most 3
INTERVAL = 60
TIMEOUT = 170 * 60
PASSED = ("success", "skipped")


class GitHub:
    def __init__(self, repo):
        self.base = f"repos/{repo}"

    def get(self, path):
        return json.loads(self._call("GET", path))

    def post(self, path):
        self._call("POST", path)

    def _call(self, method, path):
        cmd = ["gh", "api", "-X", method, f"{self.base}/{path}"]
        return subprocess.run(cmd, capture_output=True, text=True, check=True).stdout


def eligible(run, repo):
    """Only this repository's own ios.yml runs: pushes to main and its own pull requests (no forks)."""
    return (run.get("path") == WORKFLOW
            and (run.get("event") == "pull_request"
                 or (run.get("event") == "push" and run.get("head_branch") == "main"))
            and (run.get("head_repository") or {}).get("full_name") == repo)


def stale(github, repo, run):
    """A pull request run whose commit is no longer the head of an open pull request. Re-running it
    would join the branch's concurrency group and cancel the run of the newer commit."""
    if run.get("event") != "pull_request":
        return False
    head = quote(f"{repo.split('/')[0]}:{run['head_branch']}", safe="")
    pulls = github.get(f"pulls?state=open&head={head}&per_page=20")
    return not any(pull["head"]["sha"] == run["head_sha"] for pull in pulls)


def never_ran(job, annotations):
    return (job.get("conclusion") in ("cancelled", "failure") and not job.get("runner_id") and not job.get("steps")
            and any(NOT_ACQUIRED in (note.get("message") or "") for note in annotations))


def lost_to_capacity(jobs, annotations_of):
    """True when at least one job did not pass and each such job never got a runner."""
    broken = [job for job in jobs if job.get("conclusion") not in PASSED]
    return bool(broken) and all(never_ran(job, annotations_of(job["id"])) for job in broken)


def refusal(github, repo, run):
    """Why this completed, unsuccessful run must not be re-run; None when it may."""
    if not eligible(run, repo):
        return "not a main push or own pull request run of ios.yml"
    if run.get("conclusion") != "failure":
        return f"conclusion is {run.get('conclusion')}"
    if run["run_attempt"] >= MAX_ATTEMPTS:
        return f"already at attempt {run['run_attempt']} of {MAX_ATTEMPTS}"
    jobs = github.get(f"actions/runs/{run['id']}/jobs?filter=latest&per_page=100")["jobs"]
    if not lost_to_capacity(jobs, lambda job_id: github.get(f"check-runs/{job_id}/annotations")):
        return "a failed job ran, or failed for another reason"
    if stale(github, repo, run):
        return "the pull request has moved on or is closed"
    return None


def completed(github, run_id, attempt, deadline, sleep, now):
    """The run once attempt `attempt` (or a later one) has finished; None at the deadline."""
    while True:
        run = github.get(f"actions/runs/{run_id}")
        if run["run_attempt"] >= attempt and run["status"] == "completed":
            return run
        if now() >= deadline:
            return None
        sleep(INTERVAL)


def rejected_gate(github, run, sha):
    """A TestFlight DEV run of commit `sha` where only the green main gate failed."""
    if sha not in (run.get("display_title") or "") or run.get("run_attempt", MAX_ATTEMPTS) >= MAX_ATTEMPTS:
        return False
    if run.get("status") != "completed" or run.get("conclusion") != "failure":
        return False
    jobs = github.get(f"actions/runs/{run['id']}/jobs?filter=latest&per_page=100")["jobs"]
    return [job["name"] for job in jobs if job.get("conclusion") not in PASSED] == [GATE_JOB]


def retry_gates(github, sha):
    runs = github.get(f"actions/workflows/{GATE_WORKFLOW}/runs?branch=main&per_page=50")["workflow_runs"]
    ids = [run["id"] for run in runs if rejected_gate(github, run, sha)]
    for run_id in ids:
        github.post(f"actions/runs/{run_id}/rerun-failed-jobs")
        print(f"::notice::re-running the TestFlight DEV gate, run {run_id}")
    return ids


def recover(github, repo, run_id, sleep=time.sleep, now=time.monotonic):
    deadline = now() + TIMEOUT
    run = completed(github, run_id, 1, deadline, sleep, now)
    while run and run["conclusion"] != "success":
        reason = refusal(github, repo, run)
        if reason:
            print(f"::notice::no automatic re-run: {reason}")
            return 0
        attempt = run["run_attempt"]
        sleep(BACKOFF * min(attempt, 3))
        if stale(github, repo, run):  # pushed to or closed during the pause
            print("::notice::no automatic re-run: the pull request has moved on or is closed")
            return 0
        if github.get(f"actions/runs/{run_id}")["run_attempt"] == attempt:  # nobody re-ran it meanwhile
            github.post(f"actions/runs/{run_id}/rerun-failed-jobs")
            print(f"::notice::no runner was assigned; re-running failed jobs as attempt {attempt + 1}")
        run = completed(github, run_id, attempt + 1, deadline, sleep, now)
    if not run:
        print("::error::the re-run did not finish in time")
        return 1
    if eligible(run, repo) and run["event"] == "push" and run["run_attempt"] > 1:
        retry_gates(github, run["head_sha"])
    return 0


def main(argv=None):
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo", required=True)
    parser.add_argument("--run-id", required=True, type=int)
    args = parser.parse_args(argv)
    return recover(GitHub(args.repo), args.repo, args.run_id)


if __name__ == "__main__":
    sys.exit(main())
