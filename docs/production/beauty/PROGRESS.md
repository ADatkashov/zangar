# Progress (facts only)

## 2026-12-28

Merged in PR #1016 (main e032122), not deployed: Beauty capacity fix, multi-service visit, public salons and reviews,
favourites, direct payment; Client V2 batch 1.

Terraform plan run 52282015885 on e032122: 3 to add (Beauty Neon project, migrator role, database), 0 to change, 0 to
destroy. Applied with the owner's permission (apply run 52284504609 of
plan 52284318562 on 31b943b): Neon project `green-night-86966406` with database `zangar_beauty` and role `beauty_migrator`.

Next PR, not merged, not deployed:

- DEV run path: image, database, deploy and smoke workflows; optional free Render service in the plan. Never run for real.
- Specialist invite code and account linking, salon and specialist edit, time-off conflict check, `expectedVersion`.
- Control operator permissions, audit log, moderation, paged reads and KPI summary; typed OpenAPI schemas.
- `pro` role granted on invite acceptance through a least-privilege Keycloak client (owner allowed it 2026-12-28).
- Visual references for Beauty in all four apps under `design/beauty/` (concepts, not compared with any app).

Local checks by the authors: Beauty 123 tests, 0 failures; 179 repository tests.

## Beauty on DEV, 2026-12-28 (owner permission)

- Free Render service `zangar-dev-beauty` (apply run 52285563842), https://zangar-dev-beauty.onrender.com
- Schema migrated, runtime role `beauty_app` rotated and checked (Beauty DB run 52285710892).
- Image `sha256:75dc4b5fad87bd0db522d83662c6db74c2e8f4d01ec0f0d9c6e40103d1976de1` deployed (run 52286085377).
- Probes: health 200, public categories 200, `/partner/me` without a token 401.
- Identity Realm Apply (run 52286901903): created `zangar-beauty-roles` and its two map-role permissions.
- No salon, specialist or booking exists yet; no signed-in flow was verified.

Still needed: `KC_*` and `ZANGAR_CONTROL_BOOTSTRAP_SUPER_ADMINS` on the Beauty service (until then `pro` stays pending
and every Control call except `/me` is 403).

## Business app (merged in PR #1018, dde04d9; not device/DEV-verified)

`packages/zangar_workspaces` and the first Beauty screens in Business on the real Beauty API, fake backend in tests
only; captures in
`docs/evidence/beauty/business/`. Missing: calendar views, admin booking, blocks and breaks, specialist schedule,
notifications, chat; no APK or DEV check yet.

## Security finding, not changed

In a local Keycloak test the existing `zangar-api-admin` client (Home Services, `manage-users`) could assign the `control`
realm role.
