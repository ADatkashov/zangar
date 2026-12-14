# ADR-011: Temporarily restricted specialist accounts (ref 8)

Status: Implemented 2026-12-14 (owner-directed completion of Pro ref 8; the flag, guard and Control endpoint below are live code in API 1.53.0 / Flyway V34).
Date: 2026-12-14

## Context

Pro reference 8 («Доступ к аккаунту ограничен») shows a specialist who can sign in but whose
account is temporarily restricted (data verification or platform-rule review). Before this ADR the
backend had only two account states for a linked specialist: active, or deactivated by the company
(`active=false`, ref 9). Every unknown 403 in the Pro app fell into a generic restricted-looking
state, and there was no server truth behind it.

## Decision

- `specialist.restricted boolean NOT NULL DEFAULT false` (V34), exposed read-only as
  `Specialist.restricted` to partner/control views. It is distinct from `active`: deactivation is
  the company's employment decision; restriction is a platform-level temporary measure.
- Only Control sets or clears it: `PUT /control/specialists/{id}/restriction {restricted}`
  (`ROLE_control`, idempotent, 404 `specialist_not_found`), mirroring the verification endpoint.
- While restricted (and active), every Pro endpoint guarded by `BookingService.specialist()` /
  `proMe()` answers `403 account_restricted`. Deactivation is checked first, so a deactivated
  account keeps the established `specialist_deactivated` semantics.
- **Support stays available**: `SupportService.requirePro` checks only link + active, so a
  restricted specialist can still create/read support requests and post messages — the ref-8
  screen's support CTA must never dead-end. Notifications likewise remain readable.
- The Pro app renders ref 8 from the `account_restricted` code only (no more "any 403" guessing):
  full-screen state, support button, and a retry that re-reads `/pro/me`.

## Consequences

- Operators gain a reversible, auditable restriction switch without touching employment state.
- The partner cannot restrict or unrestrict its own specialists; disputes about restriction go
  through support/Control, as the reference screen promises.
- Unrestricted behaviour is unchanged (the column defaults false; older clients ignore the new
  field and the new error code).
