#!/usr/bin/env python3
"""Read-only report on every open PR, and release readiness. Never merges, pushes or comments.

  python3 scripts/ci/pr_status.py --repo OWNER/REPO [--json] [--require-release-ready] [--no-fetch]

Needs `gh` (REST only; GET requests only) and git >= 2.38 (`merge-tree --write-tree`). The only local writes are
fetched objects and unreferenced simulation commits, which `git gc` removes. Anything that cannot be read is
reported as unknown and counts against readiness (fail closed). Procedure: docs/ci-cd/PR_MANAGEMENT.md.
"""
import argparse
import itertools
import json
import os
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from scripts import required_ci_workflows as required_ci  # noqa: E402
from scripts.ios import green_main  # noqa: E402

APPS = ("client", "business", "pro", "control")
PASSING = {"success", "skipped", "neutral"}
RULESET = Path(__file__).resolve().parents[2] / ".github/rulesets/main.json"
# Every workstream appends to these; a conflict only here is a text merge, not a design conflict.
HANDOFF_FILES = {"NEXT_TASK.md"}


class Unknown(Exception):
    """GitHub could not answer; never treat this as good news."""


def gh_get(path, key=None):
    """GET one REST path, all pages. `key` selects the list inside an object response."""
    cmd = ["gh", "api", "-X", "GET", path, "--paginate", "--slurp"]
    done = subprocess.run(cmd, capture_output=True, text=True)
    if done.returncode:
        raise Unknown(f"{path}: {(done.stderr or done.stdout).strip()[:200]}")
    pages = json.loads(done.stdout or "[]")
    if key:
        return [item for page in pages for item in page.get(key, [])]
    if pages and isinstance(pages[0], list):
        return [item for page in pages for item in page]
    return pages[0] if pages else []


class Git:
    def __init__(self, directory="."):
        self.directory = str(directory)

    def run(self, *args, check=True, env=None):
        done = subprocess.run(["git", "-C", self.directory, *args], capture_output=True, text=True, env=env)
        if check and done.returncode:
            raise Unknown(f"git {' '.join(args)}: {done.stderr.strip()[:200]}")
        return done

    def merge(self, base, head):
        """-> (tree, conflicted files). Touches neither the index nor the work tree."""
        done = self.run("merge-tree", "--write-tree", "--name-only", "--no-messages", base, head, check=False)
        if done.returncode not in (0, 1):
            raise Unknown(f"git merge-tree {base} {head}: {done.stderr.strip()[:200]}")
        lines = done.stdout.splitlines()
        return lines[0], sorted(set(filter(None, lines[1:])))

    def squash(self, base, tree):
        """An unreferenced commit standing for main after a squash merge."""
        env = {**os.environ, "GIT_AUTHOR_NAME": "simulation", "GIT_AUTHOR_EMAIL": "simulation@invalid",
               "GIT_COMMITTER_NAME": "simulation", "GIT_COMMITTER_EMAIL": "simulation@invalid"}
        return self.run("commit-tree", tree, "-p", base, "-m", "merge simulation", env=env).stdout.strip()

    def behind(self, head, main):
        return int(self.run("rev-list", "--count", f"{head}..{main}").stdout)

    def files(self, main, head):
        out = self.run("diff", "--name-only", "--no-renames", "-z", f"{main}...{head}").stdout
        return sorted(filter(None, out.split("\0")))

    def contains(self, head, other):
        return self.run("merge-base", "--is-ancestor", other, head, check=False).returncode == 0

    def fetch(self, numbers):
        self.run("fetch", "--quiet", "--no-tags", "origin", "main", *[f"pull/{n}/head" for n in numbers])


def latest_checks(runs):
    """One result per (check suite, name): a re-run replaces the earlier attempt, other workflows do not."""
    latest = {}
    for run in runs:
        key = ((run.get("check_suite") or {}).get("id"), run["name"])
        if key not in latest or run["id"] > latest[key]["id"]:
            latest[key] = run
    return list(latest.values())


def judge_checks(runs, head_sha, required):
    runs = latest_checks(runs)
    current = [r for r in runs if r["head_sha"] == head_sha]
    names = {r["name"] for r in current}
    return {
        "stale": sorted({r["name"] for r in runs if r["head_sha"] != head_sha}),
        "failing": sorted({r["name"] for r in current if r["status"] == "completed" and r["conclusion"] not in PASSING}),
        "pending": sorted({r["name"] for r in current if r["status"] != "completed"}),
        "missing_required": sorted(set(required) - names),
    }


