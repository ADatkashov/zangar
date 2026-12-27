# Pro screen 8 - Account access restricted (403 `account_restricted`, ADR-011)

Reference: `design/home-services/pro/WhatsApp Image 2026-12-12 at 22.22.28 (1).jpeg`. Headless render 450x800 dp. Files as in screen 5.

## Reference inventory
Brand header (mark + ZANGAR PRO + "Для мастеров"), orange lock illustration with sparks on a mint blob, 2-line 34 sp title, 4-line body, "Что делать?" card (info icon, title, 2-line text), full-width green support button with chat icon.

## Rounds
| Round | Finding | Severity | Action |
|---|---|---|---|
| before (main) | Title 22 sp, body 16 sp, lock card ~118 dp; layout not pinned; side padding 24 | major | moved to shared `ProAccountPage` (title 34, body 18, 26 dp inset, pinned 64 dp button) |
| 1 | Illustration larger than reference; card text wraps one line more | minor | lock card 150x134, lock 90 |
| 2 | Re-capture | - | within tolerance |

## Kept deviations
- Header mark is the shared four-leaf mark (reference: rounded-square quad mark artwork).
- "Повторить" text button under the support button is not in the mock: it re-reads the profile when the restriction was lifted (real function).
- Font: Manrope vs the mock's sans.

## Navigation
Support is a pushed route (Back returns); retry returns to the dashboard; no bars while restricted (existing shell path).

## Backend
None (ADR-011 and the Control endpoint already exist).
