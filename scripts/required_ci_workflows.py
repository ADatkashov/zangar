"""Required CI Gate V2: event driven, never polls.

GitHub only starts a path-filtered workflow when a changed file matches its
`paths`, so a ruleset can never require those workflows directly. This module
derives, from the workflows' own filters, which workflows MUST succeed for a
commit, reads their current results once, and publishes one commit status
(`ci-gate` for pull requests, `main-gate` for pushes to main). It runs again on
every workflow completion, so a successful re-run turns the status green.

It runs only trusted default-branch code (`pull_request_target`, `workflow_run`,
`schedule`, `workflow_dispatch`) and only *reads* the pull request through the
API; no pull request code is checked out or executed. Fails closed: anything
that is not a confirmed success leaves the status red or pending.
"""
import argparse
import base64
import json
import re
import subprocess
import sys
import time
from pathlib import Path

import yaml

WORKFLOW_DIR = ".github/workflows"
LEGACY_GATE = ("architecture.yml", "ci-gate")  # the old polling job, still present on older commits
FILTER_LIMIT = 300  # GitHub path filters only look at this many changed files
MAX_FILES = 3000  # the pull request files API stops here; beyond it everything is required
BLOCKING = ("FAILURE", "INFRASTRUCTURE_FAILURE", "TIMED_OUT", "CANCELLED", "SKIPPED")
WAITING = ("IN_PROGRESS", "QUEUED", "MISSING")


def glob_to_regex(pattern):
    """GitHub Actions filter glob: `*` stays in a segment, `**` crosses `/`."""
    out, i = [], 0
    while i < len(pattern):
        if pattern.startswith("**/", i):
            out.append("(?:.*/)?")
            i += 3
        elif pattern.startswith("**", i):
            out.append(".*")
            i += 2
        elif pattern[i] == "*":
            out.append("[^/]*")
            i += 1
        else:
            out.append(re.escape(pattern[i]))
            i += 1
    return re.compile("".join(out) + r"\Z")


def path_matches(path, patterns):
    """Ordered include/exclude (`!`) evaluation, as GitHub does."""
    matched = False
    for pattern in patterns:
        if pattern.startswith("!"):
            if glob_to_regex(pattern[1:]).match(path):
                matched = False
        elif glob_to_regex(pattern).match(path):
            matched = True
    return matched


def event_filter(workflow, event):
    on = workflow.get(True, workflow.get("on"))  # YAML 1.1 parses `on:` as True
    if isinstance(on, str):
        on = {on: None}
    if isinstance(on, list):
        on = {name: None for name in on}
    if not isinstance(on, dict) or event not in on:
        return None
    return on[event] or {}


def required_workflows(workflows, changed_paths, event="pull_request", branch="main"):
    """workflows: {file name: parsed yaml}. Returns sorted file names that must pass."""
    required = []
    for name, workflow in workflows.items():
        filters = event_filter(workflow, event)
        if filters is None:
            continue
        if event == "push":
            branches = filters.get("branches")
            if branches is None and "tags" in filters:
                continue  # tag-only push trigger
            if branches is not None and not path_matches(branch, branches):
                continue
        if "paths" in filters:
            hit = any(path_matches(p, filters["paths"]) for p in changed_paths)
        elif "paths-ignore" in filters:
            hit = any(not path_matches(p, filters["paths-ignore"]) for p in changed_paths)
        else:
            hit = True  # unfiltered workflow runs on every change
        if hit:
            required.append(name)
    return sorted(required)


def load_workflows(directory=WORKFLOW_DIR):
    return {p.name: yaml.safe_load(p.read_text()) for p in sorted(Path(directory).glob("*.yml"))}


