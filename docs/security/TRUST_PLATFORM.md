# Trust platform

What exists today to decide who can be trusted on the marketplace (code on this checkout, 2026-12-30). There is no
single trust service, trust score or unified verification state **[N]**. Not tested on a deployment; not a legal
assessment. Related: `MODERATION.md`, `FRAUD_ENGINE.md`, `AUTHORIZATION_MATRIX.md`.

## Components

| Component | Status | What it is |
|---|---|---|
| Phone ownership (one-time code) | IMPLEMENTED | `IDENTITY.md`; real SMS provider not connected |
| Company onboarding review (Home Services) | IMPLEMENTED | application with submit, review and decision; history kept |
| Specialist verified flag (Home Services) | IMPLEMENTED | set by an operator, recorded as a security event |
| Specialist restriction (Home Services) | IMPLEMENTED | ADR-011; Pro endpoints except support are refused |
| Client order block (Home Services) | IMPLEMENTED | ADR-017; blocks new orders only |
| Suspension of company, specialist, service (Beauty) | IMPLEMENTED | reason and operator audit |
| Ratings and reviews tied to orders | IMPLEMENTED | see `MODERATION.md` |
| Disputes | IMPLEMENTED | client, business, pro and operator paths in Home Services |
| Identity document, licence or insurance checks | NOT_STARTED | no upload or provider |
| Background or face checks | NOT_STARTED | |
| Trust score or badge computed from behaviour | NOT_STARTED | |
| Expiry and re-verification | NOT_STARTED | |
| Verification of Beauty salons before publication | NOT_STARTED | only registration rules and later suspension |

## Company onboarding (Home Services)

The applicant submits an application; an operator with `PARTNERS_MANAGE` moves it through review and records approval or
rejection with a reason and corrections. Approval grants the company entitlement. Registration-number format rules are
in code; no external registry lookup **[N]**. The check is a human decision without a defined checklist **[N]**.

## Specialists

- "Verified" is a flag without stored evidence, checklist or expiry **[N]**.
- Changing it needs `CATALOG_WRITE`. Deciding a connection request (`PARTNERS_MANAGE`) also verifies, restricts or
  lifts a restriction. The verification center below has its own permissions.
- A restriction has a mandatory reason and an optional expiry; an expired one is lifted by a job (every 30 s).

## Blocks and suspensions

| Action | Effect | Does not |
|---|---|---|
| Home Services client block | refuses `POST /api/v1/booking-requests` | end sessions, apply to Beauty |
| Home Services specialist restriction | refuses work actions; support stays open | disable the account, apply to Beauty |
| Beauty suspend | hides or stops the salon, specialist or service | apply to Home Services |
| Keycloak disable user | stops sign-in everywhere | revoke access tokens already issued (short lifetime) |

## Gaps to close

- One record per subject of what was verified, by whom, on what evidence and until when.
- Documented criteria for approval, restriction and lifting.
- Notice to the affected person: the record and appeal exist as API (`/api/v1/me/restrictions`); no app screen, no push.
- Consistent treatment across Home Services and Beauty.
- Collecting identity documents would add sensitive data: it needs an owner and legal decision first
  (`DATA_PRIVACY.md`).

## Verification center (V122)

**[I]** on a branch, not deployed. Company (business registration, licence) and specialist (identity, qualification)
requests: draft, submitted, in review, approved, rejected, revoked, expired; append-only history; one appeal or
resubmission after a refusal; optional expiry swept on the primary database. A person decides; the only provider is
`manual` and makes no external check. Rejection and revocation need a reason. Documents are private images opened by
short-lived links, each opening audited. Confirmation keeps only the copy without location and device metadata. `VERIFICATION_READ` and `VERIFICATION_MANAGE` belong to `super_admin` only.
Only an approved identity request sets the specialist badge; the older manual toggle and connection approval still
set it on their own. **Gap: identity documents are not erased for specialists.** The deletion flow completes only for people linked to no
specialist, company or operator record; for the others it logs "needs manual handling" and there is no manual step or
screen that completes it, nor anything that unlinks a specialist. Only where the flow does complete (for example a former
company member) are that person's files in specialist requests or company drafts removed; submitted company records stay. **[N]** submission
screens in Business and Pro, document retention periods (owner decision). The existing flow leaves business, specialist
and operator accounts to manual handling, so their documents stay until that happens.
Unconfirmed uploads are removed on submission; an abandoned draft keeps them (no upload clean-up job or retention period
exists). A lapsed approval keeps its public badge until the sweep (5 minutes by default) or the next action on it.
