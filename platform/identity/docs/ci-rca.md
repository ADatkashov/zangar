# CI/CD root cause analysis, 2026-12-02 ("workflows stopped after 17:15")

## Verdict (proven, not assumed)
The apparent loss of automatic workflows was caused by a **GitHub-side incident**, not by this repository, the token, branch rules or the workflows:
- githubstatus.com incident `121bhnw0ptrb`, created 2026-12-02 16:26 UTC, impact critical: "Webhooks and Actions", Actions `major_outage`; updates: 17:02 "Some Actions workflow runs may be delayed or fail to start", 17:38 fix deploying, 18:13 "adding capacity ... background work temporarily paused", 18:23 cascading failure mitigated, 18:48 "webhook deliveries recovered ... some workflow runs may be delayed". Still open at the time of writing.
- Timeline of this repo (Actions API, `created_at`): automatic `push`/`pull_request` runs worked at 12:08-12:10 (PR #13), 17:09:39 (push for #14 merge), 17:49, 17:59, 18:06, 18:09, 18:10, 18:13, 18:24 and PR runs at 18:12-18:25. PRs #14, #15, #16 (opened 17:08-17:26, during the worst period) received **no** `pull_request` run at all; #17-#22 received them partially and late (e.g. a run for #17 created 12 minutes after the PR). `workflow_dispatch` (a different internal path) kept working throughout.
- Earlier statement "GitHub does not start any push/pull_request workflow" was an over-generalisation of the same symptom; the table above corrects it.

## Correction after recovery (19:12-19:50 UTC)
Events were **delayed, not lost**: the push for the #23 merge (18:45) created its runs at 19:04:14, the #24 merge (18:46) at 19:05:04; the PR #25 runs for a head pushed ~19:09 were created at 19:13:34, within a minute of GitHub's 19:12:37 "mitigated" update; the merge commit `2298e45` (19:21) got its push runs at 19:28:13. During the incident the Actions API filters `head_sha=`/`branch=` also returned empty lists, which made some of my earlier "no runs" checks wrong; unfiltered listings were correct.

## Proof that automatic CI works (after recovery)
| Event | Evidence |
|---|---|
| `pull_request` | PR #25 head `059d29f`: Secret Scan 46949028585, Architecture Gate 46949028632, Identity 46949028583, Identity Extended 46949028819, Identity Image 46949028820 - all success. PR #26 head `c3425e6`: 46955329076, 46955328947, 46955328831, 46955328860, 46955329014 - all success |
| `push` / merge to `main` | merge `2298e45`: Identity 46952219251, Secret Scan 46952219158, Architecture Gate 46952219132 success; Identity Image 46952219095 attempt 1 failed (Maven Central 429), attempt 2 success incl. sign/attest/verify |
| `workflow_dispatch` | kept for special checks (Terraform plan/apply, DB provision, secrets) |

## CI speed (P1)
Measured on run 46941853724 (old, serial): 10.7 min wall; one job of 10.6 min (stack 113 s, security 45 s, OTP 66 s, ops 115 s, Spring resource server 127 s, E2E 49 s, Trivy 33 s). The reported "25+ minutes" was queueing during the incident plus polling latency, not job time.
After the change (PR gate = `Identity` workflow, jobs in parallel): run 46949028583 6.0 min (cold cache), 46955328831 **4.9 min**; stack start 168 s -> 107 s with the Docker layer + Gradle caches. Long checks moved to `Identity Extended` (nightly 02:41 UTC, manual, and on PRs only when theme/E2E/ops/Dockerfile/compose/resource-server files change): 4-8 min in parallel. Blocking security regression tests stay in the PR gate (Keycloak security suite, phone OTP + SMS limits + metrics, DB role privileges, JWT contract, SDK real-Keycloak, Trivy image scan, SPI unit tests, policy/promtool/config scan).
Not yet done: SPI unit tests run twice (policy job and inside the image build); prebuilt-jar path for CI stacks; pinned Gradle dependency verification.

## Hypotheses checked
| Hypothesis | Evidence | Result |
|---|---|---|
| `GITHUB_TOKEN` cannot trigger workflows | 44 automatic runs (16 `pull_request`, 28 `push`) have `actor` and `triggering_actor` = the user account, i.e. events come from the user/app token, not `GITHUB_TOKEN` | Rejected |
| `[skip ci]` in commits | `git log` scan of the last 60 commits | None |
| Trigger/path/branch filters | `architecture`, `secret-scan`, `terraform` (PR) have no path filter and did run for most PRs; Identity is path-filtered by design (`platform/identity/**` etc.) | Not the cause (but see defect 1) |
| Approval-required runs | No run has status `action_required` | Rejected |
| Actions disabled / permissions | Actions permissions endpoint is blocked by the agent proxy (403); runs exist, so Actions is enabled | Unverifiable, not needed |
| Branch protection / required gate | `GET branches/main`: `protected=false`; `GET rulesets`: `[]` | **Finding: `main` is unprotected; no Required CI Gate exists in GitHub** |

## Real defects found in this repository (fixed in the same PR)
1. `identity.yml` used `cancel-in-progress: true` for every event, so consecutive merges **cancelled each other's runs on `main`** (6 cancelled push runs observed). Now only `pull_request` runs are cancelled.
2. Process: PRs #14, #23 and #24 were merged seconds after creation (docs-only or after a manual dispatch run of the exact head SHA). During an incident that is the correct fallback, but it is not a substitute for PR checks; with `main` unprotected nothing stopped it. Rule from now on: merge only when the automatic `pull_request` run on the head SHA is green; if GitHub is degraded, wait or use dispatch of the exact head SHA and record it.
3. No stable required check name existed for Identity: added the `Identity Gate` aggregate job.

## Token model (if a GitHub App is wanted later)
Current: user-attributed token (works, triggers workflows). If a bot identity is required, use a GitHub App with repository permissions Contents: write, Pull requests: write, Actions: read/write (dispatch only), Checks: read, Metadata: read; short-lived installation tokens minted per session; no Administration, no Secrets, no Workflows permission. Events from an App installation token DO trigger workflows (unlike `GITHUB_TOKEN`).

## Protection to apply after verification
`.github/rulesets/main.json` (block deletion/force-push, require a PR and the universal checks `foundation-gate`, `registry`, `impact`, `gitleaks` - names confirmed from PR #26 check runs). NOT applied: `AGENTS.md` records the owner's authorization for direct pushes to `main`, which a pull-request rule would remove; this is the owner's call. Apply with `gh api -X POST repos/ADatkashov/zangar/rulesets --input .github/rulesets/main.json` (needs admin; `Identity Gate` is path-filtered, so it is deliberately not a required context yet). CodeRabbit's check is `skipped` on these PRs, which is not a review.
