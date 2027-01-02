# Porting Design V3.1: order, dependencies, Figma workflow (ZANGAR-FLUTTER-DS)

Per-screen data: [IMPLEMENTATION_READINESS.md](IMPLEMENTATION_READINESS.md). Gates: [ZANGAR-FLUTTER-DS.md](ZANGAR-FLUTTER-DS.md).

## When a block is accepted

1. The acceptance team commits its record; set `figma: FIGMA_ACCEPTED` and `acceptanceRecord` in
   `registry/readiness.json`. After the owner's permission set `ownerPermission`.
2. Read that page of Figma (read-only) and record each screen's `v31NodeId`; re-read `registry/figma-v31.json`.
3. Foundations first, once for all apps: V3.1 colour modes (Client / Work), shape modes, Golos Text, `accentText`
   into `tokens.json`. This changes every app at once, so it is one PR agreed with the four app agents.
4. Shared components the block needs, in `zangar_design`, with showcase entries and goldens.
5. The app agent ports the screens (AGENTS.md design conformance process).
6. If an accepted frame changes, set the block back to `FIGMA_QA_IN_PROGRESS` and reassess.

Blocks do not wait for each other once foundations are in.

## Plan per app

Suggested order inside an app: Home Services first (DEV, has API), Beauty screens without API last (`BLOCKED` until the
backend has them). Counts of screens with API and tests are in the readiness summary.

| App | Before porting | Block order | Shared components first | Tests to add |
|---|---|---|---|---|
| Client | 120 % text clamp on Home; push before sign-in | sign-in and catalog, checkout, orders and payments, profile, Beauty booking | app bar, nav bar, service and order cards, price bar, OTP (existing 6-digit logic) | goldens in six language/theme variants per accepted screen |
| Business | fonts; push dropping a form; semantics | orders queue and detail, team and schedule, services, finance, Beauty salon | request card, master row, status tag, day chips | screen goldens (none today) |
| Pro | fonts; `'Manrope'` names; five V3.1 tab names | today/job, orders, schedule, income, profile | job card, stage bar, slide action with a tap alternative | screen goldens |
| Control | state loss on resize; 900/960; key parity test | queues and orders, catalog, partners, finance, Beauty | sidebar (collapsed too), top bar, table cell, side panel, menu, focus ring | `meetsGuideline`, keyboard order, 768-1920 widths |

Backend: an element whose data the contract lacks is shown as an honest absence and recorded as a blocker for the
service's owner; no production mocks.

## Figma workflow

- File `7kPoFF8gwuCOJSOe2rkZzU`; pages `V3.1 — *`; ids in `registry/figma-v31.json`. Read-only for this stream.
- A screen is identified by node id, never by frame name (names repeat in Control).
- `get_metadata` on the whole Control page is too large for MCP and closes the connection; read by section.
- Tokens: `python3 scripts/design_tokens.py compare <export>` reports drift; nothing is imported automatically.
- Code Connect: by Figma's documentation (read 2026-12-30) a Full or Dev seat on Professional can use it, one library
  and one framework; Flutter has no first-party parser, only framework-agnostic template files. Not set up: it needs a
  published library, which changes the file under acceptance, and an access token that must not enter the repository.

## Checks on shared widgets

- `flutter test` in `packages/zangar_design`: showcase matrix (4 app token themes x RU/KK/EN x light/dark x 8 viewports
  x 100/150/200 % for overflow; tap targets, labels and contrast), token contrast, catalog goldens.
- The showcase renders the token layer of each app theme, not the app's own component themes.
- Contrast of 13 px status and field-error labels is computed from colours: Flutter's pixel guideline misreads them.
- Only a real device can confirm TalkBack, VoiceOver, keyboard behaviour, safe areas and motion settings.
- Window classes: `ZWindowClass` (600 / 840 / 1200 / 1600). Control's own 900/960 thresholds are the Control agent's.
