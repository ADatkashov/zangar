"""Small GitHub REST client over the `gh` CLI, plus the workflow-run collector. Read-only except `post`."""
import concurrent.futures
import datetime as dt
import json
import subprocess
import time

TRANSIENT_ERRORS = ("HTTP 500", "HTTP 502", "HTTP 503", "HTTP 504", "HTTP 429", "rate limit", "timed out",
                    "timeout", "connection reset", "EOF", "could not resolve host", "connection refused")


class ApiError(RuntimeError):
    pass


class GitHub:
    def __init__(self, repo, attempts=4, delay=5, sleep=time.sleep, run=subprocess.run):
        self.base = f"repos/{repo}"
        self.repo = repo
        self.attempts, self.delay, self.sleep, self.run = attempts, delay, sleep, run
        self.calls = 0
        self.log_errors = []

    def _send(self, command):
        """Newer `gh` (hosted runners) refuses a body with terminal escapes, which job logs have, unless told to;
        older `gh` does not know the flag, so it is added only when asked for."""
        done = self.run(command, capture_output=True)
        if done.returncode and b"--allow-escape-sequences" in done.stderr:
            done = self.run([*command, "--allow-escape-sequences"], capture_output=True)
        return done

    def _call(self, method, path, attempts):
        error = ""
        for attempt in range(1, attempts + 1):
            self.calls += 1
            done = self._send(["gh", "api", "-X", method, f"{self.base}/{path}"])
            if done.returncode == 0:
                return done.stdout.decode("utf-8", "replace")
            error = done.stderr.decode("utf-8", "replace").strip()[:300]
            if attempt == attempts or not any(t.lower() in error.lower() for t in TRANSIENT_ERRORS):
                break
            self.sleep(self.delay * 2 ** (attempt - 1))
        raise ApiError(f"{method} {path.split('?')[0]}: {error}")

    def text(self, path):
        return self._call("GET", path, self.attempts)

    def get(self, path):
        return json.loads(self.text(path))

    def post(self, path):
        """Never repeated blindly: the caller re-reads the state to learn whether it took effect."""
        self._call("POST", path, 1)


RUN_KEYS = ("id", "name", "path", "event", "status", "conclusion", "run_attempt", "head_sha", "head_branch",
            "created_at", "run_started_at", "updated_at")
JOB_KEYS = ("id", "name", "status", "conclusion", "run_attempt", "created_at", "started_at", "completed_at",
            "labels", "runner_name")


def slim_job(job):
    out = {k: job.get(k) for k in JOB_KEYS}
    out["steps"] = [{k: s.get(k) for k in ("name", "conclusion", "started_at", "completed_at")}
                    for s in job.get("steps") or []]
    return out


def list_runs(github, days, today=None):
    """All runs created in the last `days` days, one query per day (a query returns at most 1000)."""
    today = today or dt.datetime.now(dt.timezone.utc).date()
    runs, truncated = {}, []
    for offset in range(days):
        day = today - dt.timedelta(days=offset)
        for page in range(1, 11):
            data = github.get(f"actions/runs?created={day}&per_page=100&page={page}")
            for run in data["workflow_runs"]:
                runs[run["id"]] = {k: run.get(k) for k in RUN_KEYS}
            if len(data["workflow_runs"]) < 100:
                break
        if data.get("total_count", 0) > 1000:
            truncated.append(str(day))
    return list(runs.values()), truncated


def stratum(run):
    if (run.get("run_attempt") or 1) > 1:
        return "rerun"
    if run.get("conclusion") in ("failure", "timed_out", "startup_failure"):
        return "failure"
    return run.get("conclusion") or "running"


def sample_runs(runs, budget, per_success=10):
    """Run ids whose jobs are fetched: failures and re-runs first, then TestFlight publishing, a spread of
    cancelled runs and the newest successes of every workflow, up to `budget`."""
    newest = sorted(runs, key=lambda r: r["created_at"], reverse=True)
    groups = {}
    for run in newest:
        groups.setdefault((run["path"], stratum(run)), []).append(run["id"])
    wanted = [i for (_, s), ids in groups.items() if s in ("failure", "rerun") for i in ids]
    wanted += [r["id"] for r in newest if "testflight" in r["path"] and r["conclusion"] == "success"]
    for name, limit in (("success", per_success), ("cancelled", per_success)):
        for index in range(limit):  # round robin, so every workflow is represented within the budget
            wanted += [ids[index] for (_, s), ids in groups.items() if s == name and index < len(ids)]
    return list(dict.fromkeys(wanted))[:budget]


def fetch_jobs(github, run_ids, workers=4):
    def one(run_id):
        try:
            data = github.get(f"actions/runs/{run_id}/jobs?filter=all&per_page=100")
            return run_id, [slim_job(j) for j in data["jobs"]]
        except ApiError:
            return run_id, None

    with concurrent.futures.ThreadPoolExecutor(workers) as pool:
        return {run_id: jobs for run_id, jobs in pool.map(one, run_ids) if jobs is not None}


def fetch_logs(github, job_ids, workers=4):
    def one(job_id):
        try:
            return job_id, github.text(f"actions/jobs/{job_id}/logs")
        except ApiError as error:
            github.log_errors.append(str(error).split(": ", 1)[-1])
            return job_id, None

    with concurrent.futures.ThreadPoolExecutor(workers) as pool:
        return {job_id: log for job_id, log in pool.map(one, job_ids) if log is not None}


def fetch_annotations(github, job_ids, workers=4):
    def one(job_id):
        try:
            return job_id, [a.get("message") or "" for a in github.get(f"check-runs/{job_id}/annotations")]
        except ApiError:
            return job_id, None

    with concurrent.futures.ThreadPoolExecutor(workers) as pool:
        return {job_id: notes for job_id, notes in pool.map(one, job_ids) if notes is not None}


def merged_pulls(github, since, pages=5):
    merged = []
    for page in range(1, pages + 1):
        pulls = github.get(f"pulls?state=closed&sort=updated&direction=desc&per_page=100&page={page}")
        merged += [{"number": p["number"], "created_at": p["created_at"], "merged_at": p["merged_at"]}
                   for p in pulls if p.get("merged_at") and p["merged_at"] >= since]
        if len(pulls) < 100 or pulls[-1]["updated_at"] < since:
            break
    return merged


def open_pulls(github):
    return [{"number": p["number"], "head_sha": p["head"]["sha"], "draft": p["draft"],
             "updated_at": p["updated_at"]} for p in github.get("pulls?state=open&per_page=100")]
