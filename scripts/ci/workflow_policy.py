#!/usr/bin/env python3
"""Security policy for GitHub workflows and composite actions.

Rules
  pinned        third-party actions and reusable workflows use a commit SHA, docker:// references a digest
  permissions   permissions are declared, never write-all, and no write scope reaches a whole workflow
  injection     text an outsider or dispatcher controls is never expanded by ${{ }} inside a script
  target        no pull_request_target / workflow_run job that checks out the triggering change
  pr-secrets    jobs that run pull request code get no repository secrets
  timeout       every job that occupies a runner has timeout-minutes
  soft-fail     no continue-on-error in a workflow that gates pull requests

Exceptions live in KNOWN with the owner who must remove them; a new violation always fails.
"""
import argparse
import re
import sys
from pathlib import Path

import yaml

# (file, rule, text contained in the message) -> why it is tolerated for now
W = ".github/workflows/"
KNOWN = {
    (W + "ci-gate.yml", "target", "pull_request_target trigger"):
        "by design: checks out the default branch only and reads the change through the API",
    (W + "client-app.yml", "soft-fail", "Regenerate stale goldens (temporary)"): "Android stream: temporary step",
    (W + "home-services.yml", "soft-fail", "Render Free fit measurement"): "informational measurement, not a gate",
    (W + "identity.yml", "timeout", "job gate"): "backend workflow stream: add timeout-minutes",
    (W + "home-services-deploy.yml", "injection", "inputs.schema_compatibility"): "fixed by PR #1035",
    (W + "identity-deploy.yml", "injection", "inputs.schema_compatibility"): "fixed by PR #1035",
    (W + "identity-image-audit.yml", "injection", "inputs.digest"): "fixed by PR #1035",
    (W + "identity-realm-apply.yml", "injection", "inputs.reset_confirm"): "fixed by PR #1035",
}

EXPRESSION = re.compile(r"\$\{\{(.*?)\}\}", re.S)
UNTRUSTED = re.compile(
    r"github\.(?:head_ref|ref_name|event\.(?:inputs|client_payload|issue|comment|review|discussion|head_commit|commits|pages)\b|"
    r"event\.pull_request\.(?:title|body|head\.ref|head\.label|head\.repo)|"
    r"event\.workflow_run\.(?:head_branch|head_commit|display_title))")
SECRET = re.compile(r"secrets(?:\.(?!GITHUB_TOKEN\b)\w+|\[)")
PINNED = re.compile(r"^[\w.-]+/[\w./-]+@[0-9a-f]{40}$")
DIGEST = re.compile(r"^docker://.+@sha256:[0-9a-f]{64}$")
CHANGE_REF = re.compile(r"github\.head_ref|github\.event\.(?:pull_request\.head|workflow_run\.head)")
NOT_ON_PR = re.compile(r"github\.event_name\s*(?:!=\s*'pull_request'|==\s*'(?!pull_request)\w+')")


def triggers(workflow):
    on = workflow.get(True, workflow.get("on")) or {}  # YAML 1.1 parses `on:` as True
    if isinstance(on, str):
        return {on: {}}
    if isinstance(on, list):
        return {name: {} for name in on}
    return {name: value or {} for name, value in on.items()}


def strings(node):
    if isinstance(node, str):
        yield node
    elif isinstance(node, dict):
        for value in node.values():
            yield from strings(value)
    elif isinstance(node, list):
        for value in node:
            yield from strings(value)


def pinned(reference):
    return reference.startswith("./") or bool(DIGEST.match(reference) if reference.startswith("docker://")
                                              else PINNED.match(reference))


def injections(steps, free_inputs):
    names = "|".join(re.escape(name) for name in free_inputs)
    free = re.compile(rf"\binputs\.(?:{names})(?![\w-])") if names else None
    for step in steps:
        for script in (step.get("run"), (step.get("with") or {}).get("script")):
            for expression in EXPRESSION.findall(script) if isinstance(script, str) else []:
                if UNTRUSTED.search(expression) or (free and free.search(expression)):
                    yield expression.strip()


