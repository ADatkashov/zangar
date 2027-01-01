# Security & Trust platform: implementation status

Statuses: NOT_STARTED, IN_PROGRESS, IMPLEMENTED, LOCALLY_VERIFIED, CI_VERIFIED, DEV_VERIFIED, PRODUCTION_READY, BLOCKED.
Nothing here is PRODUCTION_READY.

| Component | Status | Evidence / limit |
|---|---|---|
| Security audit | LOCALLY_VERIFIED | `SECURITY_AUDIT.md`; static review, no DEV testing |
| Hardening batch 1 | LOCALLY_VERIFIED | Home Services 547 tests, 0 failures, 1 skipped; identity package, BFF, feature flags, Beauty, template and repository tests green; Client, Business, Control analyze and tests green |
| Java dependency scan | IMPLEMENTED | `.github/workflows/dependency-scan.yml`; same scan run locally, 0 findings |
| Security events, incidents, monitor-only fraud rules (backend) | LOCALLY_VERIFIED | Home Services 642 tests, 0 failures, 1 skipped; API in `services/home-services/SECURITY_TRUST_API.md`; not deployed; no event retention yet |
| Company member removal (backend and Business app) | LOCALLY_VERIFIED | Home Services suite; Business "Company members" screen with widget tests and headless captures (fake API); not on DEV or a device |
| Security documentation | IMPLEMENTED | Threat model, authorization matrix, identity, data privacy, incident response, test matrix; runbooks not exercised |
| Security policies (versioned, second-operator approval, rollback; V131) | CI_VERIFIED, merged (#1182) | Draft, refused self-approval and rejection checked on DEV (DEV run 53047813727 (main `643132aa`, image with V131)); approval by a second operator and rollback are not. Records only, nothing enforces the texts |
| Control «Roles and permissions» and «Deletion requests» (read only) | LOCALLY_VERIFIED | Fake API and local tests; not deployed |
| Account restrictions and appeals (V121) | DEV_VERIFIED (client block and appeal) | DEV run 53047813727 (main `643132aa`, image with V131): block, the client's view, appeal, decision and lift. Specialist and company restrictions not exercised on DEV; no Pro/Client screens |
| Trust and verification center, manual provider (V122) | CI_VERIFIED merged (#1103) | No Pro/Business screens; documents of current role holders are not erased |
| Own-data export and policy acceptance records (V123) | CI_VERIFIED merged (#1103) | The export itself checked on DEV (DEV run 53047813727 (main `643132aa`, image with V131)); acceptance records not. API only; no legal text; no legal compliance claimed |
| Anti-fraud booking limit, ENFORCE off by default (V124) | CI_VERIFIED merged (#1103) | Client app has no text for the refusal |
| Moderation center | NOT_STARTED | Existing review and dispute moderation only |
| Security Operations Center in Control | LOCALLY_VERIFIED | "Security & Trust" section (summary, events, incidents, fraud cases, risk rules); widget tests with a fake API and headless captures; not tried against a running backend, not deployed |
| Control history of settings, catalogue and moderation changes | LOCALLY_VERIFIED | `GET /api/v1/control/configuration-log` (AUDIT_READ) and the audit tab; fake API only |
| Access to the security APIs by role | DEV_VERIFIED | DEV run 53047813727 (main `643132aa`, image with V131): anonymous 401; client, business and a Control account without an operator 403; operator 200; events carry no phone number or token |
| Incidents and risk rules API (#1236 checks) | DEV_VERIFIED | DEV run 53075417835 (main `f931495f`), 95 of 95: a synthetic P3 incident walked to CLOSED with refused skip, unknown assignee, stale version and reopen; no rule in ENFORCE; client 403; ENFORCE of a non-enforceable rule, bad threshold and stale version refused. The Control screens and rules firing on real events are not checked |
| Verification with documents, backend (#1103, checks #1273) | DEV_VERIFIED | DEV run 53089584711 (main `1e4155cb`), 146 of 146: document upload to object storage, non-image refused, private link (refused to client and company, refused without its signature), review, rejection, one appeal, resubmission, approval and revocation. No Pro/Business screens |
| Fraud rule opening a case, `repeated_access_denied` (#1273) | DEV_VERIFIED | Same run: rule put on manual review, case opened for a synthetic client, explained by its signals, closed as false positive, client not restricted, rule put back. The other rules and ENFORCE were not exercised on DEV |
| DB migrator verifies the server certificate (#1285) | IN_PROGRESS | `verify-full` in the four `*-db.yml` migrate runs. Home Services rehearsal on a Neon branch, run 53099104202, both passes connected; Beauty, platform-core and feature-flags not run yet. The runtime `DB_URL` of the services is still `sslmode=require` |
| Client block in Beauty | DEV_VERIFIED | `V42`, Control block/unblock/list, closes booking, reschedule and review; 253 Beauty tests incl. two shards. Account erasure keeps the block and the subject on purpose and erases the reason; no free text goes to the audit log. DEV (demo run 53107863327): a blocked client was refused booking and reschedule, could still cancel, and booked again after unblock; the review refusal is covered by tests only. No Control screen yet; a Home Services block is not carried over (needs platform-core) |
| Per-IP SMS limit behind the DEV proxy (#1233) | DEV_VERIFIED | 2027-01-01, one connection with a different forged `X-Forwarded-For` on each request: 59 code requests accepted, the 60th 429. Since #1254 phone sign-in events record the same edge address: DEV 2027-01-01 (image from `9a7664a3`, Identity Deploy run 53086079415), a sign-in error sent with a forged header logged the caller's real address. Password/TOTP sign-in, logout and refresh events still record the client-writable one |
| Metrics client `zangar-metrics` (#1199) | CI_VERIFIED, realm applied on DEV | Realm apply run 53044983163; services on DEV do not run an image with it yet and nothing scrapes them |
