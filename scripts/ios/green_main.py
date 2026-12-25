#!/usr/bin/env python3
"""Publish gate: only a green main may reach TestFlight.

--require  workflows that MUST have a successful push run for --sha
--optional path-filtered workflows: must succeed if they ran for --sha
--latest   app workflows whose newest push run on main must be successful
--app-workflow  the workflow that triggered us; skip (publish=false) if a newer main commit
                already passed it, so an old commit never gets the higher build number
"""
import argparse
import json
import os
import subprocess
import sys
import time


def fetch_runs(repo, workflow, sha=None):
    cmd = ["gh", "api", "-X", "GET", f"repos/{repo}/actions/workflows/{workflow}/runs",
           "-f", "event=push", "-f", "branch=main", "-f", "per_page=30", "--jq", ".workflow_runs"]
    if sha:
        cmd += ["-f", f"head_sha={sha}"]
    out = subprocess.run(cmd, capture_output=True, text=True, check=True).stdout
    return json.loads(out or "[]")


def state(runs):
    if not runs:
        return "missing"
    latest = max(runs, key=lambda r: (r["run_number"], r["run_attempt"]))
    if latest["status"] != "completed":
        return "pending"
    return "success" if latest["conclusion"] == "success" else "failed"


def superseded(runs, sha):
    ours = [r["run_number"] for r in runs if r["head_sha"] == sha]
    if not ours:
        return False
    return any(r["run_number"] > max(ours) and r["head_sha"] != sha
               and r["status"] == "completed" and r["conclusion"] == "success" for r in runs)


def wait(repo, sha, require, optional, latest, timeout=3000, interval=30, grace=180,
         fetch=fetch_runs, sleep=time.sleep, now=time.monotonic):
    start = now()
    while True:
        states = {w: state(fetch(repo, w, sha)) for w in [*require, *optional]}
        states.update({f"latest {w}": state(fetch(repo, w)) for w in latest})
        for name in optional:
            if states[name] == "missing" and now() - start >= grace:
                states[name] = "success"
        if any(s == "failed" for s in states.values()):
            return False, states
        if all(s == "success" for s in states.values()):
            return True, states
        if now() - start >= timeout:
            return False, states
        sleep(interval)


def main(argv=None):
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo", required=True)
    parser.add_argument("--sha", required=True)
    parser.add_argument("--require", nargs="*", default=["architecture.yml", "secret-scan.yml"])
    parser.add_argument("--optional", nargs="*", default=["ios.yml"])
    parser.add_argument("--latest", nargs="*", default=[])
    parser.add_argument("--app-workflow")
    args = parser.parse_args(argv)
    ok, states = wait(args.repo, args.sha, args.require, args.optional, args.latest)
    for name, value in states.items():
        print(f"{value:8} {name}")
    if not ok:
        print("::error::main is not green for this commit; nothing will be published")
        return 1
    publish = True
    if args.app_workflow and superseded(fetch_runs(args.repo, args.app_workflow), args.sha):
        publish = False
        print("::notice::a newer main commit already passed this app workflow; skipping the older one")
    if os.environ.get("GITHUB_OUTPUT"):
        with open(os.environ["GITHUB_OUTPUT"], "a") as out:
            out.write(f"publish={'true' if publish else 'false'}\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
