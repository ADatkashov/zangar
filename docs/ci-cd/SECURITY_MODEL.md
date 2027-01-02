# CI/CD security model

## Secret scanning (`.github/workflows/secret-scan.yml`, check name `gitleaks`)

| Event | Scope |
|---|---|
| pull request | commits in `base..head`, plus the files at `head` |
| push to main | history reachable from the commit, plus its files |
| daily schedule and manual run | every branch, tag and pull request head |

Logic: `scripts/ci/secret_scan.py` (standard library; GitLab passes `--base "$CI_MERGE_REQUEST_DIFF_BASE_SHA"
--head "$CI_COMMIT_SHA"`). It fails closed on a shallow clone, an unknown range or any gitleaks error: gitleaks itself
exits 0 when `git log` fails. Merge commits are compared with the automatic merge, so a secret typed into a conflict
resolution is found. Binary files are not read. Planted-secret tests run in the same job before the scan.

Before 2026-12-29 every pull request scanned all fetched branches with its own allowlist, so one finding on one branch
blocked unrelated pull requests. Such a finding now blocks its own pull request and the daily audit. A branch without a
pull request is checked by the audit, not by someone else's pull request: treat a red audit as an incident.

On a finding: rotate the credential first, then remove it. A false positive goes to `.gitleaksignore` (one fingerprint,
with a reason) in the pull request that introduces it. A pull request can also change the scanner configuration, so
review changes to `.gitleaks.toml`, `.gitleaksignore` and `gitleaks:allow` comments as security changes.

## Workflow policy (`scripts/ci/workflow_policy.py`)

Runs with the repository tests in the Architecture Gate. SHA-pinned actions, explicit permissions, no workflow-wide
write scope, no outsider or dispatcher text expanded inside scripts, no privileged checkout of a change, no repository
secrets in jobs that run pull request code, a timeout on every job, no `continue-on-error` in pull request workflows.
Temporary exceptions are listed in `KNOWN` with a reason; delete an entry once its violation is fixed.

## Release artifacts (`scripts/ci/artifacts.py`)

`create` writes `release-manifest.json` (component, version, environment, commit, build time, run id, size and SHA-256
per file) and refuses a commit other than the checked out one. `verify` refuses changed or missing files, unexpected
commit, component or environment, and manifests from different commits. The manifest is not a signature.

```sh
python3 scripts/ci/artifacts.py create --component client --version "$VERSION" --environment dev \
  -o out/release-manifest.json out/app-release.apk
python3 scripts/ci/artifacts.py verify out/release-manifest.json --commit "$EXPECTED_SHA" --environment dev --exact
```

The workflows do not call it yet.

## Images

`*-image.yml`: pull requests build and scan without publish rights; main and release tags publish by digest with SBOM,
BuildKit provenance, keyless cosign signature and GitHub attestation. `id-token: write` exists only in the publish job.

Open gaps (not fixed):

- The scanned image is a separate build from the published one.
- Trivy is referenced by mutable tag, and only fixable CRITICAL findings block images.
- Signature verification in the image workflows accepts any ref of the image workflow; attestation and SBOM are not verified.
- The secret-like environment check passes if `docker run` itself fails.
- Java services use `eclipse-temurin` base images without a digest.
- Deployment credentials (Render, Neon, Terraform Cloud) are long-lived repository or environment secrets.
