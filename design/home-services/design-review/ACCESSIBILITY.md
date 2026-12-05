# Accessibility report (partial — what was actually checked)

Method: contrast ratios computed from token hex values (see design-system/TOKENS.md); screens inspected visually as PNG at 780 px width. NOT done: screen-reader labelling, focus order, 200 percent text scaling, colour-blind simulation, real device checks (all require an implementation).

Verified by calculation (light): text/primary 15.99:1, secondary 12.88:1, primary on background 9.30:1, white on primary 9.93:1, muted `#6B7280` 4.83:1 on white and 4.52:1 on background (minimum, no margin), status pairs 6.84–8.77:1, danger 6.47:1. FAIL: placeholder `#9CA3AF` 2.54:1 (allowed only for disabled/decorative).
Verified by calculation (dark, Stitch tokens): on-surface 15.31:1, variant text 8.39:1, primary 11.36:1, on-primary 6.13:1, error 7.18:1; outline 4.22:1 (ok for non-text). Suspect: upcoming timeline text in dark HS-019 ≈ 3.5:1.

Findings from screens (see REVIEW.md for per-screen detail): disabled-state text is very pale (HS-008, HS-011, HS-026, HS-027); long Russian strings are truncated (HS-005) or clipped (tabs on PRO-001); status always paired with text (good); touch-target size not measurable from PNG (buttons ≥ 48 dp visually); time pickers show 12-hour AM/PM (PRO-004) — locale defect; some screens use Stitch-drawn icons that do not match meaning (HS-004, BIZ-001).

Localisation (RU/KK/EN): only Russian was generated. KK and EN were NOT checked. Risk: KK strings are 20–40 percent longer; titles and tabs must wrap, not truncate.