def with_statuses(runs, statuses, sha):
    """Commit statuses count like checks, and replace a check run of the same name (`ci-gate` moved from a job to
    a status). The API lists statuses newest first."""
    newest = {}
    for status in statuses:
        newest.setdefault(status["context"], status)
    converted = [{"name": name, "head_sha": sha, "id": s["id"], "check_suite": {"id": "status"},
                  "status": "queued" if s["state"] == "pending" else "completed",
                  "conclusion": None if s["state"] == "pending" else s["state"]} for name, s in newest.items()]
    return [r for r in runs if r["name"] not in newest] + converted


def required_checks(path=RULESET):
    try:
        rules = json.loads(Path(path).read_text())["rules"]
        found = [c["context"] for r in rules if r["type"] == "required_status_checks"
                 for c in r["parameters"]["required_status_checks"]]
    except (OSError, KeyError, ValueError) as error:
        raise Unknown(f"cannot read required checks from {path}: {error}") from error
    if not found:
        raise Unknown(f"{path} declares no required checks")
    return found


def dependencies(git, prs):
    """{number: [numbers that must merge first]}: stacked base branch, or a head that contains another head."""
    found = {}
    for pr in prs:
        found[pr["number"]] = sorted(
            other["number"] for other in prs if other is not pr and
            (pr["base"]["ref"] == other["head"]["ref"] or git.contains(pr["head"]["sha"], other["head"]["sha"])))
    return found


def pairwise(git, main, entries):
    """Shared files and textual conflicts between every pair, each as if the first had squash-merged."""
    pairs = []
    for a, b in itertools.combinations(entries, 2):
        shared = sorted(set(a["files"]) & set(b["files"]))
        conflicts = []
        if not a["conflicts"] and not b["conflicts"]:
            tree, _ = git.merge(main, a["head"])
            _, conflicts = git.merge(git.squash(main, tree), b["head"])
        if shared or conflicts:
            pairs.append({"prs": [a["number"], b["number"]], "files": shared, "conflicts": conflicts})
    return pairs


def merge_order(git, main, entries, pairs):
    """Greedy simulation. Ready PRs first, then those colliding with fewest others, then smallest. A PR whose only
    conflicts are handoff files is placed after the clean ones and marked. Returns (order, blocked, notes)."""
    collisions = {e["number"]: sum(bool(set(p["conflicts"]) - HANDOFF_FILES)
                                   for p in pairs if e["number"] in p["prs"]) for e in entries}
    waiting = sorted(entries, key=lambda e: (e["draft"], not e["ready"], collisions[e["number"]],
                                             len(e["files"]), e["number"]))
    order, merged, tip, notes = [], set(), main, {}
    while waiting:
        for allowed, entry in itertools.product((set(), HANDOFF_FILES), waiting):
            if set(entry["depends_on"]) - merged:
                continue
            tree, conflicts = git.merge(tip, entry["head"])
            if set(conflicts) - allowed:
                continue
            if conflicts:
                notes[entry["number"]] = f"update from main and resolve {', '.join(conflicts)} first"
            tip = git.squash(tip, tree)
            order.append(entry["number"])
            merged.add(entry["number"])
            waiting.remove(entry)
            break
        else:
            break
    blocked = {}
    for entry in waiting:
        unmet = sorted(set(entry["depends_on"]) - merged)
        conflicts = git.merge(tip, entry["head"])[1]
        blocked[entry["number"]] = (f"waits for {unmet}" if unmet else
                                    f"needs conflict resolution: {', '.join(conflicts[:5])}")
    return order, blocked, notes


def pr_entry(git, get, repo, pr, main, required):
    number, head = pr["number"], pr["head"]["sha"]
    entry = {"number": number, "title": pr["title"], "draft": pr["draft"], "head": head, "errors": [],
             "fork": (pr["head"].get("repo") or {}).get("full_name") != repo,
             "behind": git.behind(head, main), "files": git.files(main, head),
             "conflicts": git.merge(main, head)[1], "unresolved_threads": None,
             "stale": [], "failing": [], "pending": [], "missing_required": list(required)}
    try:
        runs = get(f"repos/{repo}/commits/{head}/check-runs?per_page=100", "check_runs")
        statuses = get(f"repos/{repo}/commits/{head}/statuses?per_page=100")
        entry.update(judge_checks(with_statuses(runs, statuses, head), head, required))
    except Unknown as error:
        entry["errors"].append(str(error))
    try:
        threads = get(f"repos/{repo}/pulls/{number}/ccr/review_threads")
        entry["unresolved_threads"] = sorted({t["path"] for t in threads if not t["resolved"]})
        entry["unresolved_count"] = sum(not t["resolved"] for t in threads)
    except Unknown as error:
        entry["errors"].append(str(error))
    entry["ready"] = not any(entry.get(key) for key in (
        "draft", "fork", "conflicts", "behind", "errors", "stale", "failing", "pending", "missing_required",
        "unresolved_count"))
    return entry


