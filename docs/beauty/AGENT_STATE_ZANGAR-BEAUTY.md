# ZANGAR-BEAUTY — agent state

- Permanent identifier: **ZANGAR-BEAUTY** (assigned by the owner on 2026-12-30; no earlier identifier existed).
- Area: ZANGAR Beauty Integration.
- The identifier does not change between stages, sessions, branches or tasks. Temporary subagents use it as a prefix
  with a unique suffix.
- Every status report starts with the identifier; PR descriptions, task records and messages to other agents carry it.

Verify the state below against `main`, open PRs and CI before relying on it.

## Done (as of 2026-12-31)

- Merged: #1036, #1081, #1084, specialist decline (B1), photo metadata (B4), #1140, #1142 (specialist-service link, B2,
  server side), #1163 and #1165 (DEV demo, QA fixtures).
- DEV: Beauty V26, image `sha256:5f7f45d59c5c1f83f7ab22adef80336558916a108109f40f216ba4a207ae4bbb` (main 56eca28d).
  Agreed with ZANGAR-DB; rehearsal run 52974117417, migrate 52974784177, deploy 52975182634, smoke 52975915795.
  Unmigrated restore point: Neon branch `restore-point-pre-v26-2026-12-31`.
- DEV data: demo run 52976042238 walked one booking (create, repeat, confirm, cancel) with a masked phone. QA fixtures:
  salon `6003a8d8-fb9f-435f-8671-1b8ddf53c201` (Business fixture account), specialist
  `85a596d1-8c9d-4ba5-9285-55c174ffa70b` (Pro fixture account). Script: `infrastructure/scripts/beauty-dev-demo.py`.

- B15 is fixed and deployed to DEV (image of 61301d46; deploy 52995039547, smoke 52995607009).

## Not done

- Signed-in check of Beauty screens in the four apps: `scripts/dev-login-capture.py` has no Beauty steps.
- The Home Services vertical `beauty` is off on DEV (V85 seeds it off). Not switched on: no owner decision names it.
- Business app screen for the specialist-service link (API: `GET/PUT /api/v1/partner/services/{id}/specialists`).

## Next

1. B3, owner decision 2026-12-31: the client confirms the final amount. Server: `POST
   /api/v1/partner/appointments/{id}/final-price`, `POST /api/v1/consumer/appointments/{id}/final-price/accept|decline`
   (migration V41, not on DEV yet). Owner rules 2026-12-31: an increase only with consent before the work; else the last
   agreed amount, else the booked price; completion does not wait. Client (with the reasons a "from" price may change) and
   Business screens are still to be built by their owners.
2. B5: Beauty grants `ROLE_business` itself to a `zangar-business` token of an active salon member (no Keycloak change);
   on DEV since 2027-01-01
   (deploy 53069013231, smoke 53069443663); a real owner sign-in from the app is not checked yet. B6: `global/GlobalErasure`
   exists and is tested, off: `platform-core` is on DEV (deploy 53172605687), the channel to it is not switched on (ZANGAR-DB).
3. Signed-in four-app checks with ZANGAR-QA and the app owners.
4. Refresh [PRODUCTION_READINESS.md](PRODUCTION_READINESS.md), a snapshot of 2026-12-29.

For app owners: ZANGAR-BUSINESS — `HttpMembershipProbe` does not treat `403 feature_disabled` as non-member (inferred,
not reproduced). Owner question: are branches/chains and iOS push part of the launch scope?

## Dependencies

- A DEV Beauty migration or deploy by another agent is agreed with ZANGAR-BEAUTY first; a migration also with ZANGAR-DB.

## Owner decisions pending

`PROD_BEAUTY_URL` before the next PROD build; `ZANGAR_CONTROL_BOOTSTRAP_SUPER_ADMINS` on Home Services DEV; deletion
of the Neon rehearsal branches; a check of the distributed Control APK on a real phone.
