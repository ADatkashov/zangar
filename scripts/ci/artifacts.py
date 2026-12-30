#!/usr/bin/env python3
"""Release manifest: what was built, from which commit and run, and the SHA-256 of every file.

  artifacts.py create --component client --version 1.4.0 --environment dev -o out/release-manifest.json out/app.apk
  artifacts.py verify out/release-manifest.json --commit "$SHA" --environment dev

`create` labels files only with the commit that is actually checked out. `verify` refuses a changed, missing or
truncated file, a manifest for another commit/component/environment, and a set of manifests built from different
commits. A manifest proves consistency, not authorship: sign or attest it where authorship matters.
Standard library only; commit and run id come from GitHub (GITHUB_*) or GitLab (CI_*) variables.
"""
import argparse
import datetime
import hashlib
import json
import os
import re
import subprocess
import sys
from pathlib import Path, PurePosixPath

SCHEMA = 1
ENVIRONMENTS = ("dev", "stage", "prod")
SHA = re.compile(r"[0-9a-f]{40}\Z")
NAME = re.compile(r"[A-Za-z0-9][A-Za-z0-9._+-]*\Z")
FIELDS = ("schema", "component", "version", "environment", "commit", "built_at", "run_id", "files")


class ArtifactError(Exception):
    pass


def digest(path):
    hasher = hashlib.sha256()
    with open(path, "rb") as stream:
        for block in iter(lambda: stream.read(1 << 20), b""):
            hasher.update(block)
    return hasher.hexdigest()


def checked_out_commit(directory):
    result = subprocess.run(["git", "-C", str(directory), "rev-parse", "HEAD"], capture_output=True, text=True)
    return result.stdout.strip() if result.returncode == 0 else None


def resolve_commit(explicit, env, source):
    head = checked_out_commit(source)
    commit = explicit or head or env.get("GITHUB_SHA") or env.get("CI_COMMIT_SHA")
    if not commit or not SHA.match(commit):
        raise ArtifactError(f"a full commit SHA is required, got {commit!r}")
    if head and commit != head:
        raise ArtifactError(f"commit {commit} is not the checked out source {head}")
    return commit


def timestamp(env):
    epoch = env.get("SOURCE_DATE_EPOCH")
    moment = (datetime.datetime.fromtimestamp(int(epoch), datetime.timezone.utc) if epoch
              else datetime.datetime.now(datetime.timezone.utc))
    return moment.strftime("%Y-%m-%dT%H:%M:%SZ")


def create(output, files, component, version, environment, commit=None, run_id=None, source=".", env=None):
    env = os.environ if env is None else env
    output = Path(output).resolve()
    run_id = run_id or env.get("GITHUB_RUN_ID") or env.get("CI_PIPELINE_ID")
    for label, value in (("component", component), ("version", version), ("run id", run_id)):
        if not value or not NAME.match(value):
            raise ArtifactError(f"invalid or missing {label}: {value!r}")
    if environment not in ENVIRONMENTS:
        raise ArtifactError(f"environment must be one of {', '.join(ENVIRONMENTS)}")
    entries = {}
    for name in files:
        path = Path(name)
        if path.is_symlink() or not path.is_file() or path.stat().st_size == 0:
            raise ArtifactError(f"not a non-empty regular file: {name}")
        try:
            relative = path.resolve().relative_to(output.parent).as_posix()
        except ValueError:
            raise ArtifactError(f"{name} is outside the manifest directory {output.parent}") from None
        if relative == output.name or relative in entries:
            raise ArtifactError(f"listed twice or is the manifest itself: {name}")
        entries[relative] = {"path": relative, "size": path.stat().st_size, "sha256": digest(path)}
    if not entries:
        raise ArtifactError("no artifact files")
    manifest = {"schema": SCHEMA, "component": component, "version": version, "environment": environment,
                "commit": resolve_commit(commit, env, source), "built_at": timestamp(env), "run_id": run_id,
                "files": [entries[key] for key in sorted(entries)]}
    output.write_text(json.dumps(manifest, indent=2) + "\n")
    return manifest


def load(path):
    try:
        manifest = json.loads(Path(path).read_text())
    except (OSError, ValueError) as error:
        raise ArtifactError(f"{path}: unreadable manifest ({error})") from None
    if not isinstance(manifest, dict) or any(field not in manifest for field in FIELDS) or manifest["schema"] != SCHEMA:
        raise ArtifactError(f"{path}: not a release manifest of schema {SCHEMA}")
    if not SHA.match(str(manifest["commit"])) or not manifest["files"]:
        raise ArtifactError(f"{path}: manifest has no commit SHA or no files")
    return manifest


def verify(paths, commit=None, component=None, environment=None, version=None, exact=False):
    manifests = [(Path(p), load(p)) for p in paths]
    if not manifests:
        raise ArtifactError("no manifests")
    commits = {m["commit"] for _, m in manifests}
    if len(commits) > 1:
        raise ArtifactError(f"mixed commits in one release: {', '.join(sorted(commits))}")
    listed = {p.resolve() for p, _ in manifests}
    for path, manifest in manifests:
        for field, expected in (("commit", commit), ("component", component),
                                ("environment", environment), ("version", version)):
            if expected is not None and manifest[field] != expected:
                raise ArtifactError(f"{path}: {field} is {manifest[field]!r}, expected {expected!r}")
        for entry in manifest["files"]:
            relative = PurePosixPath(str(entry.get("path", "")))
            if relative.is_absolute() or ".." in relative.parts or not relative.parts:
                raise ArtifactError(f"{path}: unsafe file path {entry.get('path')!r}")
            target = path.parent / relative
            if target.is_symlink() or not target.is_file():
                raise ArtifactError(f"{path}: missing file {relative}")
            if target.stat().st_size != entry.get("size") or digest(target) != entry.get("sha256"):
                raise ArtifactError(f"{path}: corrupted or replaced file {relative}")
            listed.add(target.resolve())
    if exact:
        for directory in {p.parent for p, _ in manifests}:
            extra = [str(f) for f in directory.rglob("*") if f.is_file() and f.resolve() not in listed]
            if extra:
                raise ArtifactError(f"files not listed in any manifest: {', '.join(sorted(extra))}")
    return [m for _, m in manifests]


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    make = commands.add_parser("create")
    make.add_argument("files", nargs="+")
    make.add_argument("-o", "--output", default="release-manifest.json")
    make.add_argument("--component", required=True)
    make.add_argument("--version", required=True)
    make.add_argument("--environment", required=True, choices=ENVIRONMENTS)
    make.add_argument("--commit")
    make.add_argument("--run-id")
    make.add_argument("--source", default=".", help="checkout the files were built from")
    check = commands.add_parser("verify")
    check.add_argument("manifests", nargs="+")
    check.add_argument("--commit")
    check.add_argument("--component")
    check.add_argument("--environment", choices=ENVIRONMENTS)
    check.add_argument("--version")
    check.add_argument("--exact", action="store_true", help="refuse files that no manifest lists")
    args = parser.parse_args(argv)
    try:
        if args.command == "create":
            manifest = create(args.output, args.files, args.component, args.version, args.environment,
                              args.commit, args.run_id, args.source)
            print(f"{args.output}: {manifest['component']} {manifest['version']} @ {manifest['commit']}, "
                  f"{len(manifest['files'])} file(s)")
        else:
            manifests = verify(args.manifests, args.commit, args.component, args.environment, args.version, args.exact)
            print(f"verified {len(manifests)} manifest(s) at {manifests[0]['commit']}")
    except (ArtifactError, OSError, ValueError) as error:
        print(f"::error::artifact {args.command} failed: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