def merge_queue(get, repo):
    """GitHub offers merge queues only to organization-owned repositories (public, or private on Enterprise Cloud)."""
    info = get(f"repos/{repo}")
    owner = info["owner"]["type"]
    if owner != "Organization":
        return {"available": False, "reason": f"owner type is {owner}; merge queue needs an organization-owned repository"}
    if info["private"]:
        return {"available": None, "reason": "private organization repository: available only on Enterprise Cloud"}
    return {"available": True, "reason": "public organization repository"}


def enforced_checks(get, repo):
    rules = get(f"repos/{repo}/rules/branches/main")
    return sorted(c["context"] for r in rules if r["type"] == "required_status_checks"
                  for c in r["parameters"]["required_status_checks"])


def main_is_green(get, repo, sha, workflows):
    """green_main's judgement of one commit, evaluated once. architecture and secret scan must have run; every
    other push workflow must have succeeded if it ran."""
    required = ["architecture.yml", "secret-scan.yml"]
    optional = []
    for name, workflow in sorted(workflows.items()):
        on = workflow.get(True, workflow.get("on"))
        if name not in required and isinstance(on, dict) and "push" in on:
            optional.append(name)

    def fetch(_repo, workflow, at=None):
        return get(f"repos/{repo}/actions/workflows/{workflow}/runs?event=push&branch=main&per_page=30"
                   f"&head_sha={at}", "workflow_runs")

    ok, states = green_main.wait(repo, sha, required, optional, [], timeout=0, grace=0, fetch=fetch)
    return ok, {name: state for name, state in states.items() if state != "success"}


def apks_at(get, repo, sha):
    """The owner's rule: each app's DEV APK is built from exactly this main commit."""
    result = {}
    for app in APPS:
        runs = get(f"repos/{repo}/actions/workflows/{app}-app.yml/runs?branch=main&head_sha={sha}&per_page=30",
                   "workflow_runs")
        runs = [r for r in runs if r["head_sha"] == sha and r["event"] in ("push", "workflow_dispatch")]
        good = [r for r in runs if r["status"] == "completed" and r["conclusion"] == "success"]
        if not good:
            result[app] = f"no successful run at this commit ({green_main.state(runs)})"
            continue
        run = max(good, key=lambda r: r["run_number"])
        name = f"zangar-{app}-dev-apk"
        artifacts = get(f"repos/{repo}/actions/runs/{run['id']}/artifacts?per_page=100", "artifacts")
        usable = any(a["name"] == name and not a["expired"] for a in artifacts)
        result[app] = f"ok run {run['id']}" if usable else f"run {run['id']} has no unexpired {name}"
    return result


def readiness(get, repo, sha, open_count, workflows):
    report = {"sha": sha, "open_prs": open_count, "blockers": []}
    if open_count:
        report["blockers"].append(f"{open_count} open PR(s)")
    try:
        green, report["not_green"] = main_is_green(get, repo, sha, workflows)
        if not green:
            report["blockers"].append("main is not green at this commit")
    except Unknown as error:
        report["blockers"].append(f"main status unknown: {error}")
    try:
        report["apks"] = apks_at(get, repo, sha)
        missing = [app for app, state in report["apks"].items() if not state.startswith("ok ")]
        if missing:
            report["blockers"].append(f"APKs not built from this commit: {', '.join(missing)}")
    except Unknown as error:
        report["blockers"].append(f"APKs unknown: {error}")
    report["ready"] = not report["blockers"]
    return report