def run_state(run):
    """One workflow run -> state name."""
    status, conclusion = run.get("status"), run.get("conclusion")
    if status != "completed":
        return "IN_PROGRESS" if status == "in_progress" else "QUEUED"
    return {
        "success": "SUCCESS",
        "failure": "FAILURE",
        "startup_failure": "FAILURE",
        "cancelled": "CANCELLED",
        "skipped": "SKIPPED",
        "timed_out": "TIMED_OUT",
        "action_required": "QUEUED",  # waits for a maintainer to approve the run
    }.get(conclusion, "FAILURE")


def latest_run(runs):
    """Newest run, newest attempt: a re-run keeps its run number and raises the attempt."""
    return max(runs, key=lambda r: (r.get("run_number", 0), r.get("run_attempt", 1), r.get("created_at", "")))


def workflow_file(run):
    return run.get("path", "").split("@")[0].rsplit("/", 1)[-1]


def evaluate(required, runs, head_sha, event="pull_request", is_infrastructure=lambda run: False):
    """-> {workflow file: (state, run or None)} using only runs of `event` for `head_sha`."""
    by_file = {}
    for run in runs:
        if run.get("head_sha") == head_sha and run.get("event") == event:
            by_file.setdefault(workflow_file(run), []).append(run)
    states = {}
    for name in required:
        if name not in by_file:
            states[name] = ("MISSING", None)
            continue
        run = latest_run(by_file[name])
        state = run_state(run)
        if state == "FAILURE" and is_infrastructure(run):
            state = "INFRASTRUCTURE_FAILURE"
        states[name] = (state, run)
    return states


def aggregate(states):
    """-> (commit status state, description). Code failures outrank infrastructure ones."""
    def names(*wanted):
        return sorted(n for n, (s, _) in states.items() if s in wanted)

    broken = names("FAILURE", "SKIPPED")
    if broken:
        return "failure", _describe("failed", broken)
    infrastructure = names("INFRASTRUCTURE_FAILURE", "TIMED_OUT", "CANCELLED")
    if infrastructure:
        return "error", _describe("did not finish (infrastructure, cancel or timeout)", infrastructure)
    waiting = names(*WAITING)
    if waiting:
        return "pending", _describe("waiting", waiting)
    return "success", f"{len(states)} required workflow(s) succeeded"


def _describe(what, names):
    listed = ", ".join(n.removesuffix(".yml") for n in names)
    return f"{len(names)} {what}: {listed}"[:140]


class GitHub:
    """`gh api` with bounded retries. A lasting API failure raises: the status is then not updated."""

    def __init__(self, repo, sleep=time.sleep, run=subprocess.run):
        self.repo, self.sleep, self.run = repo, sleep, run

    def call(self, path, method="GET", fields=None, attempts=4):
        args = ["gh", "api", "-X", method, f"repos/{self.repo}/{path}"]
        for key, value in (fields or {}).items():
            args += ["-f", f"{key}={value}"]
        for attempt in range(1, attempts + 1):
            result = self.run(args, capture_output=True, text=True)
            if result.returncode == 0:
                return json.loads(result.stdout or "null")
            permanent = re.search(r"HTTP (401|404|422)", result.stderr)
            if permanent or attempt == attempts:
                raise RuntimeError(f"gh api {path} failed: {result.stderr.strip()[:300]}")
            self.sleep(2 ** attempt)

    def pages(self, path, fields=None, key=None, limit=30):
        items = []
        for page in range(1, limit + 1):
            body = self.call(path, fields={**(fields or {}), "per_page": 100, "page": page})
            batch = body[key] if key else body
            items += batch
            if len(batch) < 100:
                break
        return items

    def runs(self, head_sha):
        return self.pages("actions/runs", {"head_sha": head_sha}, key="workflow_runs")

    def failed_jobs(self, run):
        jobs = self.pages(f"actions/runs/{run['id']}/jobs", {"filter": "latest"}, key="jobs")
        return [j for j in jobs if j.get("conclusion") not in ("success", "skipped")]

    def publish(self, sha, context, state, description, url):
        """Post the status only when it changes (GitHub caps statuses per commit)."""
        current = next((s for s in self.call(f"commits/{sha}/statuses", fields={"per_page": 100})
                        if s["context"] == context), None)
        if current and current["state"] == state and current["description"] == description:
            return False
        self.call(f"statuses/{sha}", "POST",
                  {"state": state, "context": context, "description": description, "target_url": url})
        return True


