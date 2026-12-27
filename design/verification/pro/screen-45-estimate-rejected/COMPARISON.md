# Screen 45 - dedicated estimate screen
Reference as listed in the plan; capture `capture estimate detail 43 44 45` (pro45d), 450x800 headless render, light only (not device/DEV).
Round 1 (before): GAP - state existed only as a section of the job details (see compare-round1-before.png).
Round 2 (after): new EstimateDetailScreen opened from the estimate tile (Открыть смету): status banner, order row, estimate title/note, Состав сметы grouped Работы/Материалы with line qty x price = sum and subtotals, total, and Отменить смету for a pending estimate (existing withdraw).
Kept deviations: the API has no rejection reason or client comment, so neither the 'Причина' text nor the comment link is shown (honest absence); editing lines in place and 'Отправить обновлённую смету' are not offered - the rule is withdraw/new estimate (Создать новую смету on the job); no per-line edit icons.
Status DESIGN_LOCAL_VERIFIED (two compare rounds with real delta, but kept deviations below remain).

## Round 2 (second compare, 2026-12-23)
Capture `pro45d` (headless 512x768 at 2x, light) vs the exact reference; images `after-round2.png`, `compare-round2.png` (reference | capture | 50% overlay).
Same changes as screen 43. The mock's rejected screen is an editable estimate (per-line edit icons, Добавить позицию, Отправить обновлённую смету) with rejection reason and client comment; the API has none of those and rejected estimates are replaced by a new one (Создать новую смету on the job). Kept as honest absence. Layout checked at 320 dp and dark (`after-320.png`, `after-dark.png`).
Status stays DESIGN_LOCAL_VERIFIED (headless, not device/DEV); not VISUAL_VERIFIED.

## Finishing pass
Finishing pass (2026-12-24): headless capture (not device/DEV) compared with the exact reference; image `compare-finish.png` (reference | capture | 50% overlay).
Pinned "Создать новую смету" for a rejected estimate (opens the existing editor); tables as on 44.
Remaining deviations: API has no rejection reason or client comment; no in-place editing or Добавить позицию (rejected estimates are replaced); no estimate number. Cream background is the app theme.
Verdict of the headless visual comparison: NOT PASSED as a 1:1 match: reason, comment and edit controls of the mock are absent (contract gap). Matrix status unchanged.