def collect(repo, git, get=gh_get, fetch=True, workflows=None):
    prs = get(f"repos/{repo}/pulls?state=open&per_page=100")
    if fetch:
        git.fetch([p["number"] for p in prs])
    main = get(f"repos/{repo}/commits/main")["sha"]
    required = required_checks()
    entries = [pr_entry(git, get, repo, pr, main, required) for pr in sorted(prs, key=lambda p: p["number"])]
    depends = dependencies(git, prs)
    for entry in entries:
        entry["depends_on"] = depends[entry["number"]]
    pairs = pairwise(git, main, entries)
    order, blocked, notes = merge_order(git, main, entries, pairs)
    report = {"repo": repo, "main": main, "required_checks": required, "prs": entries, "pairs": pairs,
              "merge_order": order, "blocked": blocked, "merge_notes": notes,
              "release": readiness(get, repo, main, len(prs),
                                   required_ci.load_workflows() if workflows is None else workflows)}
    for key, probe in (("merge_queue", merge_queue), ("enforced_checks", enforced_checks)):
        try:
            report[key] = probe(get, repo)
        except Unknown as error:
            report[key] = {"available": None, "reason": str(error)} if key == "merge_queue" else None
    return report


def render(report):
    out = [f"# PR status: {report['repo']} (main {report['main'][:8]})", ""]
    queue = report["merge_queue"]
    state = {True: "available", False: "not available", None: "unknown"}[queue["available"]]
    out.append(f"Merge queue: {state} ({queue['reason']}).")
    enforced = report["enforced_checks"]
    if enforced is None:
        out.append("Branch rules on main: unknown.")
    else:
        unenforced = sorted(set(report["required_checks"]) - set(enforced))
        if unenforced:
            out.append(f"WARNING: GitHub does not enforce these required checks on main: {', '.join(unenforced)}. "
                       "Only the merge procedure protects main.")
    for pr in report["prs"]:
        flags = [f"behind main by {pr['behind']}"] if pr["behind"] else ["up to date"]
        flags += ["draft"] if pr["draft"] else []
        flags += ["FORK (never run on self-hosted runners)"] if pr["fork"] else []
        out += ["", f"## #{pr['number']} {pr['title']}",
                f"head {pr['head'][:8]}; {'; '.join(flags)}; {len(pr['files'])} files; "
                f"{'READY' if pr['ready'] else 'not ready'}"]
        for key, label in (("conflicts", "conflicts with main"), ("failing", "failing"), ("pending", "pending"),
                           ("missing_required", "required check missing on head"), ("stale", "checks from another SHA"),
                           ("errors", "unknown")):
            if pr[key]:
                out.append(f"- {label}: {', '.join(pr[key][:8])}{' ...' if len(pr[key]) > 8 else ''}")
        if pr["unresolved_threads"]:
            out.append(f"- {pr['unresolved_count']} unresolved review thread(s): {', '.join(pr['unresolved_threads'])}")
        if pr["depends_on"]:
            out.append(f"- depends on: {pr['depends_on']}")
    out += ["", "## Pairwise overlaps"]
    for pair in report["pairs"]:
        a, b = pair["prs"]
        text = f"- #{a} / #{b}: {len(pair['files'])} shared file(s)"
        if pair["conflicts"]:
            text += f"; CONFLICT: {', '.join(pair['conflicts'][:6])}{' ...' if len(pair['conflicts']) > 6 else ''}"
        out.append(text)
    out += ["" if report["pairs"] else "none", "## Suggested merge order (simulated squash merges)",
            " -> ".join(f"#{n}" for n in report["merge_order"]) or "none"]
    out += [f"- #{n}: {reason}" for n, reason in sorted([*report["merge_notes"].items(), *report["blocked"].items()])]
    release = report["release"]
    out += ["", "## Release readiness (APK rule)", f"{'READY' if release['ready'] else 'NOT READY'} at {release['sha']}"]
    out += [f"- {b}" for b in release["blockers"]]
    out += [f"- {name}: {state}" for name, state in release.get("not_green", {}).items()]
    out += [f"- apk {app}: {state}" for app, state in release.get("apks", {}).items()]
    return "\n".join(out) + "\n"


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--repo", default=os.environ.get("GITHUB_REPOSITORY"), required=False)
    parser.add_argument("--json", action="store_true")
    parser.add_argument("--no-fetch", action="store_true", help="PR heads are already in the local object store")
    parser.add_argument("--require-release-ready", action="store_true", help="exit 1 unless a release is allowed")
    args = parser.parse_args(argv)
    if not args.repo:
        parser.error("--repo is required")
    try:
        report = collect(args.repo, Git(), fetch=not args.no_fetch)
    except Unknown as error:
        print(f"::error::{error}", file=sys.stderr)
        return 2
    print(json.dumps(report, indent=2) if args.json else render(report), end="")
    return 1 if args.require_release_ready and not report["release"]["ready"] else 0


if __name__ == "__main__":
    sys.exit(main())
