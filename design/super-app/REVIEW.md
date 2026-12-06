# Super App design review (2026-12-06)

Method: PNG downloaded through the Stitch MCP and inspected visually. Contrast values were NOT measured from pixels.

| Screen | Result |
|---|---|
| SH-001 Главная (light) | OK: platform shell, one active service, dashed «Скоро» block, status icon+text, sans-serif. DEFECT (fixed in v2 `2404bda5…`, v2 not re-inspected): third quick-action chip «Поддержка» clipped. |
| SH-001D Главная (dark) | OK: chips fully visible (wrap to 2 rows), amber pending pill, primary button readable. Minor: indigo service chip on card is low emphasis. |
| SH-004D Профиль (dark) | OK. DEFECT: top bar differs from SH-001D (centred wordmark, location icon without label) — unify the shell top bar across tabs. |
| SH-002/003 and SH-002D/003D, FV-001, HS-M01, SH-005, AUTH-001, PRO-S01, BIZ-S01, CTRL-S01, DS-001 | Generated; NOT visually inspected yet. |

Known tool quirks: Stitch generated ROUND_EIGHT although ROUND_TWELVE was set; generated dark primary token is `#c9d1ff`/`#a5b4fc` (not the `#b8c4ff` from TOKENS.md) — reconcile with `zangar_design` before Flutter work.