def check_action(document):
    """Composite action: every input is free text chosen by the caller."""
    steps = (document.get("runs") or {}).get("steps") or []
    for step in steps:
        if "uses" in step and not pinned(step["uses"]):
            yield "pinned", step["uses"]
    for expression in injections(steps, list(document.get("inputs") or {})):
        yield "injection", expression


def write_scopes(permissions):
    if isinstance(permissions, dict):
        return sorted(k for k, v in permissions.items() if v == "write")
    return []


def check_workflow(document):
    on = triggers(document)
    jobs = document.get("jobs") or {}
    on_pr = bool({"pull_request", "pull_request_target"} & set(on))
    free = [name for event in ("workflow_dispatch", "workflow_call") if event in on
            for name, spec in ((on[event] or {}).get("inputs") or {}).items()
            if (spec or {}).get("type", "string") == "string"]
    top = document.get("permissions")
    if top == "write-all":
        yield "permissions", "write-all"
    for scope in write_scopes(top):
        yield "permissions", f"workflow-wide {scope}: write; grant it on the job that needs it"
    workflow_env = list(strings(document.get("env")))
    for name, job in jobs.items():
        permissions = job.get("permissions", top)
        if permissions is None:
            yield "permissions", f"job {name} has no explicit permissions"
        elif permissions == "write-all":
            yield "permissions", f"job {name}: write-all"
        if "uses" in job:
            if not pinned(job["uses"]):
                yield "pinned", job["uses"]
        elif "timeout-minutes" not in job:
            yield "timeout", f"job {name}"
        steps = job.get("steps") or []
        for step in steps:
            if "uses" in step and not pinned(step["uses"]):
                yield "pinned", step["uses"]
        for expression in injections(steps, free):
            yield "injection", f"job {name}: {expression}"

        runs_change = on_pr and not NOT_ON_PR.search(str(job.get("if", "")))
        if runs_change:
            if job.get("secrets") == "inherit" or any(
                    SECRET.search(e) for text in [*strings(job), *workflow_env] for e in EXPRESSION.findall(text)):
                yield "pr-secrets", f"job {name}"
            if "pull_request" in on:
                for scope in write_scopes(permissions):
                    if scope != "security-events":
                        yield "pr-secrets", f"job {name} holds {scope}: write while running pull request code"
        if {"pull_request_target", "workflow_run"} & set(on):
            for step in steps:
                if str(step.get("uses", "")).startswith("actions/checkout@") and CHANGE_REF.search(
                        str((step.get("with") or {}).get("ref", "")) + str((step.get("with") or {}).get("repository", ""))):
                    yield "target", f"job {name} checks out the triggering change with privileged context"
        if on_pr:
            if "continue-on-error" in job and job["continue-on-error"] is not False:
                yield "soft-fail", f"job {name}"
            for step in steps:
                if "continue-on-error" in step and step["continue-on-error"] is not False:
                    yield "soft-fail", f"job {name}: {step.get('name') or step.get('id') or step.get('uses') or 'run step'}"
    if "pull_request_target" in on:
        yield "target", "pull_request_target trigger"


def check(root="."):
    """-> (violations, tolerated) as (relative file, rule, message)."""
    root = Path(root)
    violations, tolerated = [], []
    files = [(p, check_workflow) for p in sorted((root / ".github/workflows").glob("*.y*ml"))]
    files += [(p, check_action) for p in sorted((root / ".github/actions").glob("*/action.y*ml"))]
    for path, checker in files:
        relative = path.relative_to(root).as_posix()
        for rule, message in checker(yaml.safe_load(path.read_text()) or {}):
            known = any(relative == f and rule == r and text in message for f, r, text in KNOWN)
            (tolerated if known else violations).append((relative, rule, message))
    return violations, tolerated


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--root", default=".")
    violations, tolerated = check(parser.parse_args(argv).root)
    for file, rule, message in tolerated:
        print(f"::warning file={file}::known {rule} violation: {message}")
    for file, rule, message in violations:
        print(f"::error file={file}::{rule}: {message}")
    print(f"workflow policy: {len(violations)} violation(s), {len(tolerated)} known")
    return 1 if violations else 0


if __name__ == "__main__":
    sys.exit(main())
