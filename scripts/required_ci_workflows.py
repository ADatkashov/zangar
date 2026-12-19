"""Aggregate required-CI gate helper.

GitHub only starts a path-filtered workflow when a changed file matches its
`pull_request.paths`. A ruleset can therefore never require those workflows
directly (an unaffected one never reports). This helper derives, from the
workflows' own path filters, which PR workflows MUST have succeeded on the PR
head SHA, and waits for them. An affected workflow that never starts, fails or
is cancelled fails the gate; an unaffected one is not required. Because the
mapping is read from the workflow files, it cannot drift from them.
"""
import argparse
import fnmatch  # noqa: F401  (kept for readers; matching is done by glob_to_regex)
import json
import re
import subprocess
import sys
import time
from pathlib import Path

import yaml

SELF = "architecture.yml"  # hosts the gate itself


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


def pull_request_filter(workflow):
    on = workflow.get(True, workflow.get("on"))  # YAML 1.1 parses `on:` as True
    if isinstance(on, str):
        on = {on: None}
    if isinstance(on, list):
        on = {name: None for name in on}
    if not isinstance(on, dict) or "pull_request" not in on:
        return None
    return on["pull_request"] or {}


def required_workflows(workflows, changed_paths):
    """workflows: {file name: parsed yaml}. Returns sorted file names that must pass."""
    required = []
    for name, workflow in workflows.items():
        if name == SELF:
            continue
        pr = pull_request_filter(workflow)
        if pr is None:
            continue
        if "paths" in pr:
            hit = any(path_matches(p, pr["paths"]) for p in changed_paths)
        elif "paths-ignore" in pr:
            hit = any(not path_matches(p, pr["paths-ignore"]) for p in changed_paths)
        else:
            hit = True  # unfiltered workflow runs on every PR
        if hit:
            required.append(name)
    return sorted(required)


def load_workflows(directory=".github/workflows"):
    return {p.name: yaml.safe_load(p.read_text()) for p in sorted(Path(directory).glob("*.yml"))}


def changed_paths(base, head):
    out = subprocess.run(
        ["git", "diff", "--name-only", "--no-renames", "-z", f"{base}...{head}", "--"],
        capture_output=True, check=True).stdout.decode("utf-8", errors="surrogateescape")
    return [p for p in out.split("\0") if p]


def judge(runs):
    """runs: workflow runs of one file for the head SHA. -> (state, detail)."""
    if not runs:
        return "missing", "no run for this head SHA"
    latest = max(runs, key=lambda r: (r["run_attempt"], r["created_at"]))
    if latest["status"] != "completed":
        return "pending", latest["status"]
    if latest["conclusion"] == "success":
        return "success", ""
    return "failed", str(latest["conclusion"])


def fetch_runs(repo, workflow_file, head_sha):
    out = subprocess.run(
        ["gh", "api", "-X", "GET", f"repos/{repo}/actions/workflows/{workflow_file}/runs",
         "-f", f"head_sha={head_sha}", "-f", "event=pull_request", "-f", "per_page=100",
         "--jq", ".workflow_runs"],
        capture_output=True, text=True, check=True).stdout
    return json.loads(out or "[]")


def wait(repo, head_sha, required, timeout, interval, fetch=fetch_runs, sleep=time.sleep, now=time.monotonic):
    deadline = now() + timeout
    while True:
        states = {w: judge(fetch(repo, w, head_sha)) for w in required}
        failed = {w: s for w, s in states.items() if s[0] == "failed"}
        if failed:
            return False, states
        if all(s[0] == "success" for s in states.values()):
            return True, states
        if now() >= deadline:
            return False, states  # missing/pending at the deadline fails closed
        sleep(interval)


def main(argv=None):
    parser = argparse.ArgumentParser()
    parser.add_argument("--base", required=True)
    parser.add_argument("--head", required=True)
    parser.add_argument("--repo", required=True)
    parser.add_argument("--timeout", type=int, default=2400)
    parser.add_argument("--interval", type=int, default=30)
    parser.add_argument("--list-only", action="store_true")
    args = parser.parse_args(argv)
    required = required_workflows(load_workflows(), changed_paths(args.base, args.head))
    print("Required workflows for this PR:", ", ".join(required) or "(none)")
    if args.list_only or not required:
        return 0
    ok, states = wait(args.repo, args.head, required, args.timeout, args.interval)
    for workflow, (state, detail) in sorted(states.items()):
        print(f"{state:8} {workflow} {detail}".rstrip())
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