def changed_paths(files):
    """Pull request / commit file entries -> paths, including the old name of a rename."""
    paths = []
    for entry in files:
        paths.append(entry["filename"])
        if entry.get("previous_filename"):
            paths.append(entry["previous_filename"])
    return paths


class InvalidWorkflow(ValueError):
    pass


def head_workflows(github, files, head_sha):
    """Workflow files the change adds or edits, as data (safe_load only, never executed)."""
    changed = {}
    for entry in files:
        path = entry["filename"]
        directory, _, name = path.rpartition("/")
        if directory != WORKFLOW_DIR or not name.endswith(".yml") or entry.get("status") == "removed":
            continue
        body = github.call(f"contents/{path}", fields={"ref": head_sha})
        try:
            workflow = yaml.safe_load(base64.b64decode(body["content"]))
        except yaml.YAMLError:
            workflow = None
        if not isinstance(workflow, dict):
            raise InvalidWorkflow(name)
        changed[name] = workflow
    return changed


def required_for_change(trusted, proposed, files, event="pull_request", truncated=False):
    """Union of the default branch's and the change's filters, so a change cannot drop a check.

    A workflow the change deletes is no longer required.
    """
    gone = [e["filename"] for e in files if e.get("status") == "removed"]
    gone += [e["previous_filename"] for e in files if e.get("status") == "renamed" and e.get("previous_filename")]
    removed = {path.rsplit("/", 1)[-1] for path in gone if path.startswith(WORKFLOW_DIR + "/")}
    paths = changed_paths(files)
    required = set()
    for workflows in (trusted, {**trusted, **proposed}):
        available = {n: w for n, w in workflows.items() if n not in removed}
        if truncated:
            required |= {n for n, w in available.items() if event_filter(w, event) is not None}
        else:
            required |= set(required_workflows(available, paths, event))
    return sorted(required)


def judge_commit(github, sha, required, event, legacy_job=False):
    cache = {}

    def failed(run):
        if run["id"] not in cache:
            cache[run["id"]] = github.failed_jobs(run)
        return cache[run["id"]]

    def infrastructure(run):
        """Only when no failed job executed a single step: no runner ever took it."""
        jobs = failed(run)
        return bool(jobs) and all(not j.get("steps") for j in jobs)

    states = evaluate(required, github.runs(sha), sha, event, infrastructure)
    legacy, job_name = LEGACY_GATE
    state, run = states.get(legacy, (None, None))
    if legacy_job and state == "FAILURE" and [j.get("name") for j in failed(run)] == [job_name]:
        states[legacy] = ("SUCCESS", run)  # this gate replaces that job; every other job passed
    return states, *aggregate(states)


def report(title, states, state, description):
    lines = [f"### {title}: {state}", description, "", "| workflow | state | attempt |", "|---|---|---|"]
    for name, (item, run) in sorted(states.items()):
        link = f"[{run.get('run_attempt', 1)}]({run.get('html_url', '')})" if run else "-"
        lines.append(f"| {name} | {item} | {link} |")
    return "\n".join(lines) + "\n"


