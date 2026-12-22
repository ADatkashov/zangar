# Completed screens

No screen is ACCEPTED yet. Entries are added when a screen meets every criterion (READY_FOR_OWNER_REVIEW); ACCEPTED is set only by the owner. The agent proceeds to the next screen without waiting.

| # | Screen | Final status | Owner acceptance | PR | Commit |
|---|---|---|---|---|---|
| - | - | - | - | - | - |

In review: screen 1 Splash (see `CURRENT_SCREEN.md`).

## Batch B (2026-12-22) — screens 6–11 VISUAL_VERIFIED (headless renders, not DEV/device)
6 City picker, 7 Home, 8 Catalog, 9 Search results, 10 Service details, 11 Favorites. Evidence: `design/verification/client/screen-06-city … screen-11-favorites`. Kept deviations (no stock photos / no masters-discount favourites / no tab counts) are listed in each COMPARISON.md.

## Batch C (2026-12-22) — screens 12–16 VISUAL_VERIFIED (headless renders, not DEV/device)
12 Checkout details, 13 Checkout address, 14 Add address, 15 Order confirmation, 16 Order placed. Evidence: `design/verification/client/screen-12-checkout-details … screen-16-order-placed` (before/after/reference-before-after + COMPARISON.md). Shared change (additive): `ZCheckoutSectionTitle.top`, `ZCheckoutServiceCard.inkPrice`. Kept deviations are listed per COMPARISON.md (no primary-address toggle: not in contract; partner-confirmation wording on order placed). Open navigation item: unsaved-changes warning on checkout forms.

## Batch D (2026-12-22) — screens 17–26 (headless renders, not DEV/device)
VISUAL_VERIFIED: 17 My orders, 18 Order history, 19 Estimate, 20 Reschedule, 21 Cancel, 22 Work result, 23 Payment, 24 Review, 25 Open dispute. **UI_IMPLEMENTED only: 26 Dispute details** (functional message thread kept; the ref's read-only transcript list + «Добавить сообщение» is a recorded major deviation, next step). Evidence: `design/verification/client/screen-17-my-orders … screen-26-dispute-details`. Honest absences: no reschedule reason/«master confirms» note (contract/business rule), no fee row/brand logos/Apple Pay (DEV mock provider), no master profile button, no master comment/materials photos (no API fields). Capture harness P9 repaired. Open navigation item: unsaved-changes warnings on forms (cancel/reschedule/review/dispute).

## Batch E (2026-12-22) — screens 27–46 except 43/44 (headless renders, not DEV/device)
VISUAL_VERIFIED: 27 Notifications, 28 Profile, 29 Edit profile, 30 My addresses, 31 Payment methods, 32 Settings, 33 Language, 34 Theme, 35 Security hub, 36 Passkeys, 37 Active devices, 38 Support hub, 39 Create appeal, 40 My appeals, 41 Appeal details, 42 Logout dialog, 45 Offline, 46 Empty states. Code changes: addresses «Указать на карте» pill, pale idle radio ring (language/theme). **Not raised: 43 Logged-out screen** (ref is a dedicated post-logout screen; app returns to guest Profile — next step), 44 Delete account (BLOCKED: no contract), 5 Registration (BLOCKED: legal texts). Honest absences recorded per screen in `design/verification/client/screen-NN-*/COMPARISON.md` (wallet/promo/Plus/reviews list, notification-preference toggles, password row, change-phone, map preview, passkey add (Phase 2), support quick-contact tiles, brand logos).
