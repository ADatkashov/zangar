# ZANGAR-CICD

Permanent identifier of the agent for **ZANGAR CI/CD Reliability & Optimization**, set by the owner on 2026-12-30.
It does not change between stages, sessions, branches or tasks. Temporary subagents use `ZANGAR-CICD-<suffix>`.
Reports, messages to other agents and pull request descriptions start with it.

**Scope:** shared GitHub Actions workflows and required checks, stability and protection of `main`, caches and image
builds, CI recovery and metrics, Dependabot. Applications, services, database, security, marketing and design belong
to their own agents.

**On resume:** read `AGENTS.md`, this file and the "CI/CD platform" entry of `NEXT_TASK.md`, then check `main`, open
pull requests and CI; the state written here can be out of date.

## State on 2026-12-30
- Merged: #1039, #1055, #1071, #1083, #1086, #1087, #1090, #1096, #1099, and Dependabot #1041, #1043, #1044, #1045, #1049.
- Open, own: #1098 (dependency layer cache and baseline comparison), green, waits for a green `main-gate`.
- Open, Dependabot: #1048 (iOS jobs got no runner); #1040, #1042, #1051, #1052, #1053 are superseded by #1099 and
  were still open.
- Owner step: import `.github/rulesets/main.json` ([branch protection](BRANCH_PROTECTION.md)).
- Not done: publish jobs can still fail on Maven Central 429 ([dependency cache](DEPENDENCY_CACHE.md)); the cause of
  the Control emulator crash with Impeller is unknown ([Android](ANDROID_RELIABILITY.md)); a week of metrics for the
  comparison with the baseline.
