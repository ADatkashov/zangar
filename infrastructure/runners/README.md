# Self-hosted runners (templates, nothing provisioned)

Read `docs/ci-cd/RUNNER_ARCHITECTURE.md` before using any file here. In short: this repository is public, so
untrusted (fork or pull request) code never runs on these runners, and no workflow targets them today.

```
export RUNNER_REPOSITORY=OWNER/REPO
umask 077; printf %s "$JIT_CONFIG" > "$HOME/runner.cred"   # just-in-time config, single use
infrastructure/runners/run-ephemeral.sh linux "$HOME/runner.cred"
```