def gate_pull_requests(github, pulls, trusted, run_url, out=print, publish=True):
    """Judge every open pull request sharing one head SHA; the status is per SHA, so require the union."""
    if not pulls:
        return None
    sha = pulls[0]["head"]["sha"]
    required = set()
    legacy_job = True
    for pull in pulls:
        files = github.pages(f"pulls/{pull['number']}/files", limit=MAX_FILES // 100)
        truncated = pull.get("changed_files", len(files)) > len(files)
        # A change that edits the old gate's workflow could name any failing job `ci-gate`: no pass for it.
        legacy_job &= not truncated and f"{WORKFLOW_DIR}/{LEGACY_GATE[0]}" not in changed_paths(files)
        try:
            proposed = head_workflows(github, files, sha)
        except InvalidWorkflow as error:
            out(f"### ci-gate {sha[:8]}: failure\ninvalid workflow file {error}\n")
            if publish:
                github.publish(sha, "ci-gate", "failure", f"invalid workflow file: {error}"[:140], run_url)
            return "failure"
        required |= set(required_for_change(trusted, proposed, files, truncated=truncated))
    states, state, description = judge_commit(github, sha, sorted(required), "pull_request", legacy_job)
    if state == "pending" and any(p.get("changed_files", 0) > FILTER_LIMIT for p in pulls):
        description = f"over {FILTER_LIMIT} files, GitHub may skip workflows (split the PR). {description}"[:140]
    out(report(f"ci-gate {sha[:8]}", states, state, description))
    if publish:
        github.publish(sha, "ci-gate", state, description, run_url)
    return state


def gate_main_commit(github, sha, trusted, run_url, out=print, publish=True):
    files = github.call(f"commits/{sha}", fields={"per_page": 300})["files"]
    required = required_for_change(trusted, {}, files, event="push", truncated=len(files) >= 300)
    # A push of several commits is filtered on all of them, the head commit's files are not: every push run
    # GitHub did start for this SHA must pass too.
    started = {workflow_file(r) for r in github.runs(sha)
               if r.get("event") == "push" and r.get("head_branch") == "main"}
    required = sorted(set(required) | (started & set(trusted)))
    states, state, description = judge_commit(github, sha, required, "push")
    out(report(f"main-gate {sha[:8]}", states, state, description))
    if publish:
        github.publish(sha, "main-gate", state, description, run_url)
    return state


def open_pulls(github, head_sha=None, number=None):
    if number:
        pulls = [github.call(f"pulls/{number}")]
    else:
        pulls = [p for p in github.pages("pulls", {"state": "open"})
                 if head_sha is None or p["head"]["sha"] == head_sha]
        pulls = [github.call(f"pulls/{p['number']}") for p in pulls]  # list entries lack changed_files
    return [p for p in pulls if p["state"] == "open"]


def main(argv=None, github=None):
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo", required=True)
    target = parser.add_mutually_exclusive_group(required=True)
    target.add_argument("--head-sha", help="pull request head commit")
    target.add_argument("--pr", type=int)
    target.add_argument("--main-sha", help="commit pushed to main")
    target.add_argument("--sweep", action="store_true", help="re-judge every open pull request")
    parser.add_argument("--run-url", default="")
    parser.add_argument("--summary", help="file to append the report to")
    parser.add_argument("--dry-run", action="store_true", help="report only, post no status")
    args = parser.parse_args(argv)
    github = github or GitHub(args.repo)
    trusted = load_workflows()

    def out(text):
        print(text)
        if args.summary:
            with open(args.summary, "a", encoding="utf-8") as handle:
                handle.write(text)

    options = {"out": out, "publish": not args.dry_run}
    if args.main_sha:
        gate_main_commit(github, args.main_sha, trusted, args.run_url, **options)
        return 0
    if args.sweep:
        groups = {}
        for pull in open_pulls(github):
            groups.setdefault(pull["head"]["sha"], []).append(pull)
        # Backstop for a lost completion event on main.
        gate_main_commit(github, github.call("commits/main")["sha"], trusted, args.run_url, **options)
    else:
        pulls = open_pulls(github, args.head_sha, args.pr)
        groups = {pulls[0]["head"]["sha"]: pulls} if pulls else {}
    if not groups:
        out("No open pull request for this commit (superseded or closed).\n")
    errors = 0
    for pulls in groups.values():
        try:
            gate_pull_requests(github, pulls, trusted, args.run_url, **options)
        except RuntimeError as error:  # keep judging the others; this one keeps its old status
            print(f"::error::{error}", file=sys.stderr)
            errors += 1
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
