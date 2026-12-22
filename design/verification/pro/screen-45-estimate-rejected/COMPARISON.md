# Screen 45 - dedicated estimate screen
Reference as listed in the plan; capture `capture estimate detail 43 44 45` (pro45d), 450x800 headless render, light only (not device/DEV).
Round 1 (before): GAP - state existed only as a section of the job details (see compare-round1-before.png).
Round 2 (after): new EstimateDetailScreen opened from the estimate tile (Открыть смету): status banner, order row, estimate title/note, Состав сметы grouped Работы/Материалы with line qty x price = sum and subtotals, total, and Отменить смету for a pending estimate (existing withdraw).
Kept deviations: the API has no rejection reason or client comment, so neither the 'Причина' text nor the comment link is shown (honest absence); editing lines in place and 'Отправить обновлённую смету' are not offered - the rule is withdraw/new estimate (Создать новую смету on the job); no per-line edit icons.
Status DESIGN_LOCAL_VERIFIED (two compare rounds with real delta, but kept deviations below remain).
