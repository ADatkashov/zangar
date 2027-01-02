#!/usr/bin/env python3
"""Run gitleaks over exactly the scope of the current CI event, failing closed.

pr     the commits the change introduces (base..head) plus the tree at head
main   the whole history reachable from the commit, plus its tree
audit  every fetched ref, plus the tree at head

A finding on an unrelated branch therefore cannot block a pull request, while the audit still covers it.
gitleaks exits 0 when `git log` fails, so the range is verified first and any scan error is a failure.
Merge commits are diffed against the automatic merge, so a secret typed into a conflict resolution is seen.
Works with any CI: pass --mode/--base/--head explicitly (GitLab: CI_MERGE_REQUEST_DIFF_BASE_SHA, CI_COMMIT_SHA).
"""
import argparse
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

SHA = re.compile(r"[0-9a-f]{40}\Z")
ANSI = re.compile(r"\x1b\[[0-9;]*m")
LEAKS = 42  # distinct from gitleaks' own failure codes
# No rename limit: its stderr warning makes gitleaks abandon the scan.
GIT_CONFIG = {"GIT_CONFIG_COUNT": "2",
              "GIT_CONFIG_KEY_0": "diff.renameLimit", "GIT_CONFIG_VALUE_0": "0",
              "GIT_CONFIG_KEY_1": "merge.renameLimit", "GIT_CONFIG_VALUE_1": "0"}


class ScanError(Exception):
    pass


def git(repo, *args, env=None):
    result = subprocess.run(["git", "-C", str(repo), *args], capture_output=True, text=True,
                            env={**os.environ, **(env or {})})
    if result.returncode:
        raise ScanError(f"git {args[0]} failed: {result.stderr.strip()}")
    return result.stdout.strip()


def commit(repo, sha, name):
    """A full SHA of a commit that exists here; anything else cannot define a range."""
    if not sha or not SHA.match(sha) or set(sha) == {"0"}:
        raise ScanError(f"{name} commit is missing or not a full SHA: {sha!r}")
    git(repo, "cat-file", "-e", f"{sha}^{{commit}}")
    return sha


def log_opts(repo, mode, base, head):
    if git(repo, "rev-parse", "--is-shallow-repository") != "false":
        raise ScanError("shallow clone: fetch the full history (fetch-depth: 0 / GIT_DEPTH: 0)")
    options = "--full-history --diff-merges=remerge"
    if mode == "audit":
        return f"{options} --all"
    head = commit(repo, head, "head")
    if mode == "main":
        return f"{options} {head}"
    base = commit(repo, base, "base")
    git(repo, "merge-base", base, head)  # unrelated histories mean the range is wrong
    return f"{options} {base}..{head}"


def materialize(repo, head, target):
    """The exact files of `head`; unlike `git archive` this cannot be narrowed by export-ignore."""
    env = {"GIT_INDEX_FILE": str(target.parent / "index")}
    git(repo, "read-tree", head, env=env)
    git(repo, "checkout-index", "--all", "--force", f"--prefix={target}/", env=env)
    # Drop binaries (git's own NUL heuristic): the history scan never reads them, and scanning images takes minutes.
    for path in target.rglob("*"):
        if path.is_file() and not path.is_symlink():
            with path.open("rb") as stream:
                binary = b"\0" in stream.read(8000)
            if binary:
                path.unlink()


def run_gitleaks(binary, cwd, report, args):
    command = [binary, "detect", "--source", ".", "--redact", "--no-banner", "--no-color",
               "--exit-code", str(LEAKS), "--report-format", "json", "--report-path", str(report), *args]
    result = subprocess.run(command, cwd=cwd, capture_output=True, text=True, env={**os.environ, **GIT_CONFIG})
    output = ANSI.sub("", result.stdout + result.stderr)
    print(output, end="", flush=True)
    if re.search(r"\bERR\b|\bFTL\b|failed to scan", output) or result.returncode not in (0, LEAKS):
        raise ScanError(f"gitleaks did not complete the scan (exit {result.returncode})")
    findings = json.loads(report.read_text() or "[]") or []
    if bool(findings) != (result.returncode == LEAKS):
        raise ScanError("gitleaks exit code and report disagree")
    return findings


def scan(repo, binary, mode, base=None, head=None):
    repo = Path(repo).resolve()
    binary = str(Path(binary).resolve()) if os.sep in binary else binary
    head = head or git(repo, "rev-parse", "HEAD")
    options = log_opts(repo, mode, base, head)
    config = repo / ".gitleaks.toml"
    extra = ["--config", str(config)] if config.is_file() else []
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        history = run_gitleaks(binary, repo, tmp / "history.json", [f"--log-opts={options}", *extra])
        tree = tmp / "tree"
        tree.mkdir()
        materialize(repo, commit(repo, head, "head"), tree)
        # Scanned from inside the tree so that paths stay repository-relative for the allowlist and .gitleaksignore.
        files = run_gitleaks(binary, tree, tmp / "tree.json", ["--no-git", *extra])
    return history + files


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--mode", required=True, choices=["pr", "main", "audit"])
    parser.add_argument("--base", help="base commit SHA (pr)")
    parser.add_argument("--head", help="head commit SHA (default: HEAD)")
    parser.add_argument("--repo", default=".")
    parser.add_argument("--gitleaks", default="gitleaks")
    args = parser.parse_args(argv)
    try:
        findings = scan(args.repo, args.gitleaks, args.mode, args.base, args.head)
    except (ScanError, OSError, ValueError) as error:
        print(f"::error::secret scan could not run: {error}", file=sys.stderr)
        return 2
    for f in findings:  # never the matched text: CI logs of a public repository are public
        print(f"leak: rule={f['RuleID']} file={f['File']} line={f['StartLine']} commit={f.get('Commit') or '(tree)'}")
    print(f"secret scan ({args.mode}): {len(findings)} finding(s)")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main())
