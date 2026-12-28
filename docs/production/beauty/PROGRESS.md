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

## Before Beauty can run on DEV

1. Free Render service: another plan with `beauty_free=true` and `beauty_image_tag`, then apply (owner permission).
2. `Beauty DB` rotate, then `Beauty Deploy`.
3. Identity Realm Apply (enables fine-grained admin permissions on `zangar-dev`, creates `zangar-beauty-roles`).
4. On the Beauty service: `KC_BASE_URL`, `KC_REALM`, `KC_ROLE_CLIENT_ID`, `KC_ROLE_CLIENT_SECRET`, `KC_PRO_ROLE_ID`,
   `KC_EDGE_SECRET`, `ZANGAR_CONTROL_BOOTSTRAP_SUPER_ADMINS` (without it every Control call except `/me` is 403).

## Security finding, not changed

In a local Keycloak test the existing `zangar-api-admin` client (Home Services, `manage-users`) could assign the `control`
realm role.
