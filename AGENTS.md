# ZANGAR Agent Instructions

## Owner authorization
On 2026-12-01 the project owner explicitly authorized autonomous development, commits and pushes directly to main without requesting approval for each routine development step. This applies to ZANGAR only and remains in effect until revoked. Agents must respect their actual permissions and platform approval requirements; never bypass branch protection. Do not modify or migrate KUNDE.

## Merge authorization
On 2026-12-07 the project owner authorized agents to merge their own pull requests (squash) once required CI is green on the current head, there are no conflicts and no unresolved review findings. Does not cover branch protection bypass, owner-gated infrastructure, PROD or paid resources.

## Execution
Read CONSTITUTION.md and NEXT_TASK.md before work. Keep changes scoped, run relevant tests and security checks, report actual results and blockers. Never claim unrun checks passed. Do not commit secrets, production credentials or personal data. Do not perform destructive production operations or incur new paid commitments without separate authorization. Use small reversible commits. Stop on unresolved security or data integrity risks. Update NEXT_TASK.md with verified progress. Independent service releases must not redeploy unrelated services. Product AI is out of initial scope.

## Mandatory session bootstrap and handoff
Before any implementation, read AGENTS.md, CONSTITUTION.md, MASTER_STRATEGY.md, ROADMAP.md, NEXT_TASK.md, architecture/business-registry.yaml, architecture/product-registry.yaml, architecture/service-registry.yaml and relevant ADRs and standards. Inspect current main, working tree, open PRs and actual CI evidence; never assume previous chat state is current. If access is missing, report the blocker rather than guessing. Resume the first unfinished checkpoint, do not repeat verified work. Approved strategy takes precedence over older proposed documents; reconcile conflicts explicitly. Do not change approved business/product boundaries or independence requirements without owner approval. At every handoff update NEXT_TASK.md with actual commits, tests, deployments, blockers and exact next action. This applies to every new session and every agent. Routine authorized work needs no repeated approval.

## Infrastructure policy
Terraform is mandatory for Render and Neon infrastructure. Read architecture/standards/infrastructure-standard.md before infrastructure work. No manual unmanaged provisioning, secrets in Git, or unapproved paid resources. Use scoped plans and approved applies; preserve independent service releases.
