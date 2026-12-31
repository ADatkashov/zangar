# ZANGAR-BEAUTY — agent state

- Permanent identifier: **ZANGAR-BEAUTY** (assigned by the owner on 2026-12-30; no earlier identifier existed).
- Area: ZANGAR Beauty Integration.
- The identifier does not change between stages, sessions, branches or tasks. Temporary subagents use it as a prefix
  with a unique suffix.
- Every status report starts with the identifier; PR descriptions, task records and messages to other agents carry it.

Verify the state below against `main`, open PRs and CI before relying on it.

## Done (as of 2026-12-30)

- Merged: #1036 (Client Beauty package), #1081 (Neon rehearsal input for the DB workflows), #1084 (migration recovery
  test, rollout record).
- DEV: Home V105, Beauty V24, platform_db 0,1,3,4,6; four apps sign in; QA-0001 VERIFIED. Record:
  [DEV_ROLLOUT_2026-12-30.md](../database/DEV_ROLLOUT_2026-12-30.md).

## In progress

- Stage 2, critical blockers from the 2026-12-30 audit ([CAPABILITY_MATRIX.md](CAPABILITY_MATRIX.md),
  [CROSS_APP_MATRIX.md](CROSS_APP_MATRIX.md), [API_COVERAGE.md](API_COVERAGE.md)). Fixed: specialist decline (B1),
  photo metadata (B4). Not deployed to DEV yet.

## Next

1. Specialist-to-service link (B2; needs a Beauty migration after V25 of #1094, number agreed with ZANGAR-DB).
2. Final amount for "from" prices (B3).
3. `business` role for a salon owner and account deletion reaching Beauty (B5, B6; with Identity).
4. A synthetic salon on DEV through the public API, then a signed-in check of the four apps.
5. Refresh [PRODUCTION_READINESS.md](PRODUCTION_READINESS.md), a snapshot of 2026-12-29.

For app owners: ZANGAR-BUSINESS — `HttpMembershipProbe` does not treat `403 feature_disabled` as non-member (inferred,
not reproduced). Owner question: are branches/chains and iOS push part of the launch scope?

## Dependencies

- Beauty migrations: #1094 (ZANGAR-GROWTH) carries V25; ZANGAR-DB applies V40+ only after it.
- A DEV Beauty migration or deploy by another agent is agreed with ZANGAR-BEAUTY first.

## Owner decisions pending

`PROD_BEAUTY_URL` before the next PROD build; `ZANGAR_CONTROL_BOOTSTRAP_SUPER_ADMINS` on Home Services DEV; deletion
of the Neon rehearsal branches; a check of the distributed Control APK on a real phone.
