# Screen 54 - Completion confirmation
Round 1 audit (no code change). Same blocks as the reference: order card with К завершению, Итог выполненных работ, photo block, warning banner, Подтвердить завершение + Отменить. Minor: reference shows duration and a result photo pair with captions; the app has no duration field and groups photos До/После by count. Status stays AUDITED.

## Round 2 (evidence compare-round2.png, after-round2*.png)
Deltas fixed: summary rows separated by dividers like the mock; total value is bold; card headings enlarged (19 / 17.5); photo groups now carry the before/after caption as an overlay badge at the bottom-left of the thumbnail with the photo count moved to the top-right (mock composition), no header chips; warning icon is the outlined "!" circle; narrow-width header fix as on 53.
Kept deviations: execution-time row omitted (no timestamps in contract); the mock's expand icon and per-photo captions ("После ремонта") are not rendered (no dead control, no invented captions); real order number/total instead of mock values.
Checked: 400x800, 320 dp, dark.

## Round 3 (evidence compare-round3.png)
Re-captured with the current harness and compared with the exact reference (no code change in this round): no new delta that the contract supports. Remaining deviations are those recorded above (shell header, mock photos/captions/duration, order number/total from the fixture, category icon).

## Finishing pass
Finishing pass (2026-12-24): headless capture (not device/DEV) compared with the exact reference; image `compare-finish.png` (reference | capture | 50% overlay).
Compacted so the warning is fully visible.
Remaining deviations: Shared brand header; no execution time, expand icon or per-photo captions; title ellipsizes at 320 dp. Cream background is the app theme.
Verdict of the headless visual comparison: PASSED. Matrix status unchanged.
