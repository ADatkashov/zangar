# ZANGAR Home Services — design tokens (Concept A, Premium Minimal)

Status: PROPOSED by design. Source: the Stitch design system `assets/5895384604621138426` (primary `#3730A3`, neutral `#FAF7F2`, secondary `#2B2D33`, Manrope headlines, Inter body, radius 12) plus values derived from the exported screens. Hex values other than those four Stitch values are proposals, not sampled from Stitch output; the owner/Flutter team must confirm them. Nothing here changes `apps/zangar_client` (no Flutter implementation in this scope).

## 1. Colour (light)
| Token | Hex | Use | Contrast (computed) |
|---|---|---|---|
| surface/background | `#FAF7F2` | screen background | — |
| surface/card | `#FFFFFF` | cards, sheets | — |
| text/primary | `#1A1C1E` | body, titles | 15.99:1 on background (AA) |
| text/secondary | `#2B2D33` | secondary text | 12.88:1 (AA) |
| text/muted | `#6B7280` | helper, captions | 4.83:1 on white, 4.52:1 on background (AA, no margin: do not go lighter) |
| text/placeholder | `#9CA3AF` | disabled, placeholder | 2.54:1 on white — FAILS AA; allowed ONLY for disabled/decorative text, never for required information |
| primary | `#3730A3` | actions, links, selected | 9.30:1 on background; white on primary 9.93:1 (AA) |
| primary/container | `#EEF0FF` | pills, icon circles | indigo text on it 8.77:1 |
| status/pending | text `#92400E` on `#FFFBEB` | Ожидает подтверждения, errors (soft) | 6.84:1 |
| status/confirmed | `#3730A3` on `#EEF0FF` | Подтверждён | 8.77:1 |
| status/success (Future: completed) | `#065F46` on `#ECFDF5` | Выполнен | 7.29:1 |
| status/neutral | `#4B5563` on `#F3F4F6` | Отменён | — |
| status/declined | amber soft (same as pending family, with decline icon) | Отклонён — never saturated red | — |
| danger | `#B91C1C` | destructive confirm button only (cancel order) | white on it 6.47:1 |

Rule: colour never carries status alone — every status pill pairs icon + text (HS-017/019/021/023 must be unified to this).

## 2. Colour (dark) — PROPOSAL, no Stitch dark screens generated yet
background `#14151A`, card `#1E2028`, text/primary `#F2F2F5`, muted `#A1A7B3`, primary `#A5B4FC` (on-primary text `#1E1B4B`), primary/container `#2A2D5A`, status colours darkened containers with light text. Contrast of the dark set is NOT yet computed or verified — to do with the dark screens.

## 3. Typography
Headlines: Manrope Bold (700) — page titles, card titles, section labels. Body/labels: Inter 400/500/600. No serif anywhere (Stitch repeatedly fell back to serif: HS-003, HS-014, HS-016, HS-020, HS-021, HS-028; always check).
| Role | Size/line | Weight |
|---|---|---|
| title/large (screen title) | 24/32 | Manrope 700 |
| title/medium (card title) | 18/24 | Manrope 700 |
| body | 16/24 | Inter 400 |
| body/strong | 16/24 | Inter 600 |
| caption | 13/18 | Inter 400 |
| overline (section label) | 12/16, caps +0.06em | Inter 600 |
| button | 16/24 | Inter 600 |
Scaling: support OS text scale up to 200 percent without clipping (several PNGs clip at 100 percent — HS-012/013, HS-005).

## 4. Spacing, radius, elevation, motion
- Spacing grid 4 px: 4, 8, 12, 16, 24, 32; screen horizontal padding 16; card inner padding 16–20; list gap 12.
- Radius: 8 (chips small), 12 (default, Stitch roundness 12), 16 (cards, sheets top 24), 999 (pills, primary button as seen in the exports).
- Elevation: 0 flat (default), 1 card shadow (0 1 3 rgba(0,0,0,.08)), 2 sheet/modal (0 8 24 rgba(0,0,0,.16)). Prefer borders to shadows on `#FAF7F2`.
- Motion: duration 120 ms (state), 200 ms (enter/exit), 300 ms (sheet); easing standard (0.2, 0, 0, 1), exit (0.4, 0, 1, 1); respect "reduce motion" (replace slides with fades, no parallax).
- Touch targets ≥ 48×48 dp; spacing between targets ≥ 8 dp.

## 5. Iconography
Material Symbols Outlined, 24 dp, stroke weight 400, indigo or text colour. Stitch icon mapping was unreliable (wrong glyphs on HS-004, raw icon text on HS-002): icons must come from the repo icon set, not from Stitch output.

## 6. Accessibility guidelines
- WCAG 2.2 AA target; contrast table above; muted text may not be lighter than `#6B7280`.
- Status = icon + text; error = icon + text + message, never colour only.
- Semantics: each tappable card has one accessible label ("Замена смесителя, от 4 000 тенге"); price reads "от 4 000 тенге".
- Focus order follows reading order; bottom sheets trap focus and have a close control; sticky action bars never cover the last form field (HS-008/010/012 need a check at 200 percent scale).
- Localisation RU/KK/EN: reserve +35 percent width; titles wrap to two lines instead of truncating (HS-004/005 fix).
- Disabled buttons must have helper text saying what is missing (HS-008).

## 7. Flutter mapping (proposal only — not implemented)
| Design token | Flutter target |
|---|---|
| colours | `ColorScheme` (light/dark) built from seed `#3730A3`, plus a `ThemeExtension` `ZangarStatusColors` for pending/confirmed/success/neutral/declined |
| typography | `TextTheme` with `GoogleFonts`-equivalent bundled Manrope/Inter assets (bundled, not runtime download) |
| spacing/radius/elevation | `ThemeExtension` `ZangarSpacing`, `ZangarRadius`; `CardTheme`, `BottomSheetTheme` |
| motion | `ZangarMotion` constants, `MediaQuery.disableAnimations` check |
| components | see COMPONENTS.md |
Reconcile with `apps/zangar_client/docs/design.md` before any implementation (approved strategy wins; conflicts must be listed explicitly).
