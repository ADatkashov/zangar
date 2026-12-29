# Runner architecture

## Today

All jobs run on GitHub-hosted runners (`ubuntu-latest`, `macos-26`). Standard hosted runners are free for public
repositories. Nothing in this document is provisioned; any machine or cluster is a paid resource that needs the
owner's approval, and cloud infrastructure must be Terraform-managed (architecture/standards/infrastructure-standard.md).

## Trust boundary

This repository is public. **Code from forks or pull requests never runs on a self-hosted runner.**

| Code | Where it may run |
|---|---|
| Pull requests (any author, forks included) | GitHub-hosted only |
| Push, manual and scheduled runs of `main` | Hosted; self-hosted if it is ever introduced |
| Signing, publishing, deploying | Hosted today; if self-hosted, separate runners from ordinary builds |

Controls, in order of strength:

1. No workflow uses a self-hosted label; `tests/test_ci_runners.py` fails a change that introduces one. Changing
   that test is a security review point.
2. Repository settings (owner): require approval for workflows from all outside collaborators. A fork PR can edit
   workflow files, including `runs-on`, so registering any runner on a public repository exposes it to such a PR
   once approved. Prefer registering runners to a private repository or an organization runner group restricted to
   selected workflows on `main`.
3. `infrastructure/runners/job-started.sh` fails every job that is not push, dispatch or schedule of this
   repository's `main`. Defence in depth, not permission to relax 1 and 2.

## Linux and Android image (`infrastructure/runners/`)

- Pinned Ubuntu 24.04 digest, runner tarball and Android command-line tools verified by SHA-256.
- One job per container: `--ephemeral` or a just-in-time config; `run-ephemeral.sh` uses `run --rm`, so the
  container and its anonymous work volume are destroyed. Nothing persists between jobs, caches included.
- Non-root, all capabilities dropped, `no-new-privileges`, read-only root filesystem, no Docker socket, no host
  mounts, no published ports, CPU, memory and process limits, health check on the runner process.
- Credential: a mounted file, never an image layer, compose file or environment variable. Prefer a just-in-time
  config (`POST /repos/{owner}/{repo}/actions/runners/generate-jitconfig`, field `encoded_jit_config`): it serves
  one job. A registration token expires after one hour but can register more runners within it. Jobs run as the
  same user as the runner and can read the credential, one more reason only trusted code runs here. The script
  deletes the file afterwards. Keep any long-lived token that mints these off the runner host.
- `--disableupdate` (token mode) and pinning mean GitHub eventually refuses an old runner: bump the version and
  checksums with Dependabot-like regularity (at least monthly).

What does **not** work on this image, by design:

- `sudo` steps (the KVM udev step of the emulator jobs, ad hoc `apt-get`): adapt the workflow before moving it.
- Docker: Testcontainers tests, image builds and container smoke tests. Keep them hosted, or give them a separate
  disposable VM with rootless Docker. Never mount the host socket.
- Android emulator: add `compose.kvm.yaml` on a bare-metal or nested-virtualization Linux host with `/dev/kvm`.
  Without KVM, x86_64 emulators are unusably slow.
- Outbound network is not filtered by these files; restrict egress on the host network.

## macOS

No containers for Xcode. Use one disposable VM per job (Apple Virtualization framework, for example Tart) from a
golden image with pinned Xcode, registered ephemeral; Apple's licence limits VMs to two per physical Mac. A
persistent Mac is acceptable only for trusted `main` jobs with a fresh user or cleaned workspace and a temporary
keychain per job. Signing keys never live in the image. Requires owned or rented Macs (paid).

## Kubernetes

For more than a few concurrent jobs: actions-runner-controller with ephemeral runner scale sets (one pod per job),
the same image, non-root security context, no privileged pods, no hostPath, requests and limits, a network policy
for egress, and the registration secret only in the controller's namespace. KVM needs dedicated nodes with a
device plugin. Keep signing runners in a separate scale set and namespace.

## GitLab Runner

Same tiers: shared, untagged, unprotected runners for merge requests; a protected, tagged runner for protected
branches that alone sees protected variables. Docker or Kubernetes executor with `privileged = false`
(`infrastructure/gitlab/runner-config.example.toml`). Forked merge requests must not run in the parent project.

## Verified

2026-12-29, locally: both image targets build; runner 2.339.1 starts from the compose file as uid 1001 with a
read-only root and zero capabilities; a 0600 credential is delivered and then deleted; the hook refuses a pull
request ref. Not verified: registration against GitHub, a real job, the emulator with KVM, arm64.
